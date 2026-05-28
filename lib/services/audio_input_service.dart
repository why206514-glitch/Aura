import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// 音频输入服务
///
/// 负责录音和静音边界检测。
/// 对应架构中的 AudioInput 模块。
///
/// 两种模式：
/// - `startContinuous()`：持续录音，静音检测到句子边界时推送文件路径，
///   自动切割并继续录音，不停
/// - `stop()`：停止录音，返回最后一段音频文件路径
///
/// 静音检测策略：
/// - 每 100ms 采样一次振幅
/// - 振幅低于 -45 dB 视为静音
/// - 连续静音 1.5s 触发句子边界
/// - 发送音频片段后自动继续录音
class AudioInputService {
  final AudioRecorder _recorder = AudioRecorder();

  /// 振幅采样计时器
  Timer? _amplitudeTimer;

  /// 静音倒计时（1.5s 后触发切割）
  Timer? _silenceTimer;

  /// 录音状态
  bool _isRecording = false;

  /// 当前录音文件路径
  String? _currentFilePath;

  /// 最后检测到语音的时间（用于判断静音窗口）
  DateTime _lastSpeechTime = DateTime.now();

  /// 音频片段输出流（每个静音边界推送一个文件路径）
  final StreamController<String> _chunkController =
      StreamController<String>.broadcast();

  // ============================================================
  // 配置
  // ============================================================

  /// 静音阈值（dB），低于此值视为静音
  static const double silenceThreshold = -45.0;

  /// 连续静音时长，超过则视为句子结束
  static const Duration silenceWindow = Duration(milliseconds: 1500);

  /// 振幅采样间隔
  static const Duration amplitudeInterval = Duration(milliseconds: 100);

  /// 录音参数
  static const _sampleRate = 16000;
  static const _encoder = AudioEncoder.wav;

  // ============================================================
  // 公开属性
  // ============================================================

  bool get isRecording => _isRecording;

  /// 音频片段流：每检测到一个句子边界，推送音频文件路径
  Stream<String> get onChunk => _chunkController.stream;

  // ============================================================
  // 权限
  // ============================================================

  /// 检查麦克风权限
  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  // ============================================================
  // 录音控制
  // ============================================================

  /// 开始连续录音
  ///
  /// 持续录音直到调用 [stop]。
  /// 每检测到一个静音边界，推送音频片段路径到 [onChunk]。
  Future<void> startContinuous() async {
    if (_isRecording) return;

    _currentFilePath = await _tempPath();
    final config = const RecordConfig(
      encoder: _encoder,
      sampleRate: _sampleRate,
      numChannels: 1,
    );

    await _recorder.start(config, path: _currentFilePath!);
    _isRecording = true;
    _lastSpeechTime = DateTime.now();

    _startAmplitudeMonitor();
  }

  /// 停止录音
  ///
  /// 返回最后一段音频文件路径。如果录音已停止则返回 null。
  Future<String?> stop() async {
    _cancelAllTimers();

    if (!_isRecording) return _currentFilePath;

    final path = await _recorder.stop();
    _isRecording = false;
    return path;
  }

  // ============================================================
  // 生命周期
  // ============================================================

  void dispose() {
    _cancelAllTimers();
    if (_isRecording) {
      _recorder.stop();
      _isRecording = false;
    }
    if (!_chunkController.isClosed) {
      _chunkController.close();
    }
  }

  // ============================================================
  // 内部：振幅监控 & 静音检测
  // ============================================================

  void _startAmplitudeMonitor() {
    _amplitudeTimer?.cancel();
    _amplitudeTimer = Timer.periodic(amplitudeInterval, (_) {
      _checkAmplitude();
    });
  }

  void _cancelAllTimers() {
    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;
    _silenceTimer?.cancel();
    _silenceTimer = null;
  }

  Future<void> _checkAmplitude() async {
    if (!_isRecording) return;

    try {
      final amp = await _recorder.getAmplitude();
      final db = amp.current;

      if (db > silenceThreshold) {
        // 检测到语音：重置静音计时器
        _lastSpeechTime = DateTime.now();
        _silenceTimer?.cancel();
        _silenceTimer = null;
      } else if (_silenceTimer == null) {
        // 首次进入静音：启动倒计时
        _silenceTimer = Timer(silenceWindow, () {
          _silenceTimer = null;
          _onSilenceWindowElapsed();
        });
      }
    } catch (_) {
      // 振幅读取失败，静默跳过
    }
  }

  /// 静音窗口已到：切割当前音频片段，重新开始录音
  Future<void> _onSilenceWindowElapsed() async {
    if (!_isRecording) return;

    // 确认确实有静音窗口（防止竞态）
    final silentDuration = DateTime.now().difference(_lastSpeechTime);
    if (silentDuration < silenceWindow) return;

    // 停止当前录音
    final path = await _recorder.stop();
    _isRecording = false;

    // 推送片段
    if (path != null && File(path).existsSync()) {
      final fileSize = File(path).lengthSync();
      // 过滤掉过短的片段（大概率是纯静音）
      if (fileSize > 1000) {
        _chunkController.add(path);
      }
    }

    // 重新开始录音
    _currentFilePath = await _tempPath();
    final config = const RecordConfig(
      encoder: _encoder,
      sampleRate: _sampleRate,
      numChannels: 1,
    );
    await _recorder.start(config, path: _currentFilePath!);
    _isRecording = true;
    _lastSpeechTime = DateTime.now();
    _startAmplitudeMonitor();
  }

  // ============================================================
  // 工具
  // ============================================================

  /// 生成临时文件路径
  Future<String> _tempPath() async {
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().microsecondsSinceEpoch;
    return '${dir.path}/aura_audio_$ts.wav';
  }
}
