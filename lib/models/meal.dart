/// 饮食记录
class MealRecord {
  final String id;
  final String name;
  final DateTime time;
  final String mealType; // 'breakfast' | 'lunch' | 'dinner' | 'snack'
  final double calories;
  final double proteinGrams;
  final double fatGrams;
  final double carbGrams;
  final String? notes;
  final String? imagePath; // 拍照识食的图片路径
  final DateTime createdAt;

  MealRecord({
    required this.id,
    required this.name,
    required this.time,
    required this.mealType,
    required this.calories,
    this.proteinGrams = 0,
    this.fatGrams = 0,
    this.carbGrams = 0,
    this.notes,
    this.imagePath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'time': time.toIso8601String(),
        'mealType': mealType,
        'calories': calories,
        'proteinGrams': proteinGrams,
        'fatGrams': fatGrams,
        'carbGrams': carbGrams,
        'notes': notes,
        'imagePath': imagePath,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MealRecord.fromMap(Map<String, dynamic> m) => MealRecord(
        id: m['id'],
        name: m['name'],
        time: DateTime.parse(m['time']),
        mealType: m['mealType'],
        calories: (m['calories'] as num).toDouble(),
        proteinGrams: (m['proteinGrams'] as num?)?.toDouble() ?? 0,
        fatGrams: (m['fatGrams'] as num?)?.toDouble() ?? 0,
        carbGrams: (m['carbGrams'] as num?)?.toDouble() ?? 0,
        notes: m['notes'],
        imagePath: m['imagePath'],
        createdAt: DateTime.parse(m['createdAt']),
      );
}

/// 当日饮食总结
class DailyDietSummary {
  final DateTime date;
  final double totalCalories;
  final double totalProtein;
  final double totalFat;
  final double totalCarbs;
  final double targetCalories;
  final double remaining;

  DailyDietSummary({
    required this.date,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalFat,
    required this.totalCarbs,
    required this.targetCalories,
    required this.remaining,
  });

  double get progressPercent =>
      targetCalories > 0 ? (totalCalories / targetCalories).clamp(0, 1) : 0;
}
