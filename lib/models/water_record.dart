/// 饮水记录
class WaterRecord {
  final String id;
  final DateTime time;
  final int ml; // 饮水量（毫升）
  final DateTime createdAt;

  WaterRecord({
    required this.id,
    required this.time,
    required this.ml,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'time': time.toIso8601String(),
        'ml': ml,
        'createdAt': createdAt.toIso8601String(),
      };

  factory WaterRecord.fromMap(Map<String, dynamic> m) => WaterRecord(
        id: m['id'],
        time: DateTime.parse(m['time']),
        ml: m['ml'],
        createdAt: DateTime.parse(m['createdAt']),
      );
}

/// 烹饪方式枚举
class CookingMethod {
  final String id;
  final String label;
  final double calorieMultiplier; // 相对于基础做法的热量倍数

  const CookingMethod({
    required this.id,
    required this.label,
    required this.calorieMultiplier,
  });

  static const List<CookingMethod> all = [
    CookingMethod(id: 'steamed', label: '清蒸', calorieMultiplier: 1.0),
    CookingMethod(id: 'boiled', label: '水煮', calorieMultiplier: 1.0),
    CookingMethod(id: 'raw', label: '生食/凉拌', calorieMultiplier: 1.0),
    CookingMethod(id: 'grilled', label: '烤制', calorieMultiplier: 1.15),
    CookingMethod(id: 'stir_fried', label: '清炒', calorieMultiplier: 1.2),
    CookingMethod(id: 'braised', label: '红烧', calorieMultiplier: 1.3),
    CookingMethod(id: 'deep_fried', label: '油炸', calorieMultiplier: 1.5),
    CookingMethod(id: 'salt_baked', label: '盐焗', calorieMultiplier: 1.25),
    CookingMethod(id: 'soup', label: '汤羹', calorieMultiplier: 0.85),
    CookingMethod(id: 'unknown', label: '不确定', calorieMultiplier: 1.1),
  ];

  static CookingMethod fromId(String id) =>
      all.firstWhere((m) => m.id == id, orElse: () => all.last);
}
