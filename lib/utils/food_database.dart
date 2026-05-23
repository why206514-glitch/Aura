import 'food_composition.dart';

/// 内置食物数据库
class FoodItem {
  final String name;
  final String category;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double fatPer100g;
  final double carbPer100g;

  const FoodItem({
    required this.name,
    required this.category,
    required this.caloriesPer100g,
    this.proteinPer100g = 0,
    this.fatPer100g = 0,
    this.carbPer100g = 0,
  });
}

class FoodDatabase {
  static List<FoodItem> getFoods() => FoodCompositionData.all;

  static List<FoodItem> search(String query) {
    final q = query.toLowerCase();
    return FoodCompositionData.all
        .where((f) =>
            f.name.toLowerCase().contains(q) ||
            f.category.toLowerCase().contains(q))
        .take(20)
        .toList();
  }

  static FoodItem? findByName(String name) {
    try {
      return FoodCompositionData.all.firstWhere((f) => f.name == name);
    } catch (_) {
      return null;
    }
  }

}
