import 'dart:async';
import 'package:flutter/material.dart';
import '../models/conversation.dart';
import '../models/conversation_state.dart';

/// ChatScreen 配置
///
/// 由 ConversationManager 注入状态流和消息列表。
/// UI 只负责渲染，不持有业务逻辑。
class ChatConfig {
  final Stream<ConversationState> stateStream;
  final List<ConversationMessage> messages;
  final VoidCallback? onWakeTap; // 手动唤醒（调试/备用入口）

  /// 通话模式流（true = 通话中，UI 切换通话外壳）
  final Stream<bool> isInCallStream;

  /// 超时倒计时流（true = 距离自动挂断还有 10s）
  final Stream<bool> countdownStream;

  /// 挂断回调（通话界面大挂断键绑定）
  final VoidCallback? onHangUp;

  /// 开始通话回调（屏幕按钮入口）
  final VoidCallback? onStartCall;

  const ChatConfig({
    required this.stateStream,
    required this.messages,
    this.onWakeTap,
    this.isInCallStream = const Stream.empty(),
    this.countdownStream = const Stream.empty(),
    this.onHangUp,
    this.onStartCall,
  });
}

/// 极简对话界面
///
/// 两种外壳：
///   - 通话模式（isInCall = true）：全屏通话界面，大挂断键，对话气泡半透明
///   - 空闲/单句模式：对话历史 + 呼吸动画 + 空状态提示
class ChatScreen extends StatefulWidget {
  final ChatConfig config;

  const ChatScreen({super.key, required this.config});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  // ============================================================
  // 状态
  // ============================================================

  ConversationState _currentState = ConversationState.idle;
  bool _isInCall = false;
  bool _isCountdown = false;

  // 通话计时
  int _callSeconds = 0;
  Timer? _callTimer;

  late final AnimationController _pulseController;
  final ScrollController _scrollCtrl = ScrollController();

  // ============================================================
  // 订阅（用于 dispose）
  // ============================================================

  StreamSubscription<ConversationState>? _stateSub;
  StreamSubscription<bool>? _inCallSub;
  StreamSubscription<bool>? _countdownSub;

  // ============================================================
  // 生命周期
  // ============================================================

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _stateSub = widget.config.stateStream.listen((state) {
      if (!mounted) return;
      setState(() => _currentState = state);
      _onStateChanged(state);
    });

    _inCallSub = widget.config.isInCallStream.listen((inCall) {
      if (!mounted) return;
      setState(() {
        _isInCall = inCall;
        if (inCall) {
          _startCallTimer();
        } else {
          _stopCallTimer();
          _callSeconds = 0;
        }
      });
    });

