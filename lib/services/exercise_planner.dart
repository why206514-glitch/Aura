import '../models/exercise.dart';
import '../models/schedule.dart';
import '../services/schedule_engine.dart';

/// 运动计划模板
class ExerciseTemplate {
  final String name;
  final String type;
  final int defaultMinutes;
  final double caloriesPerMinute; // 估算每分钟消耗
  final String description;

  const ExerciseTemplate({
    required this.name,
    required this.type,
    required this.defaultMinutes,
    required this.caloriesPerMinute,
    this.description = '',
  });
}

class ExercisePlanner {
  /// 运动模板库（MET 值来源：2024 Compendium of Physical Activities）
  /// 消耗公式：kcal/分钟 = MET × 70kg / 60
  static const List<ExerciseTemplate> templates = [
    // === 有氧运动 ===
    ExerciseTemplate(name: '跑步 (8 km/h)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 9.9, description: '配速 7:30/km · MET 8.5'),
    ExerciseTemplate(name: '跑步 (10 km/h)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 11.7, description: '配速 6:00/km · MET 10.0'),
    ExerciseTemplate(name: '慢跑', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 8.8, description: '配速 8:30/km · MET 7.5'),
    ExerciseTemplate(name: '快走', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 5.8, description: '约 6 km/h · MET 5.0'),
    ExerciseTemplate(name: '散步', type: 'cardio', defaultMinutes: 45, caloriesPerMinute: 3.9, description: '约 4 km/h · MET 3.3'),
    ExerciseTemplate(name: '骑行 (16-19 km/h)', type: 'cardio', defaultMinutes: 45, caloriesPerMinute: 7.0, description: '休闲骑行 · MET 6.0'),
    ExerciseTemplate(name: '骑行 (20-25 km/h)', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 9.3, description: '中等强度 · MET 8.0'),
    ExerciseTemplate(name: '骑行 (>25 km/h)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 11.7, description: '高速骑行 · MET 10.0'),
    ExerciseTemplate(name: '游泳 (自由泳)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 10.5, description: '中速自由泳 · MET 9.0'),
    ExerciseTemplate(name: '游泳 (蛙泳)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 8.2, description: '休闲蛙泳 · MET 7.0'),
    ExerciseTemplate(name: '跳绳 (中速)', type: 'cardio', defaultMinutes: 15, caloriesPerMinute: 13.4, description: '约 100 次/分钟 · MET 11.5'),
    ExerciseTemplate(name: '跳绳 (快速)', type: 'cardio', defaultMinutes: 10, caloriesPerMinute: 14.6, description: '约 120 次/分钟 · MET 12.5'),
    ExerciseTemplate(name: '爬楼梯', type: 'cardio', defaultMinutes: 15, caloriesPerMinute: 10.5, description: '上下楼梯 · MET 9.0'),
    ExerciseTemplate(name: '椭圆机', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 7.0, description: '中等阻力 · MET 6.0'),
    ExerciseTemplate(name: '划船机 (中速)', type: 'cardio', defaultMinutes: 20, caloriesPerMinute: 8.2, description: '约 150W · MET 7.0'),
    ExerciseTemplate(name: 'HIIT 高强度间歇', type: 'cardio', defaultMinutes: 20, caloriesPerMinute: 14.0, description: '冲刺+休息循环 · MET 12.0'),
    // === 力量训练 ===
    ExerciseTemplate(name: '力量训练 (全身)', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 7.0, description: '中等强度举重 · MET 6.0'),
    ExerciseTemplate(name: '力量训练 (高强度)', type: 'strength', defaultMinutes: 40, caloriesPerMinute: 9.3, description: '大重量少次数 · MET 8.0'),
    ExerciseTemplate(name: '俯卧撑', type: 'strength', defaultMinutes: 10, caloriesPerMinute: 9.3, description: '标准俯卧撑 · MET 8.0'),
    ExerciseTemplate(name: '仰卧起坐', type: 'strength', defaultMinutes: 10, caloriesPerMinute: 6.4, description: '卷腹/仰卧起坐 · MET 5.5'),
    ExerciseTemplate(name: '深蹲', type: 'strength', defaultMinutes: 10, caloriesPerMinute: 5.8, description: '自重深蹲 · MET 5.0'),
    ExerciseTemplate(name: '引体向上', type: 'strength', defaultMinutes: 10, caloriesPerMinute: 8.2, description: '自重引体 · MET 7.0'),
    ExerciseTemplate(name: '核心训练', type: 'strength', defaultMinutes: 20, caloriesPerMinute: 5.3, description: '平板支撑/卷腹等 · MET 4.5'),
    // === 拉伸 ===
    ExerciseTemplate(name: '瑜伽 (哈他)', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 3.3, description: '哈他瑜伽 · MET 2.8'),
    ExerciseTemplate(name: '瑜伽 (流瑜伽)', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 4.7, description: 'Vinyasa/Power · MET 4.0'),
    ExerciseTemplate(name: '拉伸', type: 'flexibility', defaultMinutes: 15, caloriesPerMinute: 2.6, description: '静态拉伸 · MET 2.2'),
    ExerciseTemplate(name: '普拉提', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 3.7, description: '垫上普拉提 · MET 3.2'),
    ExerciseTemplate(name: '太极拳', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 3.5, description: '简化太极拳 · MET 3.0'),
    // === 球类 ===
    ExerciseTemplate(name: '篮球 (半场)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 7.6, description: '休闲投篮 · MET 6.5'),
    ExerciseTemplate(name: '篮球 (全场)', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 9.9, description: '正式比赛 · MET 8.5'),
    ExerciseTemplate(name: '足球 (休闲)', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 8.2, description: '非正式比赛 · MET 7.0'),
    ExerciseTemplate(name: '足球 (比赛)', type: 'cardio', defaultMinutes: 60, caloriesPerMinute: 11.7, description: '正式比赛 · MET 10.0'),
    ExerciseTemplate(name: '羽毛球', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 7.0, description: '休闲双打 · MET 6.0'),
    ExerciseTemplate(name: '乒乓球', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 4.7, description: '休闲对打 · MET 4.0'),
    ExerciseTemplate(name: '网球 (单打)', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 8.8, description: '单打 · MET 7.5'),
    // === 其他 ===
    ExerciseTemplate(name: '舞蹈 (街舞)', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 7.6, description: '街舞/Hip-hop · MET 6.5'),
    ExerciseTemplate(name: '舞蹈 (Zumba)', type: 'cardio', defaultMinutes: 40, caloriesPerMinute: 8.2, description: '尊巴 · MET 7.0'),
    ExerciseTemplate(name: '登山', type: 'cardio', defaultMinutes: 60, caloriesPerMinute: 8.8, description: '负重登山 · MET 7.5'),
  ];

  /// 按关键词搜索运动
  static List<ExerciseTemplate> search(String query) {
    if (query.isEmpty) return [];
    final q = query.toLowerCase();
    return templates
        .where((t) =>
            t.name.toLowerCase().contains(q) ||
            t.type.toLowerCase().contains(q) ||
            t.description.toLowerCase().contains(q))
        .take(10)
        .toList();
  }

  /// 根据 MET 值和时长计算消耗
  static double estimateCalories(double caloriesPerMinute, int minutes) {
    return caloriesPerMinute * minutes;
  }

  /// 生成一周运动计划
  /// [goal] 增肌/减脂/保持
  /// [fitnessLevel] 训练水平 'beginner' | 'intermediate' | 'advanced'
  static List<({int dayOffset, ExerciseTemplate template})> generateWeeklyPlan({
    required String goal,
    String fitnessLevel = 'intermediate',
  }) {
    final plan = <({int dayOffset, ExerciseTemplate template})>[];

    switch (goal) {
      case 'cut':
        plan.addAll([
          (dayOffset: 0, template: ExerciseTemplate(name: '跑步', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 10)),
          (dayOffset: 1, template: ExerciseTemplate(name: 'HIIT 高强度间歇', type: 'cardio', defaultMinutes: 20, caloriesPerMinute: 15)),
          (dayOffset: 2, template: ExerciseTemplate(name: '力量训练 - 上肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 7)),
          (dayOffset: 3, template: ExerciseTemplate(name: '跑步', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 10)),
          (dayOffset: 4, template: ExerciseTemplate(name: '力量训练 - 下肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 8)),
          (dayOffset: 5, template: ExerciseTemplate(name: '瑜伽', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 3)),
        ]);
        break;

      case 'bulk':
        plan.addAll([
          (dayOffset: 0, template: ExerciseTemplate(name: '力量训练 - 上肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 7)),
          (dayOffset: 1, template: ExerciseTemplate(name: '力量训练 - 下肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 8)),
          (dayOffset: 3, template: ExerciseTemplate(name: '力量训练 - 上肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 7)),
          (dayOffset: 4, template: ExerciseTemplate(name: '力量训练 - 下肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 8)),
          (dayOffset: 5, template: ExerciseTemplate(name: '核心训练', type: 'strength', defaultMinutes: 20, caloriesPerMinute: 6)),
        ]);
        break;

      default:
        plan.addAll([
          (dayOffset: 0, template: ExerciseTemplate(name: '跑步', type: 'cardio', defaultMinutes: 30, caloriesPerMinute: 10)),
          (dayOffset: 2, template: ExerciseTemplate(name: '力量训练 - 上肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 7)),
          (dayOffset: 4, template: ExerciseTemplate(name: '力量训练 - 下肢', type: 'strength', defaultMinutes: 45, caloriesPerMinute: 8)),
          (dayOffset: 5, template: ExerciseTemplate(name: '瑜伽', type: 'flexibility', defaultMinutes: 30, caloriesPerMinute: 3)),
        ]);
    }

    return plan;
  }

  /// 动态调整计划
  /// 根据本周完成情况决定下周是否加量
  static List<({int dayOffset, ExerciseTemplate template, int adjustedMinutes})>
      adjustPlan({
    required WeeklyExerciseSummary summary,
    required String goal,
    String fitnessLevel = 'intermediate',
  }) {
    final basePlan = generateWeeklyPlan(goal: goal, fitnessLevel: fitnessLevel);

    if (summary.needsIncrease) {
      // 本周全部完成 → 下周 +10% 时长
      return basePlan.map((p) {
        final adjusted =
            (p.template.defaultMinutes * 1.1).round().clamp(15, 90);
        return (
          dayOffset: p.dayOffset,
          template: p.template,
          adjustedMinutes: adjusted,
        );
      }).toList();
    }

    // 保持或稍减
    return basePlan.map((p) {
      final adjusted = p.template.defaultMinutes;
      return (
        dayOffset: p.dayOffset,
        template: p.template,
        adjustedMinutes: adjusted,
      );
    }).toList();
  }

  /// 根据当天时间和已有行程，推荐最佳运动时段
  static ({DateTime start, DateTime end})? suggestExerciseTime({
    required List<ScheduleItem> todaySchedule,
    required ExerciseTemplate template,
    DateTime? wakeUpTime,
  }) {
    // 优先晨练窗口
    final slot = ScheduleEngine.findBestSlot(
      durationMinutes: template.defaultMinutes,
      existingItems: todaySchedule,
      preferredWindow: (
        start: DateTime(DateTime.now().year, DateTime.now().month,
            DateTime.now().day, 6, 0),
        end: DateTime(DateTime.now().year, DateTime.now().month,
            DateTime.now().day, 8, 30),
      ),
      wakeUpTime: wakeUpTime,
    );

    if (slot != null) {
      return (start: slot.start, end: slot.end);
    }

    // 其次晚饭前窗口
    final eveningSlot = ScheduleEngine.findBestSlot(
      durationMinutes: template.defaultMinutes,
      existingItems: todaySchedule,
      preferredWindow: (
        start: DateTime(DateTime.now().year, DateTime.now().month,
            DateTime.now().day, 16, 0),
        end: DateTime(DateTime.now().year, DateTime.now().month,
            DateTime.now().day, 18, 30),
      ),
      wakeUpTime: wakeUpTime,
    );

    if (eveningSlot != null) {
      return (start: eveningSlot.start, end: eveningSlot.end);
    }

    return null;
  }
}
