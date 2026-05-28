import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../services/vision_service.dart';
import '../services/conversation_storage.dart';
import '../screens/chat_screen.dart';

/// Aura AI 助手页面
///
/// 像豆包一样的聊天界面：
/// - 文字输入发送消息，AI 回复
/// - 打电话按钮进入语音通话模式
/// - 相机按钮拍照识食
class AuraAssistantScreen extends StatefulWidget {
  const AuraAssistantScreen({super.key});

  @override
  State<AuraAssistantScreen> createState() => _AuraAssistantScreenState();
}

class _AuraAssistantScreenState extends State<AuraAssistantScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _focusNode = FocusNode();
  bool _hasText = false;

  final List<_ChatBubble> _bubbles = [];
  bool _isThinking = false;

  @override
  void initState() {
    super.initState();
    _inputCtrl.addListener(() {
      final hasText = _inputCtrl.text.trim().isNotEmpty;
      if (hasText != _hasText) {
        setState(() => _hasText = hasText);
      }
    });
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final sessions = await ConversationStorage.getRecentSessions(limit: 3);
    if (!mounted) return;
    if (sessions.isNotEmpty) {
      setState(() {
        for (final m in sessions.first.messages) {
          _bubbles.add(_ChatBubble(
            content: m.content,
            isUser: m.role.name == 'user',
          ));
        }
      });
    }
  }

  // ============================================================
  // 文字发送
  // ============================================================

  Future<void> _sendText() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isThinking) return;

    _inputCtrl.clear();
    setState(() {
      _bubbles.add(_ChatBubble(content: text, isUser: true));
      _isThinking = true;
    });
    _scrollToBottom();

    try {
      final messages = [
        for (final b in _bubbles)
          {
            'role': b.isUser ? 'user' : 'assistant',
            'content': b.content,
          },
      ];

      final response = await ApiService.chat(messages);

      if (!mounted) return;
      setState(() {
        _isThinking = false;
        if (response != null) {
          _bubbles.add(_ChatBubble(
            content: response.reply,
            isUser: false,
            intent: response.intent,
            summary: response.summary,
          ));
        } else {
          _bubbles.add(const _ChatBubble(
            content: '抱歉，网络好像不太稳定，请稍后再试',
            isUser: false,
          ));
        }
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isThinking = false;
        _bubbles.add(const _ChatBubble(
          content: '出了点问题，请稍后再试',
          isUser: false,
        ));
      });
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

  // ============================================================
  // 打电话
  // ============================================================

  void _startCall() async {
    final cm = context.read<AppState>().conversationManager;
    await cm.startCall();

    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          config: ChatConfig(
            stateStream: cm.stateStream,
            messages: cm.messages,
            isInCallStream: cm.isInCallStream,
            countdownStream: cm.countdownStream,
            onHangUp: () async {
              await cm.endCall();
              if (mounted) {
                // 通话结束后把对话记录加载到气泡里
                _loadHistory();
                Navigator.of(context).pop();
              }
            },
            onWakeTap: () => cm.wake(),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // 拍照识食
  // ============================================================

  void _takeFoodPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 2048,
      maxHeight: 2048,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _bubbles.add(const _ChatBubble(
        content: '📷 正在识别食物...',
        isUser: true,
      ));
      _isThinking = true;
    });

    final result = await VisionService.recognizeFoodQuick(picked.path);
    if (!mounted) return;

    setState(() {
      _isThinking = false;
      switch (result) {
        case VisionSuccess<List<FoodRecognitionResult>>(:final data):
          final foods = data.map((f) =>
            '${f.name}（约${f.estimatedCalories.round()}kcal）').join('、');
          _bubbles.add(_ChatBubble(
            content: '识别到 ${data.length} 种食物：$foods\n\n你可以到饮食页面查看详情并记录。',
            isUser: false,
          ));
        case VisionNoFood():
          _bubbles.add(const _ChatBubble(
            content: '没有识别到食物，试试换个角度拍？',
            isUser: false,
          ));
        case VisionError(:final message):
          _bubbles.add(_ChatBubble(
            content: '识别失败：$message',
            isUser: false,
          ));
      }
    });
    _scrollToBottom();
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AppState>().profile;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      body: SafeArea(
        child: Column(
          children: [
            // 顶部栏
            _buildHeader(profile),

            // 消息列表
            Expanded(
              child: _bubbles.isEmpty
                  ? _buildEmptyState(profile)
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      itemCount: _bubbles.length + (_isThinking ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i == _bubbles.length) {
                          return _buildThinkingBubble();
                        }
                        return _buildBubble(_bubbles[i]);
                      },
                    ),
            ),

            // 底部输入栏
            _buildInputBar(bottomInset),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // 子组件
  // ============================================================

  Widget _buildHeader(UserProfile? profile) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE8E4DE), width: 0.5)),
      ),
      child: Row(
        children: [
          // 小头像
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF4A7C59), Color(0xFF2D5A3A)],
              ),
            ),
            child: Builder(
              builder: (ctx) {
                final name = profile?.name ?? '';
                final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
                return Center(
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aura',
                style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600),
              ),
              Text(
                '你的随身AI助手',
                style: TextStyle(
                  fontSize: 11, color: const Color(0xFF999999)),
              ),
            ],
          ),
          const Spacer(),
          // 打电话按钮
          IconButton(
            icon: const Icon(Icons.call_rounded, color: Color(0xFF4A7C59)),
            onPressed: _startCall,
            tooltip: '打电话给 Aura',
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(UserProfile? profile) {
    final name = profile?.name ?? '朋友';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF4A7C59), Color(0xFF2D5A3A)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4A7C59).withValues(alpha: 0.2),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(Icons.smart_toy_rounded,
                    color: Colors.white, size: 32),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '你好，$name',
              style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              '有什么可以帮你的？',
              style: TextStyle(fontSize: 14, color: Color(0xFF999999)),
            ),
            const SizedBox(height: 28),
            // 快捷操作
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildQuickChip(Icons.call_rounded, '打电话', _startCall),
                _buildQuickChip(Icons.camera_alt_rounded, '拍食物', _takeFoodPhoto),
              ],
            ),
            const SizedBox(height: 24),
            // 提示问题
            ...['我今天吃什么合适？', '帮我看看今天的营养', '给我推荐今天的运动'].map((q) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ActionChip(
                  label: Text(q, style: const TextStyle(fontSize: 13)),
                  backgroundColor: const Color(0xFFF0EDE7),
                  side: BorderSide.none,
                  onPressed: () {
                    _inputCtrl.text = q;
                    _sendText();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickChip(IconData icon, String label, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: const Color(0xFF4A7C59)),
      label: Text(label, style: const TextStyle(fontSize: 13)),
      backgroundColor: const Color(0xFFF0EDE7),
      side: BorderSide.none,
      onPressed: onTap,
    );
  }

  Widget _buildBubble(_ChatBubble bubble) {
    return Align(
      alignment: bubble.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubble.isUser ? const Color(0xFF2C2C2C) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(bubble.isUser ? 16 : 4),
            bottomRight: Radius.circular(bubble.isUser ? 4 : 16),
          ),
          border: bubble.isUser
              ? null
              : Border.all(color: const Color(0xFFE8E4DE), width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              bubble.content,
              style: TextStyle(
                fontSize: 15,
                color: bubble.isUser ? Colors.white : const Color(0xFF1A1A1A),
                height: 1.5,
              ),
            ),
            if (bubble.intent == 'record' && bubble.summary != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: bubble.isUser
                      ? Colors.white.withValues(alpha: 0.15)
                      : const Color(0xFF4A7C59).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '📝 ${bubble.summary}',
                  style: TextStyle(
                    fontSize: 12,
                    color: bubble.isUser
                        ? Colors.white70
                        : const Color(0xFF4A7C59),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThinkingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: _ThinkingDots(),
      ),
    );
  }

  Widget _buildInputBar(double bottomInset) {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 4,
        top: 8,
        bottom: 8 + (bottomInset > 0 ? 0 : MediaQuery.of(context).padding.bottom),
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE8E4DE), width: 0.5)),
      ),
      child: Row(
        children: [
          // 相机按钮
          IconButton(
            icon: const Icon(Icons.camera_alt_rounded,
                size: 22, color: Color(0xFF999999)),
            onPressed: _takeFoodPhoto,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          // 输入框
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              child: TextField(
                controller: _inputCtrl,
                focusNode: _focusNode,
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
                decoration: InputDecoration(
                  hintText: '给 Aura 发消息...',
                  hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
                  filled: true,
                  fillColor: const Color(0xFFF5F3EF),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          // 发送按钮
          IconButton(
            icon: Icon(
              Icons.send_rounded,
              size: 22,
              color: _hasText
                  ? const Color(0xFF4A7C59)
                  : const Color(0xFFB0B0B0),
            ),
            onPressed: _hasText ? _sendText : null,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}

// ============================================================
// 数据类
// ============================================================

class _ChatBubble {
  final String content;
  final bool isUser;
  final String? intent;
  final String? summary;

  const _ChatBubble({
    required this.content,
    required this.isUser,
    this.intent,
    this.summary,
  });
}

class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dot(t, 0),
            const SizedBox(width: 4),
            _dot(t, 0.33),
            const SizedBox(width: 4),
            _dot(t, 0.67),
          ],
        );
      },
    );
  }

  Widget _dot(double t, double offset) {
    final phase = ((t + offset) % 1.0);
    final opacity = 0.3 + (phase < 0.5 ? phase * 1.4 : (1.0 - phase) * 1.4);
    return Opacity(
      opacity: opacity,
      child: Container(
        width: 7,
        height: 7,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFB0B0B0),
        ),
      ),
    );
  }
}
