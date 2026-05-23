/// 用户身体数据 & 目标
class UserProfile {
  final String id;
  final String name;
  final String gender; // 'male' | 'female'
  final int age;
  final double heightCm;
  final double weightKg;
  final String goal; // 'cut' 减脂 | 'maintain' 保持 | 'bulk' 增肌
  final String
      activityLevel; // 'sedentary' | 'light' | 'moderate' | 'active' | 'very_active'
  final DateTime createdAt;

  UserProfile({
    required this.id,
    required this.name,
    required this.gender,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.activityLevel,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'gender': gender,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'goal': goal,
        'activityLevel': activityLevel,
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
        id: m['id'],
        name: m['name'],
        gender: m['gender'],
        age: m['age'],
        heightCm: (m['heightCm'] as num).toDouble(),
        weightKg: (m['weightKg'] as num).toDouble(),
        goal: m['goal'],
        activityLevel: m['activityLevel'],
        createdAt: DateTime.parse(m['createdAt']),
      );

  UserProfile copyWith({
    double? weightKg,
    String? goal,
    String? activityLevel,
  }) =>
      UserProfile(
        id: id,
        name: name,
        gender: gender,
        age: age,
        heightCm: heightCm,
        weightKg: weightKg ?? this.weightKg,
        goal: goal ?? this.goal,
        activityLevel: activityLevel ?? this.activityLevel,
        createdAt: createdAt,
      );
}

/// TDEE 计算结果
class TDEEResult {
  final double bmr; // 基础代谢
  final double tdee; // 每日总消耗
  final double targetCalories; // 目标热量（增肌+300 / 减脂-500）
  final double proteinGrams; // 推荐蛋白质 (g)
  final double fatGrams; // 推荐脂肪 (g)
  final double carbGrams; // 推荐碳水 (g)

  TDEEResult({
    required this.bmr,
    required this.tdee,
    required this.targetCalories,
    required this.proteinGrams,
    required this.fatGrams,
    required this.carbGrams,
  });
}
