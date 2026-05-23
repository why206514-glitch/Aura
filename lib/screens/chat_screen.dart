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

  const ChatConfig({
    required this.stateStream,
    required this.messages,
    this.onWakeTap,
  });
}

/// 极简对话界面
///
/// MVP 设计原则：
///   - 打开即输入态，无功能列表、无导航栏
///   - 三种状态视觉反馈：听（我在听）/ 想（让我想想）/ 说（Aura 回应）
///   - 轻量气泡，对话感而非工具感
///   - 反馈语言面向用户感受，非技术描述
class ChatScreen extends StatefulWidget {
  final ChatConfig config;

  const ChatScreen({super.key, required this.config});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  ConversationState _currentState = ConversationState.idle;
  late final AnimationController _pulseController;

  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    widget.config.stateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        _currentState = state;
      });
      _onStateChanged(state);
    });
  }

  void _onStateChanged(ConversationState state) {
    switch (state) {
      case ConversationState.listening:
        _pulseController.repeat(reverse: true);
        break;
      case ConversationState.processing:
        _pulseController.repeat(reverse: true);
        break;
      case ConversationState.speaking:
        _pulseController.repeat(reverse: true);
        break;
      case ConversationState.idle:
        _pulseController.stop();
        _pulseController.reset();
        break;
    }
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 新消息到达时自动滚动到底部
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
    super.dispose();
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            // 对话气泡区域
            Expanded(
              child: widget.config.messages.isEmpty
                  ? _buildEmptyState()
                  : _buildMessageList(),
            ),
            // 状态指示区
            _buildStateBar(),
          ],
        ),
      ),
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
          // 手动唤醒入口（调试用，正式版通过耳机线控唤醒）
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
  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: widget.config.messages.length + 1, // +1 底部呼吸指示
      itemBuilder: (context, index) {
        if (index == widget.config.messages.length) {
          return _buildBottomIndicator();
        }
        return _buildBubble(widget.config.messages[index]);
      },
    );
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

  /// 底部状态栏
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
              '双击耳机开始对话',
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
        return '我在听';
      case ConversationState.listening:
        return '我在听...';
      case ConversationState.processing:
        return '让我想想...';
      case ConversationState.speaking:
        return 'Aura 正在回应';
    }
  }

  String _stateSubtitle() {
    switch (_currentState) {
      case ConversationState.idle:
        return '戴上耳机，双击开始对话';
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
