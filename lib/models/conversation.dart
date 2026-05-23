/// 对话消息角色
enum MessageRole { user, assistant }

/// 意图类型（对应 ApiService.chat() 返回的 intent 字段）
enum IntentType { chat, record, mixed }

/// 单条对话消息
class ConversationMessage {
  final String id;
  final String sessionId;
  final MessageRole role;
  final String content;
  final IntentType? intent; // 仅 assistant 消息有效，用于 CM 判断是否存档
  final String? summary; // intent=record 时的摘要
  final DateTime createdAt;

  ConversationMessage({
    required this.id,
    required this.sessionId,
    required this.role,
    required this.content,
    this.intent,
    this.summary,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'sessionId': sessionId,
        'role': role == MessageRole.user ? 'user' : 'assistant',
        'content': content,
        'intent': intent?.name,
        'summary': summary,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ConversationMessage.fromMap(Map<String, dynamic> m) {
    IntentType? intent;
    if (m['intent'] != null) {
      intent = IntentType.values.firstWhere(
        (e) => e.name == m['intent'],
        orElse: () => IntentType.chat,
      );
    }
    return ConversationMessage(
      id: m['id'],
      sessionId: m['sessionId'],
      role: m['role'] == 'user' ? MessageRole.user : MessageRole.assistant,
      content: m['content'],
      intent: intent,
      summary: m['summary'],
      createdAt: DateTime.parse(m['createdAt']),
    );
  }

  @override
  String toString() => '[${role.name}] $content';
}

/// 一次对话会话（Session）
///
/// 对应 ConversationManager 中的一次 startSession → endSession
class ConversationSession {
  final String id;
  final DateTime createdAt;
  final DateTime? endedAt;
  final List<ConversationMessage> messages;

  ConversationSession({
    required this.id,
    DateTime? createdAt,
    this.endedAt,
    List<ConversationMessage>? messages,
  })  : createdAt = createdAt ?? DateTime.now(),
        messages = messages ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'messages': messages.map((m) => m.toMap()).toList(),
      };

  factory ConversationSession.fromMap(Map<String, dynamic> m) {
    final msgList = (m['messages'] as List<dynamic>?)
            ?.map((e) => ConversationMessage.fromMap(e as Map<String, dynamic>))
            .toList() ??
        [];
    return ConversationSession(
      id: m['id'],
      createdAt: DateTime.parse(m['createdAt']),
      endedAt: m['endedAt'] != null ? DateTime.parse(m['endedAt']) : null,
      messages: msgList,
    );
  }
}
