/// 食材模型
class Ingredient {
  final String id;
  final String name; // 食材名称
  final double quantity; // 数量
  final String unit; // 单位（克/个/毫升/把/根/包）
  final String category; // 分类（蔬菜/肉类/主食/调味品/乳制品/水果/其他）
  final DateTime addedAt; // 添加时间
  final DateTime? expiresAt; // 过期时间（可选）

  Ingredient({
    required this.id,
    required this.name,
    required this.quantity,
    this.unit = '克',
    this.category = '其他',
    DateTime? addedAt,
    this.expiresAt,
  }) : addedAt = addedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'category': category,
        'addedAt': addedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
      };

  factory Ingredient.fromMap(Map<String, dynamic> map) => Ingredient(
        id: map['id'] as String,
        name: map['name'] as String,
        quantity: (map['quantity'] as num).toDouble(),
        unit: map['unit'] as String? ?? '克',
        category: map['category'] as String? ?? '其他',
        addedAt: DateTime.parse(map['addedAt'] as String),
        expiresAt: map['expiresAt'] != null
            ? DateTime.parse(map['expiresAt'] as String)
            : null,
      );
}

/// AI 推荐食谱结果
class RecipeSuggestion {
  final String name; // 菜名
  final List<String> usedIngredients; // 用到的食材
  final List<String> steps; // 简要步骤
  final int cookMinutes; // 烹饪时间（分钟）
  final String difficulty; // 难度：简单/中等/复杂

  RecipeSuggestion({
    required this.name,
    required this.usedIngredients,
    required this.steps,
    this.cookMinutes = 15,
    this.difficulty = '简单',
  });
}
