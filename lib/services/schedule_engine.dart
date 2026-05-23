import '../models/schedule.dart';
import 'package:uuid/uuid.dart';

/// 空闲时段
class FreeSlot {
  final DateTime start;
  final DateTime end;

  FreeSlot(this.start, this.end);

  Duration get duration => end.difference(start);
  int get minutes => duration.inMinutes;
}

/// 排程冲突
class ScheduleConflict {
  final ScheduleItem existingItem;
  final ScheduleItem newItem;
  final String message;

  ScheduleConflict({
    required this.existingItem,
    required this.newItem,
    required this.message,
  });
}

/// 智能排程引擎
class ScheduleEngine {
  static const uuid = Uuid();

  /// 默认忙碌时段（每次调用重新计算，避免跨天日期冻结）
  static List<({DateTime start, DateTime end})> get defaultBusyHours {
    final now = DateTime.now();
    return [
      (
        start: DateTime(now.year, now.month, now.day, 8, 0),
        end: DateTime(now.year, now.month, now.day, 12, 0)
      ),
      (
        start: DateTime(now.year, now.month, now.day, 13, 0),
        end: DateTime(now.year, now.month, now.day, 18, 0)
      ),
    ];
  }

  /// 默认餐食时段
  static List<({DateTime start, DateTime end})> get defaultMealTimes {
    final now = DateTime.now();
    return [
      (
        start: DateTime(now.year, now.month, now.day, 7, 0),
        end: DateTime(now.year, now.month, now.day, 9, 0)
      ),
      (
        start: DateTime(now.year, now.month, now.day, 11, 30),
        end: DateTime(now.year, now.month, now.day, 13, 0)
      ),
      (
        start: DateTime(now.year, now.month, now.day, 17, 30),
        end: DateTime(now.year, now.month, now.day, 19, 30)
      ),
    ];
  }

  /// 默认晨练窗口
  static ({DateTime start, DateTime end}) get defaultExerciseWindow {
    final now = DateTime.now();
    return (
      start: DateTime(now.year, now.month, now.day, 6, 0),
      end: DateTime(now.year, now.month, now.day, 8, 0),
    );
  }

  /// 计算当天空闲时段
  /// 跨日行程会被 clamp 到当天窗口内，避免时间失真
  /// [wakeUpTime] 起床时间，如果起晚了会影响整个计算
  static List<FreeSlot> calculateFreeSlots(
    DateTime date,
    List<ScheduleItem> existingItems, {
    DateTime? wakeUpTime,
  }) {
    final dayStart =
        wakeUpTime ?? DateTime(date.year, date.month, date.day, 6, 0);
    final dayEnd = DateTime(date.year, date.month, date.day, 23, 0);

    // 输入校验：startTime 必须 ≤ endTime
    // 过滤并按时间排序已有行程，同时 clamp 到当天窗口
    final sorted = existingItems
        .where((item) => !item.startTime.isAfter(item.endTime))
        .map((item) {
          // 将行程 clamp 到当天窗口内
          final clampedStart =
              item.startTime.isBefore(dayStart) ? dayStart : item.startTime;
          final clampedEnd =
              item.endTime.isAfter(dayEnd) ? dayEnd : item.endTime;
          // 如果 clamp 后行程时长为零或负，跳过
          if (!clampedEnd.isAfter(clampedStart)) return null;
          return (startTime: clampedStart, endTime: clampedEnd);
        })
        .whereType<({DateTime startTime, DateTime endTime})>()
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final slots = <FreeSlot>[];
    var cursor = dayStart;

    for (final item in sorted) {
      if (item.startTime.isAfter(cursor)) {
        slots.add(FreeSlot(cursor, item.startTime));
      }
      if (item.endTime.isAfter(cursor)) {
        cursor = item.endTime;
      }
    }

    if (cursor.isBefore(dayEnd)) {
      slots.add(FreeSlot(cursor, dayEnd));
    }

    return slots;
  }

  /// 检测冲突
  static List<ScheduleConflict> detectConflicts(
    ScheduleItem newItem,
    List<ScheduleItem> existingItems,
  ) {
    // 输入校验
    if (newItem.startTime.isAfter(newItem.endTime)) {
      return [
        ScheduleConflict(
          existingItem: newItem,
          newItem: newItem,
          message: '行程开始时间不能晚于结束时间',
        )
      ];
    }

    final conflicts = <ScheduleConflict>[];

    for (final existing in existingItems) {
      if (existing.id == newItem.id) continue;

      // 时间重叠检测
      final overlaps = newItem.startTime.isBefore(existing.endTime) &&
          newItem.endTime.isAfter(existing.startTime);

      if (overlaps) {
        conflicts.add(ScheduleConflict(
          existingItem: existing,
          newItem: newItem,
          message:
              '与「${existing.title}」(${_formatTime(existing.startTime)}-${_formatTime(existing.endTime)}) 时间冲突',
        ));
      }
    }

    return conflicts;
  }

