/// 环境配置
///
/// 所有 API Key 通过 --dart-define 编译时注入，不提交到 Git。
/// 构建命令示例：
///   flutter build apk --dart-define=ARK_API_KEY=ark-xxx --dart-define=ASR_API_KEY=xxx
///
class EnvConfig {
  /// 火山引擎 ARK API Key（视觉、语音解析、食谱推荐）
  static const String arkApiKey = String.fromEnvironment(
    'ARK_API_KEY',
    defaultValue: '',
  );

  /// 火山引擎语音识别 API Key（录音文件极速版）
  static const String asrApiKey = String.fromEnvironment(
    'ASR_API_KEY',
    defaultValue: '',
  );

  /// 是否已配置
  static bool get isConfigured =>
      arkApiKey.isNotEmpty && asrApiKey.isNotEmpty;
}
