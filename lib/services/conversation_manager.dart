import 'dart:async';
import '../models/conversation.dart';
import '../models/conversation_state.dart';
import 'audio_input_service.dart';
import 'audio_output_service.dart';
import 'api_service.dart';
import 'conversation_storage.dart';

/// 对话管理器
///
/// 核心调度器，对应架构中的 ConversationManager 模块。
/// 管理对话状态机，协调 AudioInput / AudioOutput / ApiService / Storage 之间的流转。
///
/// 两种模式：
/// - **通话模式**（isInCall = true）：持续听→处理→说→听，直到用户挂断或超时
/// - **单句模式**（isInCall = false）：听一句→处理→说一句→回到 idle（手动唤醒/调试入口）
///
/// 超时策略：通话模式下连续无语音 120s 自动挂断，最后 10s 进入倒计时。
class ConversationManager {
  // ============================================================
  // 内部服务
  // ============================================================

  final AudioInputService _audioInput = AudioInputService();
  final AudioOutputService _audioOutput = AudioOutputService();

  // ============================================================
  // 状态
  // ============================================================

  ConversationState _state = ConversationState.idle;
  bool _isInCall = false;
  bool _isCountdown = false;

  final List<ConversationMessage> _messages = [];
  ConversationSession? _currentSession;

  // ============================================================
  // 流控制器（暴露给 UI / ChatConfig）
  // ============================================================

  final StreamController<ConversationState> _stateController =
      StreamController<ConversationState>.broadcast();

  final StreamController<bool> _isInCallController =
      StreamController<bool>.broadcast();

  final StreamController<bool> _countdownController =
      StreamController<bool>.broadcast();

  /// 状态流（idle / listening / processing / speaking）
  Stream<ConversationState> get stateStream => _stateController.stream;

  /// 通话模式流（UI 切换外壳用）
  Stream<bool> get isInCallStream => _isInCallController.stream;

  /// 倒计时流（超时前 10s 为 true）
  Stream<bool> get countdownStream => _countdownController.stream;

  /// 当前消息列表（UI 渲染气泡用）
  List<ConversationMessage> get messages => List.unmodifiable(_messages);

  /// 当前状态快照
  ConversationState get state => _state;
  bool get isInCall => _isInCall;

  // ============================================================
  // 超时配置
  // ============================================================

  static const Duration _silenceLimit = Duration(seconds: 120);
  static const Duration _countdownDuration = Duration(seconds: 10);

  Timer? _silenceTimer;
  Timer? _countdownTimer;

  // ============================================================
  // 构造 & 销毁
  // ============================================================

  ConversationManager() {
    _audioOutput.initialize();
    _audioOutput.onDone(_onSpeakingDone);
    _audioInput.onChunk.listen(_onAudioChunk);
  }

  void dispose() {
    _resetTimers();
    _audioInput.dispose();
    _audioOutput.dispose();
    _stateController.close();
    _isInCallController.close();
    _countdownController.close();
  }

  // ============================================================
  // 公开 API：通话控制
  // ============================================================

  /// 开始通话（屏幕按钮入口）
  ///
  /// 进入通话模式，持续录音直到主动挂断或超时。
  Future<void> startCall() async {
    if (_isInCall || _state != ConversationState.idle) return;

    _isInCall = true;
    _isInCallController.add(true);

    await _ensureSession();
    await _startListening();
  }

  /// 结束通话（挂断键 / 超时）
  ///
  /// 停止录音、停止 TTS、存档会话、回到 idle。
  Future<void> endCall() async {
    _resetTimers();
    _isCountdown = false;
    _countdownController.add(false);

    await _audioInput.stop();
    await _audioOutput.stop();

    _isInCall = false;
    _isInCallController.add(false);

    if (_currentSession != null && _currentSession!.endedAt == null) {
      await ConversationStorage.endSession(_currentSession!.id);
    }

    _transitionTo(ConversationState.idle);
  }

  /// 手动唤醒（调试入口，对应 ChatConfig.onWakeTap）
  ///
  /// 单句模式：说一句话，AI 回应后自动回到 idle。
  Future<void> wake() async {
    if (_state != ConversationState.idle) return;

    _isInCall = false;
    _isInCallController.add(false);

    await _ensureSession();
    await _startListening();
  }

  // ============================================================
  // 内部：状态流转
  // ============================================================

  void _transitionTo(ConversationState newState) {
    if (_state == newState) return;
    _state = newState;
    _stateController.add(newState);
  }

  Future<void> _startListening() async {
    _transitionTo(ConversationState.listening);
    await _audioInput.startContinuous();
    _resetSilenceTimer();
  }