  /// 为新行程找到最佳时段
  /// [durationMinutes] 需要的时长
  /// [preferredWindow] 偏好时间段（如早上锻炼）
  /// [existingItems] 已有行程
  /// [wakeUpTime] 今天起床时间
  static FreeSlot? findBestSlot({
    required int durationMinutes,
    required List<ScheduleItem> existingItems,
    ({DateTime start, DateTime end})? preferredWindow,
    DateTime? wakeUpTime,
    DateTime? date,
  }) {
    final d = date ?? DateTime.now();
    final freeSlots =
        calculateFreeSlots(d, existingItems, wakeUpTime: wakeUpTime);

    // 先在有偏好的窗口内找
    if (preferredWindow != null) {
      for (final slot in freeSlots) {
        final effectiveStart = slot.start.isAfter(preferredWindow.start)
            ? slot.start
            : preferredWindow.start;
        final effectiveEnd = slot.end.isBefore(preferredWindow.end)
            ? slot.end
            : preferredWindow.end;

        if (effectiveEnd.difference(effectiveStart).inMinutes >=
            durationMinutes) {
          return FreeSlot(effectiveStart,
              effectiveStart.add(Duration(minutes: durationMinutes)));
        }
      }
    }

    // 无偏好，找第一个足够长的空闲
    for (final slot in freeSlots) {
      if (slot.minutes >= durationMinutes) {
        return FreeSlot(
            slot.start, slot.start.add(Duration(minutes: durationMinutes)));
      }
    }

    return null; // 找不到就返回 null
  }

  /// 动态重新排程：用户起晚了，重新调整今天所有未完成行程
  static List<ScheduleItem> rescheduleAfterWakeUp({
    required DateTime actualWakeUp,
    required DateTime plannedWakeUp,
    required List<ScheduleItem> todayItems,
  }) {
    if (actualWakeUp.isBefore(plannedWakeUp) || actualWakeUp == plannedWakeUp) {
      return todayItems; // 没起晚，不动
    }

    final delay = actualWakeUp.difference(plannedWakeUp);
    final rescheduled = <ScheduleItem>[];

    // 已经过了的行程标记为完成（跳过）
    // 未开始的行程整体后移
    for (final item in todayItems) {
      if (item.completed) {
        rescheduled.add(item);
        continue;
      }

      if (item.startTime.isBefore(actualWakeUp)) {
        // 已经错过的行程，标记为跳过
        rescheduled.add(item.copyWith(completed: true));
      } else {
        // 后移
        rescheduled.add(item.copyWith(
          startTime: item.startTime.add(delay),
          endTime: item.endTime.add(delay),
        ));
      }
    }

    return rescheduled;
  }

  /// 自动检测并修复过期日程
  ///
  /// 当用户打开 APP 时，检测今天的行程是否已经过期。
  /// 如果当前时间已超过首个未完成项 30 分钟以上，自动重排：
  ///   - 超过 1 小时的过期项 → 标记跳过
  ///   - 其余未完成项 → 紧凑排列，从当前时间+15分钟开始
  ///
  /// 返回 (调整后的列表, 提示文本)。无需调整时返回 null。
  static ({List<ScheduleItem> items, String message})? autoFixOverdue({
    required DateTime now,
    required List<ScheduleItem> items,
  }) {
    // 只处理未完成的项
    final unfinished = items.where((i) => !i.completed).toList();
    if (unfinished.isEmpty) return null;

    unfinished.sort((a, b) => a.startTime.compareTo(b.startTime));

    // 首个未完成项还没到时间或刚过 → 不触发
    if (unfinished.first.startTime.isAfter(now)) return null;
    final delay = now.difference(unfinished.first.startTime).inMinutes;
    if (delay < 30) return null;

    // 分类：跳过（>1h过期） vs 保留
    final skippedIds = <String>{};
    final kept = <ScheduleItem>[];
    for (final item in unfinished) {
      if (item.startTime.add(const Duration(hours: 1)).isBefore(now)) {
        skippedIds.add(item.id);
      } else {
        kept.add(item);
      }
    }

    // 紧凑排列保留项
    var cursor = now.add(const Duration(minutes: 15));
    final adjusted = <ScheduleItem>[];
    for (final item in kept) {
      final dur = item.endTime.difference(item.startTime);
      adjusted.add(item.copyWith(startTime: cursor, endTime: cursor.add(dur)));
      cursor = cursor.add(dur);
    }

    // 组装结果
    final result = items.map((item) {
      if (item.completed) return item;
      if (skippedIds.contains(item.id)) return item.copyWith(completed: true);
      final adj = adjusted.cast<ScheduleItem?>().firstWhere(
            (a) => a!.id == item.id,
            orElse: () => null,
          );
      return adj ?? item;
    }).toList();

    final skippedTitles = items
        .where((i) => skippedIds.contains(i.id))
        .map((i) => i.title)
        .join('、');
    final msg = skippedTitles.isNotEmpty
        ? '已跳过「$skippedTitles」，其余行程已自动重排'
        : '行程已自动重排到当前时间之后';

    return (items: result, message: msg);
  }

  /// 为饮食分配建议时段
  static List<({String mealType, DateTime suggestedTime})> suggestMealTimes({
    required DateTime wakeUpTime,
    required List<ScheduleItem> existingItems,
  }) {
    final suggestions = <({String mealType, DateTime suggestedTime})>[];

    // 早餐：起床后 30-90 分钟
    final breakfast = wakeUpTime.add(const Duration(minutes: 45));
    suggestions.add((mealType: 'breakfast', suggestedTime: breakfast));

    // 午餐：如果起晚了超过 11 点，跳过早餐，合并为早午餐
    if (wakeUpTime.hour >= 11) {
      final brunch = wakeUpTime.add(const Duration(minutes: 60));
      suggestions.clear();
      suggestions.add((mealType: 'brunch', suggestedTime: brunch));
    } else {
      // 午餐：12:00 左右
      final lunch =
          DateTime(wakeUpTime.year, wakeUpTime.month, wakeUpTime.day, 12, 0);
      suggestions.add((mealType: 'lunch', suggestedTime: lunch));
    }

    // 晚餐：18:30 左右
    final dinner =
        DateTime(wakeUpTime.year, wakeUpTime.month, wakeUpTime.day, 18, 30);
    suggestions.add((mealType: 'dinner', suggestedTime: dinner));

    return suggestions;
  }

  static String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
