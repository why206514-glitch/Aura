# Aura - 你的随身AI助手

行程·饮食·健身一体化管理 APP（Flutter 安卓端）。

## 功能

- **拍照识食**：AI 识别菜品热量和营养
- **语音输入行程**：说出计划，自动解析为日程
- **饮水量追踪**
- **运动记录**
- **食材管理 + AI 食谱推荐**
- **TDEE 热量目标计算**
- **通知提醒**

## 构建

### 前置条件

- Flutter 3.44+
- JDK 17+
- Android SDK API 36

### 获取 API Key

本 APP 依赖火山引擎 ARK 和语音服务，你需要自行申请：

1. 前往 [火山引擎控制台](https://console.volcengine.com/) 开通以下服务：
   - **方舟（ARK）**：获取 API Key，开通 `doubao-seed-1-6-vision` 和 `doubao-seed-1-8-251228` 模型
   - **豆包语音**：获取 API Key，开通「录音文件识别极速版」

### 构建 APK

```bash
flutter build apk --release --obfuscate --split-debug-info=debug-info \
  --dart-define=ARK_API_KEY=你的ARK_KEY \
  --dart-define=ASR_API_KEY=你的语音KEY
```

Debug 构建：
```bash
flutter build apk --debug \
  --dart-define=ARK_API_KEY=你的ARK_KEY \
  --dart-define=ASR_API_KEY=你的语音KEY
```

## 授权

仅供个人使用。
