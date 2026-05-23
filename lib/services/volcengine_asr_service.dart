import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../config/env_config.dart';

/// 火山引擎语音识别服务（录音文件极速版）
///
/// 使用大模型录音文件极速版 API，一次请求即返回识别结果，无需轮询。
/// 接口文档：https://www.volcengine.com/docs/6561/1631584
///
/// 【配置说明】
/// 需要在火山引擎控制台开通「豆包语音」服务，获取以下凭据：
///
/// 新版控制台（推荐）：
///   - 前往 https://console.volcengine.com/speech/app 创建应用
///   - 在「服务管理」中开通「录音文件识别极速版」
///   - 在「API Key 管理」中获取 API Key，填入下方的 _apiKey
///
/// 旧版控制台：
///   - 需要同时填入 _appId 和 _accessToken
///
class VolcengineAsrService {
  // ============================================================
  // 🔑 配置区：请替换为你的火山引擎语音服务凭据
  // ============================================================

  /// 新版控制台 API Key
  static const String _apiKey = EnvConfig.asrApiKey;

  /// 旧版控制台 App ID（新版留空）
  static const String _appId = '';

  /// 旧版控制台 Access Token（新版留空）
  static const String _accessToken = '';

  // ============================================================
  // API 配置
  // ============================================================

  static const String _baseUrl =
      'https://openspeech.bytedance.com/api/v3/auc/bigmodel/recognize/flash';

  /// 资源 ID，固定值
  static const String _resourceId = 'volc.bigasr.auc_turbo';

  // ============================================================
  // 公开方法
  // ============================================================

  /// 识别音频文件中的语音
  ///
  /// [audioPath] 音频文件路径，支持 WAV / MP3 / OGG OPUS
  /// 返回识别出的文字，失败返回 null
  static Future<AsrResult?> recognize(String audioPath) async {
    try {
      final file = File(audioPath);
      if (!await file.exists()) {
        print('[ASR] 音频文件不存在: $audioPath');
        return null;
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        print('[ASR] 音频文件为空');
        return null;
      }

      // 获取文件扩展名，推断音频格式
      final ext = audioPath.toLowerCase();
      final format = _inferFormat(ext);

      final base64Audio = base64Encode(bytes);

      final headers = _buildHeaders();
      final body = {
        "user": {
          "uid": _apiKey.isNotEmpty ? _apiKey : _appId,
        },
        "audio": {
          "data": base64Audio,
          "format": format,
        },
        "request": {
          "model_name": "bigmodel",
          "enable_itn": true, // 文本规范化（一九七零→1970）
          "enable_punc": true, // 标点
          "enable_ddc": true, // 语义顺滑（去除语气词、重复词）
        },
      };

      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: headers,
        body: jsonEncode(body),
      );

      print('[ASR] HTTP ${response.statusCode}');
      print('[ASR] 全部响应头: ${response.headers}');

      final statusCode = (response.headers['x-api-status-code'] ??
              response.headers['X-Api-Status-Code'] ??
              '')
          .toString()
          .trim();
      final message = (response.headers['x-api-message'] ??
              response.headers['X-Api-Message'] ??
              '')
          .toString()
          .trim();

      print('[ASR] 状态码: "$statusCode", 消息: "$message"');
      print('[ASR] 响应体: ${response.body}');

      if (statusCode == '20000000') {
        final data = jsonDecode(response.body);
        final text = data['result']?['text'] as String?;
        if (text != null && text.isNotEmpty) {
          return AsrResult(
            text: text.trim(),
            duration: data['audio_info']?['duration'] as int? ?? 0,
          );
        }
        print('[ASR] 识别结果为空');
        return AsrResult(text: '', error: '服务器返回了空文本');
      } else if (statusCode == '20000003') {
        return AsrResult(text: '', error: '未检测到语音（静音）');
      } else if (statusCode == '11110013') {
        return AsrResult(
            text: '', error: '没有该资源的权限，请检查API Key是否正确开启了语音服务', duration: 0);
      } else if (statusCode == '11110000') {
        return AsrResult(text: '', error: 'API Key无效');
      } else if (statusCode.startsWith('1111')) {
        return AsrResult(text: '', error: 'API错误($statusCode): $message');
      } else if (statusCode.isNotEmpty) {
        return AsrResult(text: '', error: '状态码 $statusCode: $message');
      } else {
        // 没有状态码，检查HTTP状态
        if (response.statusCode == 200) {
          final bodyText = response.body;
          return AsrResult(
              text: '',
              error:
                  '未知响应格式: ${bodyText.substring(0, bodyText.length.clamp(0, 200))}');
        } else {
          return AsrResult(
              text: '',
              error:
                  'HTTP ${response.statusCode}: ${response.reasonPhrase ?? ""}');
        }
      }
    } catch (e) {
      print('[ASR] 异常: $e');
      return AsrResult(text: '', error: '网络请求异常: $e');
    }
  }

  /// 检查是否已配置凭据
  static bool get isConfigured =>
      _apiKey.isNotEmpty || (_appId.isNotEmpty && _accessToken.isNotEmpty);

  // ============================================================
  // 内部方法
  // ============================================================

  static Map<String, String> _buildHeaders() {
    if (_apiKey.isNotEmpty) {
      // 新版控制台：只需 API Key
      return {
        'Content-Type': 'application/json',
        'X-Api-Key': _apiKey,
        'X-Api-Resource-Id': _resourceId,
        'X-Api-Request-Id': const Uuid().v4(),
        'X-Api-Sequence': '-1',
      };
    } else {
      // 旧版控制台：需要 App ID + Access Token
      return {
        'Content-Type': 'application/json',
        'X-Api-App-Key': _appId,
        'X-Api-Access-Key': _accessToken,
        'X-Api-Resource-Id': _resourceId,
        'X-Api-Request-Id': const Uuid().v4(),
        'X-Api-Sequence': '-1',
      };
    }
  }

  /// 根据文件扩展名推断音频格式
  static String _inferFormat(String path) {
    if (path.endsWith('.mp3')) return 'mp3';
    if (path.endsWith('.ogg') || path.endsWith('.opus')) return 'ogg';
    return 'wav'; // 默认 WAV
  }
}

/// 语音识别结果
class AsrResult {
  final String text;
  final int duration; // 音频时长，毫秒
  final String? error; // 失败时的错误信息

  AsrResult({required this.text, this.duration = 0, this.error});

  bool get isSuccess => error == null && text.isNotEmpty;

  @override
  String toString() => error != null
      ? 'AsrError($error)'
      : 'AsrResult(text: "$text", duration: ${duration}ms)';
}