    _countdownSub = widget.config.countdownStream.listen((countdown) {
      if (!mounted) return;
      setState(() => _isCountdown = countdown);
    });
  }

  void _onStateChanged(ConversationState state) {
    switch (state) {
      case ConversationState.listening:
      case ConversationState.processing:
      case ConversationState.speaking:
        _pulseController.repeat(reverse: true);
        break;
      case ConversationState.idle:
        if (!_isInCall) {
          _pulseController.stop();
          _pulseController.reset();
        }
        break;
    }
  }

  void _startCallTimer() {
    _callSeconds = 0;
    _callTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _callSeconds++);
    });
  }

  void _stopCallTimer() {
    _callTimer?.cancel();
    _callTimer = null;
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.config.messages.length > oldWidget.config.messages.length) {
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _scrollCtrl.dispose();
    _callTimer?.cancel();
    _stateSub?.cancel();
    _inCallSub?.cancel();
    _countdownSub?.cancel();
    super.dispose();
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _isInCall
          ? const Color(0xFFF5F2EC) // 通话模式：暖色底
          : const Color(0xFFFAF8F5),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: _isInCall ? _buildCallMode() : _buildIdleMode(),
      ),
    );
  }

  // ============================================================
  // 通话模式
  // ============================================================

  Widget _buildCallMode() {
    return Stack(
      children: [
        // 底层：对话气泡（半透明）
        Opacity(
          opacity: 0.45,
          child: Column(
            children: [
              Expanded(
                child: widget.config.messages.isEmpty
                    ? const SizedBox.shrink()
                    : _buildMessageList(scrollable: true),
              ),
            ],
          ),
        ),

        // 覆盖层：通话控件
        Column(
          children: [
            const SizedBox(height: 16),

            // 通话时长 + 倒计时
            _buildCallHeader(),

            const Spacer(),

            // 当前状态 + 呼吸指示
            _buildCallStatus(),

            const SizedBox(height: 20),

            // 挂断键
            _buildHangUpButton(),

            const SizedBox(height: 46),
          ],
        ),
      ],
    );
  }

  /// 通话头部：时长 + 倒计时提示
  Widget _buildCallHeader() {
    final minutes = _callSeconds ~/ 60;
    final seconds = _callSeconds % 60;
    final timeStr =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

    return Column(
      children: [
        // 通话时长
        Text(
          timeStr,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w300,
            color: const Color(0xFF1A1A1A).withValues(alpha: 0.5),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),

        // 倒计时提示
        if (_isCountdown) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFC0392B).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_rounded,
                    size: 15, color: Color(0xFFC0392B)),
                const SizedBox(width: 6),
                Text(
                  '长时间未说话，即将挂断',
                  style: TextStyle(
                    fontSize: 13,
                    color: const Color(0xFFC0392B).withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '说句话可取消',
            style: TextStyle(
              fontSize: 12,
              color: const Color(0xFF1A1A1A).withValues(alpha: 0.3),
            ),
          ),
        ],
      ],
    );
  }

  /// 通话中的状态指示
  Widget _buildCallStatus() {
    return Column(
      children: [
        // 呼吸圆点 + 状态文字
        AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final opacity = 0.5 + _pulseController.value * 0.4;
            final scale = 1.0 + _pulseController.value * 0.12;
            return Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _stateColor(),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          _stateMessage(),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF1A1A1A).withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }

  /// 挂断按钮
  Widget _buildHangUpButton() {
    return GestureDetector(
      onTap: widget.config.onHangUp,
      child: Container(
        width: 74,
        height: 74,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFC0392B),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFC0392B).withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Transform.rotate(
          angle: 2.36, // 约 135°，电话挂断图标的标准角度
          child: const Icon(
            Icons.call_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // 空闲 / 单句模式
  // ============================================================

  Widget _buildIdleMode() {
    return Column(
      children: [
        // 对话气泡区域
        Expanded(
          child: widget.config.messages.isEmpty
              ? _buildEmptyState()
              : _buildMessageList(scrollable: true),
        ),
        // 状态指示区
        _buildStateBar(),
      ],
    );
  }

  /// 空状态：还未开始任何对话
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 呼吸光晕
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final scale = 1.0 + _pulseController.value * 0.08;
              final opacity = _currentState == ConversationState.idle
                  ? 0.3
                  : 0.5 + _pulseController.value * 0.3;
              return Transform.scale(
                scale: scale,
                child: Opacity(
                  opacity: opacity,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF4A7C59).withValues(alpha: 0.12),
                    ),
                    child: const Icon(
                      Icons.headphones_rounded,
                      size: 36,
                      color: Color(0xFF4A7C59),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            _stateMessage(),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF1A1A1A).withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _stateSubtitle(),
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFB0B0B0),
            ),
          ),
          // 手动唤醒入口
          if (widget.config.onWakeTap != null) ...[
            const SizedBox(height: 32),
            GestureDetector(
              onTap: widget.config.onWakeTap,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2C),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Text(
                  '轻触开始',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 消息气泡列表
  Widget _buildMessageList({bool scrollable = true}) {
    final listView = ListView.builder(
      controller: scrollable ? _scrollCtrl : null,
      physics: scrollable ? null : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: widget.config.messages.length + 1,
      itemBuilder: (context, index) {
        if (index == widget.config.messages.length) {
          return _buildBottomIndicator();
        }
        return _buildBubble(widget.config.messages[index]);
      },
    );

    if (!scrollable) {
      return Expanded(child: listView);
    }
    return listView;
  }

  /// 单条消息气泡
  Widget _buildBubble(ConversationMessage msg) {
    final isUser = msg.role == MessageRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF2C2C2C) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser
              ? null
              : Border.all(color: const Color(0xFFE8E4DE), width: 0.5),
        ),
        child: Text(
          msg.content,
          style: TextStyle(
            fontSize: 15,
            color: isUser ? Colors.white : const Color(0xFF1A1A1A),
            height: 1.5,
          ),
        ),
      ),
    );
  }

  /// 列表底部的状态指示（对话进行中时显示）
  Widget _buildBottomIndicator() {
    if (_currentState == ConversationState.idle) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: _StatePulse(
        controller: _pulseController,
        color: _stateColor(),
        label: _stateMessage(),
      ),
    );
  }

  /// 底部状态栏（空闲模式）
  Widget _buildStateBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: 12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE8E4DE), width: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_currentState != ConversationState.idle)
            _StatePulse(
              controller: _pulseController,
              color: _stateColor(),
              icon: _stateIcon(),
              label: _stateMessage(),
              compact: true,
            )
          else
            Text(
              '点击首页「开始通话」',
              style: TextStyle(
                fontSize: 13,
                color: const Color(0xFF1A1A1A).withValues(alpha: 0.35),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // Helpers
  // ============================================================

  String _stateMessage() {
    switch (_currentState) {
      case ConversationState.idle:
        return _isInCall ? '准备就绪' : '我在听';
      case ConversationState.listening:
        return '我在听...';
      case ConversationState.processing:
        return '让我想想...';
      case ConversationState.speaking:
        return '正在回应';
    }
  }

  String _stateSubtitle() {
    switch (_currentState) {
      case ConversationState.idle:
        return '点击首页「开始通话」开始对话';
      case _:
        return '';
    }
  }

  IconData _stateIcon() {
    switch (_currentState) {
      case ConversationState.listening:
        return Icons.mic_rounded;
      case ConversationState.processing:
        return Icons.psychology_rounded;
      case ConversationState.speaking:
        return Icons.volume_up_rounded;
      case ConversationState.idle:
        return Icons.headphones_rounded;
    }
  }

  Color _stateColor() {
    switch (_currentState) {
      case ConversationState.listening:
        return const Color(0xFF4A7C59);
      case ConversationState.processing:
        return const Color(0xFFE8A838);
      case ConversationState.speaking:
        return const Color(0xFF4A7C59);
      case ConversationState.idle:
        return const Color(0xFFB0B0B0);
    }
  }
}

/// 呼吸脉冲组件
///
/// 用于表示 Aura 正在"活动"——听/想/说三种状态下的视觉反馈。
class _StatePulse extends StatelessWidget {
  final AnimationController controller;
  final Color color;
  final IconData? icon;
  final String label;
  final bool compact;

  const _StatePulse({
    required this.controller,
    required this.color,
    this.icon,
    required this.label,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final opacity = 0.5 + controller.value * 0.4;
        final scale = compact
            ? 1.0 + controller.value * 0.1
            : 1.0 + controller.value * 0.15;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity,
                child: Container(
                  width: compact ? 8 : 10,
                  height: compact ? 8 : 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 16, color: color.withValues(alpha: opacity)),
            ],
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 13 : 14,
                color: color.withValues(alpha: opacity * 1.2),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      },
    );
  }
}