  Future<void> _ensureSession() async {
    if (_currentSession == null || _currentSession!.endedAt != null) {
      _currentSession = await ConversationStorage.createSession();
      _messages.clear();
    }
  }

  // ============================================================
  // 内部：音频片段处理流水线
  // ============================================================

  void _onAudioChunk(String audioPath) async {
    if (_state != ConversationState.listening) return;

    _transitionTo(ConversationState.processing);
    _resetSilenceTimer();

    try {
      // 1. ASR 转写
      final text = await ApiService.transcribe(audioPath);
      if (text == null || text.isEmpty) {
        _onAsrFailed();
        return;
      }

      // 2. 添加用户消息
      final userMsg = ConversationMessage(
        id: _msgId(),
        sessionId: _currentSession!.id,
        role: MessageRole.user,
        content: text,
      );
      _messages.add(userMsg);
      await ConversationStorage.addMessage(userMsg);

      // 3. LLM 对话
      final chatMaps = _buildChatContext();
      final response = await ApiService.chat(chatMaps);

      if (response == null) {
        _onChatFailed();
        return;
      }

      // 4. 添加助手消息
      final assistantMsg = ConversationMessage(
        id: _msgId(),
        sessionId: _currentSession!.id,
        role: MessageRole.assistant,
        content: response.reply,
        intent: _parseIntent(response.intent),
        summary: response.summary,
      );
      _messages.add(assistantMsg);
      await ConversationStorage.addMessage(assistantMsg);

      // 5. TTS 播放
      _transitionTo(ConversationState.speaking);
      await _audioOutput.speak(response.reply);
      // _onSpeakingDone 回调处理后续流转
    } catch (e) {
      print('[CM] 处理异常: $e');
      _onChatFailed();
    }
  }

  // ============================================================
  // 内部：回调 & 错误处理
  // ============================================================

  void _onSpeakingDone() {
    if (_isInCall && _state == ConversationState.speaking) {
      // 通话模式：自动继续听
      _startListening();
    } else {
      // 单句模式：回到 idle
      _transitionTo(ConversationState.idle);
    }
  }

  void _onAsrFailed() {
    // ASR 失败：文字兜底提示
    final fallback = ConversationMessage(
      id: _msgId(),
      sessionId: _currentSession!.id,
      role: MessageRole.assistant,
      content: '刚刚没听清，再说一遍？',
      intent: IntentType.chat,
    );
    _messages.add(fallback);
    ConversationStorage.addMessage(fallback);

    if (_isInCall) {
      _transitionTo(ConversationState.speaking);
      _audioOutput.speak('刚刚没听清，再说一遍？');
    } else {
      _transitionTo(ConversationState.idle);
    }
  }

  void _onChatFailed() {
    // LLM 失败：静默切回听（通话模式）或 idle（单句模式）
    if (_isInCall) {
      _startListening();
    } else {
      _transitionTo(ConversationState.idle);
    }
  }

  // ============================================================
  // 内部：超时管理
  // ============================================================

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    _countdownTimer?.cancel();

    if (!_isInCall) {
      if (_isCountdown) {
        _isCountdown = false;
        _countdownController.add(false);
      }
      return;
    }

    // 通话模式：启动静音超时计时
    _silenceTimer = Timer(_silenceLimit - _countdownDuration, () {
      // 进入倒计时
      _isCountdown = true;
      _countdownController.add(true);

      _countdownTimer = Timer(_countdownDuration, () {
        endCall();
      });
    });

    if (_isCountdown) {
      _isCountdown = false;
      _countdownController.add(false);
    }
  }

  void _resetTimers() {
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  // ============================================================
  // 内部：工具
  // ============================================================

  /// 生成消息 ID（时间戳 + 序号，足够轻量）
  int _msgCounter = 0;

  String _msgId() {
    _msgCounter++;
    return '${DateTime.now().millisecondsSinceEpoch}_$_msgCounter';
  }

  /// 构建 LLM 对话上下文（最近 16 条消息）
  List<Map<String, String>> _buildChatContext() {
    const maxContext = 16;
    final recent = _messages.length > maxContext
        ? _messages.sublist(_messages.length - maxContext)
        : _messages;
    return recent
        .map((m) => {
              'role': m.role == MessageRole.user ? 'user' : 'assistant',
              'content': m.content,
            })
        .toList();
  }

  IntentType _parseIntent(String intent) {
    switch (intent) {
      case 'record':
        return IntentType.record;
      case 'mixed':
        return IntentType.mixed;
      default:
        return IntentType.chat;
    }
  }
}
