import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../models/conversation.dart';

/// 对话存储服务
///
/// 使用 JSON 文件存储，独立于主数据库，避免影响现有 SQLite 迁移。
/// 被 ConversationManager 和 ApiService 共用。
class ConversationStorage {
  static Map<String, ConversationSession>? _cache;
  static String? _basePath;

  /// 初始化存储目录
  static Future<String> get _dir async {
    if (_basePath != null) return _basePath!;
    final appDir = await getApplicationDocumentsDirectory();
    _basePath = '${appDir.path}/conversations';
    final dir = Directory(_basePath!);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return _basePath!;
  }

  /// 文件路径
  static Future<String> _sessionPath(String sessionId) async {
    final dir = await _dir;
    return '$dir/$sessionId.json';
  }

  /// 新建会话
  static Future<ConversationSession> createSession() async {
    final session = ConversationSession(id: const Uuid().v4());
    _cache?[session.id] = session;
    await _saveSession(session);
    return session;
  }

  /// 保存会话（含全部消息）
  static Future<void> _saveSession(ConversationSession session) async {
    final path = await _sessionPath(session.id);
    final file = File(path);
    await file.writeAsString(jsonEncode(session.toMap()));
  }

  /// 添加消息到会话
  static Future<void> addMessage(ConversationMessage message) async {
    final session = await getSession(message.sessionId);
    if (session == null) return;

    // 如果已有 endedAt 的会话不允许继续添加消息
    if (session.endedAt != null) return;

    final updatedMessages = [...session.messages, message];
    final updated = ConversationSession(
      id: session.id,
      createdAt: session.createdAt,
      endedAt: session.endedAt,
      messages: updatedMessages,
    );

    _cache?[session.id] = updated;
    await _saveSession(updated);
  }

  /// 获取会话
  static Future<ConversationSession?> getSession(String sessionId) async {
    if (_cache != null && _cache!.containsKey(sessionId)) {
      return _cache![sessionId];
    }

    final path = await _sessionPath(sessionId);
    final file = File(path);
    if (!await file.exists()) return null;

    final json = await file.readAsString();
    final session = ConversationSession.fromMap(jsonDecode(json));

    _cache ??= {};
    _cache![sessionId] = session;
    return session;
  }

  /// 结束会话（标记 endedAt）
  static Future<void> endSession(String sessionId) async {
    final session = await getSession(sessionId);
    if (session == null) return;

    final updated = ConversationSession(
      id: session.id,
      createdAt: session.createdAt,
      endedAt: DateTime.now(),
      messages: session.messages,
    );

    _cache?[sessionId] = updated;
    await _saveSession(updated);
  }

  /// 获取最近 N 条会话
  static Future<List<ConversationSession>> getRecentSessions(
      {int limit = 10}) async {
    final dir = await _dir;
    final dirHandle = Directory(dir);
    if (!await dirHandle.exists()) return [];

    final files = await dirHandle
        .list()
        .where((e) => e is File && e.path.endsWith('.json'))
        .toList();

    final sessions = <ConversationSession>[];
    for (final entity in files) {
      if (entity is File) {
        try {
          final json = await entity.readAsString();
          sessions.add(ConversationSession.fromMap(jsonDecode(json)));
        } catch (_) {
          // 跳过损坏的文件
        }
      }
    }

    // 按创建时间倒序
    sessions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sessions.take(limit).toList();
  }

  /// 清除缓存（用于切换用户等场景）
  static void clearCache() {
    _cache = null;
  }
}
