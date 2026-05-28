import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// TTS 播放状态
enum TtsState { idle, playing }

/// 音频输出服务
///
/// 负责 TTS 语音播放和触觉反馈。
/// 对应架构中的 AudioOutput 模块。
/// 只负责播放/停止，不参与调度决策。异常向 ConversationManager 抛出。
class AudioOutputService {
  final FlutterTts _tts = FlutterTts();
  TtsState _state = TtsState.idle;
  final List<void Function()> _onDone = [];

  TtsState get state => _state;

  /// 初始化 TTS（中文语音、语速、音量）
  Future<void> initialize() async {
    // 先停止以清除任何残留状态
    await _tts.stop();
    await _tts.setLanguage('zh-CN');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setCompletionHandler(() {
      _state = TtsState.idle;
      for (final cb in _onDone) {
        cb();
      }
    });

    _tts.setErrorHandler((msg) {
      _state = TtsState.idle;
      for (final cb in _onDone) {
        cb();
      }
    });
  }

  /// 播放 TTS
  ///
  /// 播放前触发轻振动反馈，提示用户 Aura 即将回应。
  Future<void> speak(String text) async {
    _state = TtsState.playing;
    HapticFeedback.lightImpact();
    await _tts.speak(text);
  }

  /// 停止当前播放（静默跳过，不弹错误提示）
  Future<void> stop() async {
    await _tts.stop();
    _state = TtsState.idle;
  }

  /// 播放完成回调
  void onDone(void Function() callback) {
    _onDone.add(callback);
  }

  /// 触觉脉冲（唤醒反馈、状态切换等通用场景）
  static void pulse() {
    HapticFeedback.lightImpact();
  }

  /// 双脉冲（长按/确认等需要更强反馈的场景）
  static void doublePulse() async {
    HapticFeedback.lightImpact();
    await Future.delayed(const Duration(milliseconds: 100));
    HapticFeedback.lightImpact();
  }

  /// 清理资源
  void dispose() {
    _tts.stop();
    _onDone.clear();
  }
}
