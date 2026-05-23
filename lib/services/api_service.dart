import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:uuid/uuid.dart';

/// API 服务层
///
/// 对接外部接口：ASR（语音识别）、LLM（大语言模型对话）。
/// 只负责请求/响应，错误和重试策略由 ConversationManager 决定。
class ApiService {
  // ============================================================
  // 配置
  // ============================================================

  /// 火山引擎 ARK API Key（通过 --dart-define=ARK_API_KEY=xxx 注入）
  static const String _apiKey = EnvConfig.arkApiKey;

  /// LLM 模型 ID
  static const String _chatModel = 'doubao-seed-1-8-251228';

  /// 火山引擎 ARK API 地址
  static const String _arkBaseUrl = 'https://ark.cn-beijing.volces.com/api/v3';

  // ============================================================
  // 网络状态
  // ============================================================

  /// 当前是否有网络连接
  static Future<bool> get isOnline async {
    final result = await Connectivity().checkConnectivity();
    return !result.contains(ConnectivityResult.none);
  }

  /// 监听网络状态变化（返回 Stream）
  static Stream<bool> get onConnectivityChanged {
    return Connectivity().onConnectivityChanged.map(
          (results) => !results.contains(ConnectivityResult.none),
        );
  }

  // ============================================================
  // LLM 对话接口
  // ============================================================

  /// 发送对话请求
  ///
  /// [messages] 格式：[{"role": "user", "content": "..."}, ...]
  /// [systemPrompt] 可选的系统提示词
  ///
  /// 返回结构：
  /// ```json
  /// {
  ///   "reply": "好的，已记录下午三点开会",
  ///   "intent": "record",        // chat | record | mixed
  ///   "summary": "下午三点开会"   // intent=record 时有值
  /// }
  /// ```
  static Future<ChatResponse?> chat(
    List<Map<String, String>> messages, {
    String? systemPrompt,
  }) async {
    try {
      final system = systemPrompt ?? _defaultSystemPrompt();
      final chatMessages = [
        {'role': 'system', 'content': system},
        ...messages,
      ];

      final response = await http.post(
        Uri.parse('$_arkBaseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _chatModel,
          'messages': chatMessages,
          'temperature': 0.7,
          'max_tokens': 1024,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content'] as String?;

        if (content == null || content.isEmpty) {
          print('[ApiService] LLM 返回为空');
          return null;
        }

        // 解析 JSON 格式的回复（intent + reply + summary）
        return _parseChatResponse(content);
      } else {
        print('[ApiService] LLM 请求失败: ${response.statusCode}');
        print('[ApiService] ${response.body}');
        return null;
      }
    } catch (e) {
      print('[ApiService] LLM 异常: $e');
      return null;
    }
  }

  // ============================================================
  // 语音识别接口（委托给现有 VolcengineAsrService）
  // ============================================================

  /// 语音转文字
  ///
  /// 委托给现有的 VolcengineAsrService，保持接口一致。
  /// [audioPath] 音频文件路径
  static Future<String?> transcribe(String audioPath) async {
    // 延迟导入避免循环依赖
    final result = await _transcribeViaVolcengine(audioPath);
    return result;
  }

  static Future<String?> _transcribeViaVolcengine(String audioPath) async {
    try {
      final file = File(audioPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;

      final ext = audioPath.toLowerCase();
      final format = ext.endsWith('.mp3')
          ? 'mp3'
          : ext.endsWith('.ogg')
              ? 'ogg'
              : 'wav';
      final base64Audio = base64Encode(bytes);

      const asrUrl =
          'https://openspeech.bytedance.com/api/v3/auc/bigmodel/recognize/flash';
      const resourceId = 'volc.bigasr.auc_turbo';

      final response = await http.post(
        Uri.parse(asrUrl),
        headers: {
          'Content-Type': 'application/json',
          'X-Api-Key': _apiKey,
          'X-Api-Resource-Id': resourceId,
          'X-Api-Request-Id': const Uuid().v4(),
          'X-Api-Sequence': '-1',
        },
        body: jsonEncode({
          'user': {'uid': _apiKey},
          'audio': {
            'data': base64Audio,
            'format': format,
          },
          'request': {
            'model_name': 'bigmodel',
            'enable_itn': true,
            'enable_punc': true,
            'enable_ddc': true,
          },
        }),
      );

      final statusCode = response.headers['x-api-status-code'] ?? '';
      if (statusCode == '20000000') {
        final data = jsonDecode(response.body);
        return (data['result']?['text'] as String?)?.trim();
      }
      print('[ApiService] ASR 失败: $statusCode');
      return null;
    } catch (e) {
      print('[ApiService] ASR 异常: $e');
      return null;
    }
  }

  // ============================================================
  // 内部方法
  // ============================================================

  /// 默认系统提示词
  static String _defaultSystemPrompt() {
    return '''你是 Aura，一个随身 AI 助手。你通过耳机与用户对话。

你的核心能力：
1. 识别用户意图，区分"聊天"和"记录"
2. 当用户想记录信息（如日程、想法、备忘），帮你记住
3. 当用户想聊天，自然地回应

回复格式：严格输出 JSON，不要包含其他内容。
{
  "reply": "你的自然语言回复",
  "intent": "chat|record|mixed",
  "summary": "如果 intent 是 record，提供一句简洁摘要"
}

规则：
- intent=chat：纯聊天，不需要记录
- intent=record：用户想记录信息，回复中确认已记录，summary 为摘要
- intent=mixed：既有聊天又有记录需求
- 回复保持简洁（通常1-3句话），口语化，有温度
- 不要问"还有什么需要帮助的"，对话结束就自然结束''';
  }

  /// 解析 LLM 返回的 JSON 格式
  static ChatResponse? _parseChatResponse(String raw) {
    try {
      // 尝试直接解析 JSON
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return ChatResponse(
        reply: json['reply'] as String? ?? raw,
        intent: json['intent'] as String? ?? 'chat',
        summary: json['summary'] as String?,
      );
    } catch (_) {
      // 解析失败，返回原始文本作为纯聊天
      return ChatResponse(reply: raw, intent: 'chat');
    }
  }
}

/// LLM 对话返回结构
class ChatResponse {
  final String reply;
  final String intent; // chat | record | mixed
  final String? summary;

  ChatResponse({
    required this.reply,
    required this.intent,
    this.summary,
  });

  bool get isRecord => intent == 'record' || intent == 'mixed';

  @override
  String toString() =>
      'ChatResponse(reply: "$reply", intent: $intent, summary: $summary)';
}
