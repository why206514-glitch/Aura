import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';

/// 语音行程解析服务
/// 调用火山引擎 AI 将自然语言解析为结构化行程数据
class VoiceScheduleParser {
  static const String _apiKey =
      EnvConfig.arkApiKey;
  static const String _baseUrl = 'https://ark.cn-beijing.volces.com/api/v3';
  static const String _model = 'doubao-seed-1-8-251228';

  /// 解析语音转写后的文字为行程数据
  /// 输入: "明天下午3点去健身房" 或 "后天早上9点开会"
  /// 返回: 结构化的行程信息
  static Future<VoiceParsedSchedule?> parse(String text) async {
    try {
      final now = DateTime.now();

      final prompt = '''
你是一个智能日程解析助手。请将用户输入的自然语言日程描述解析为结构化的日程数据。

当前时间：${now.toIso8601String()}

请严格按照以下JSON格式返回（不要包含markdown代码块标记）：
{
  "title": "日程标题（简洁）",
  "dateOffset": 数字（0=今天, 1=明天, 2=后天, -1=昨天, 以此类推）,
  "hour": 数字（小时, 0-23）,
  "minute": 数字（分钟, 0-59）,
  "durationMinutes": 数字（持续分钟数, 默认60）,
  "category": "类别（work/exercise/meal/personal/other）",
  "description": "补充说明（无则填null）"
}

用户输入：$text

注意：
- 如果用户没有明确说日期，默认为今天
- 如果用户没有明确说时间，默认为当前时间+1小时
- 类别映射：工作/开会/项目→work, 运动/健身/跑步/游泳→exercise, 吃饭/午餐/晚餐/用餐→meal, 约会/聚会/购物→personal, 其他→other
- 时长不确定时默认60分钟
''';

      final payload = {
        "model": _model,
        "messages": [
          {"role": "system", "content": "你是一个精确的日程解析助手，只返回JSON数据。"},
          {"role": "user", "content": prompt}
        ],
        "max_tokens": 300,
        "temperature": 0.1,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;
        return _parseResponse(content);
      } else {
        print('[VoiceParser] API error: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('[VoiceParser] Error: $e');
      return null;
    }
  }

  static VoiceParsedSchedule? _parseResponse(String content) {
    try {
      var jsonStr = content.trim();
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.replaceAll(RegExp(r'```(json)?'), '').trim();
      }

      final map = jsonDecode(jsonStr) as Map<String, dynamic>;

      final now = DateTime.now();
      final dateOffset = map['dateOffset'] as int? ?? 0;
      final targetDate = DateTime(now.year, now.month, now.day)
          .add(Duration(days: dateOffset));

      return VoiceParsedSchedule(
        title: map['title'] as String? ?? '待办事项',
        targetDate: targetDate,
        hour: map['hour'] as int? ?? now.hour + 1,
        minute: map['minute'] as int? ?? 0,
        durationMinutes: map['durationMinutes'] as int? ?? 60,
        category: map['category'] as String? ?? 'other',
        description: map['description'] as String?,
      );
    } catch (e) {
      print('[VoiceParser] Parse error: $e');
      return null;
    }
  }
}

class VoiceParsedSchedule {
  final String title;
  final DateTime targetDate;
  final int hour;
  final int minute;
  final int durationMinutes;
  final String category;
  final String? description;

  VoiceParsedSchedule({
    required this.title,
    required this.targetDate,
    required this.hour,
    required this.minute,
    required this.durationMinutes,
    required this.category,
    this.description,
  });
}
