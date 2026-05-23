/// 运动记录
class ExerciseRecord {
  final String id;
  final String name;
  final DateTime startTime;
  final DateTime endTime;
  final String type; // 'cardio' | 'strength' | 'flexibility' | 'other'
  final double caloriesBurned;
  final String? notes;
  final int? setsCompleted;
  final int? repsPerSet;
  final double? weightKg; // 负重
  final DateTime createdAt;

  ExerciseRecord({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.type,
    required this.caloriesBurned,
    this.notes,
    this.setsCompleted,
    this.repsPerSet,
    this.weightKg,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Duration get duration => endTime.difference(startTime);
  int get durationMinutes => duration.inMinutes;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'type': type,
        'caloriesBurned': caloriesBurned,
        'notes': notes,
        'setsCompleted': setsCompleted,
        'repsPerSet': repsPerSet,
        'weightKg': weightKg,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ExerciseRecord.fromMap(Map<String, dynamic> m) => ExerciseRecord(
        id: m['id'],
        name: m['name'],
        startTime: DateTime.parse(m['startTime']),
        endTime: DateTime.parse(m['endTime']),
        type: m['type'],
        caloriesBurned: (m['caloriesBurned'] as num).toDouble(),
        notes: m['notes'],
        setsCompleted: m['setsCompleted'],
        repsPerSet: m['repsPerSet'],
        weightKg: (m['weightKg'] as num?)?.toDouble(),
        createdAt: DateTime.parse(m['createdAt']),
      );
}

/// 每周运动统计
class WeeklyExerciseSummary {
  final DateTime weekStart;
  final int totalMinutes;
  final double totalCaloriesBurned;
  final int workoutDays;
  final int targetMinutes; // 本周目标分钟数
  final int targetDays; // 本周目标天数

  WeeklyExerciseSummary({
    required this.weekStart,
    required this.totalMinutes,
    required this.totalCaloriesBurned,
    required this.workoutDays,
    required this.targetMinutes,
    required this.targetDays,
  });

  double get minutesProgress =>
      targetMinutes > 0 ? (totalMinutes / targetMinutes).clamp(0, 1) : 0;

  double get daysProgress =>
      targetDays > 0 ? (workoutDays / targetDays).clamp(0, 1) : 0;

  /// 是否需要增加强度
  bool get needsIncrease => minutesProgress >= 1.0 && daysProgress >= 1.0;

  /// 是否落后
  bool get isBehind => minutesProgress < 0.5 || daysProgress < 0.5;
}
