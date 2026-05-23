/// 对话状态枚举
///
/// 对应 ConversationManager 状态机：
/// idle → listening → processing → speaking → idle
///
/// 由 CM 统一调度，UI 只监听状态流。
enum ConversationState {
  /// 空闲，等待用户唤醒
  idle,

  /// 正在收音
  listening,

  /// 正在处理（ASR + LLM）
  processing,

  /// Aura 正在说话（TTS 播放中）
  speaking,
}
