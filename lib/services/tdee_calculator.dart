import 'dart:math';
import '../models/user_profile.dart';

/// TDEE 计算器
/// 使用 Mifflin-St Jeor 公式
class TDEECalculator {
  /// 活动系数
  static const Map<String, double> activityMultipliers = {
    'sedentary': 1.2, // 久坐不动
    'light': 1.375, // 轻度活动（每周 1-3 天）
    'moderate': 1.55, // 中度活动（每周 3-5 天）
    'active': 1.725, // 高度活动（每周 6-7 天）
    'very_active': 1.9, // 极高强度（运动员/体力劳动）
  };

  /// 计算 BMR（基础代谢率）
  static double calculateBMR(UserProfile profile) {
    // Mifflin-St Jeor 公式
    if (profile.gender == 'male') {
      return 10 * profile.weightKg +
          6.25 * profile.heightCm -
          5 * profile.age +
          5;
    } else {
      return 10 * profile.weightKg +
          6.25 * profile.heightCm -
          5 * profile.age -
          161;
    }
  }

  /// 计算 TDEE（每日总能量消耗）
  static double calculateTDEE(double bmr, String activityLevel) {
    final multiplier = activityMultipliers[activityLevel] ?? 1.2;
    return bmr * multiplier;
  }

  /// 计算目标热量
  static double calculateTargetCalories(double tdee, String goal) {
    switch (goal) {
      case 'cut':
        return tdee - 500; // 减脂：每日赤字 500kcal
      case 'bulk':
        return tdee + 300; // 增肌：每日盈余 300kcal
      default:
        return tdee; // 保持
    }
  }

  /// 计算宏量营养素分配
  static ({double protein, double fat, double carbs}) calculateMacros(
    double targetCalories,
    double weightKg,
    String goal,
  ) {
    double proteinGrams;
    double fatGrams;
    double carbGrams;

    switch (goal) {
      case 'cut':
        // 减脂：高蛋白（2.2g/kg），中等脂肪，低碳水
        proteinGrams = weightKg * 2.2;
        fatGrams = weightKg * 1.0;
        carbGrams = (targetCalories - proteinGrams * 4 - fatGrams * 9) / 4;
        break;
      case 'bulk':
        // 增肌：高蛋白（2.0g/kg），中等脂肪，高碳水
        proteinGrams = weightKg * 2.0;
        fatGrams = weightKg * 0.8;
        carbGrams = (targetCalories - proteinGrams * 4 - fatGrams * 9) / 4;
        break;
      default:
        // 保持：均衡
        proteinGrams = weightKg * 1.6;
        fatGrams = targetCalories * 0.25 / 9;
        carbGrams = (targetCalories - proteinGrams * 4 - fatGrams * 9) / 4;
    }

    return (
      protein: max(0, proteinGrams),
      fat: max(0, fatGrams),
      carbs: max(0, carbGrams),
    );
  }

  /// 完整计算
  static TDEEResult calculate(UserProfile profile) {
    final bmr = calculateBMR(profile);
    final tdee = calculateTDEE(bmr, profile.activityLevel);
    final targetCalories = calculateTargetCalories(tdee, profile.goal);
    final macros =
        calculateMacros(targetCalories, profile.weightKg, profile.goal);

    return TDEEResult(
      bmr: roundTo(bmr, 0),
      tdee: roundTo(tdee, 0),
      targetCalories: roundTo(targetCalories, 0),
      proteinGrams: roundTo(macros.protein, 0),
      fatGrams: roundTo(macros.fat, 0),
      carbGrams: roundTo(macros.carbs, 0),
    );
  }

  static double roundTo(double value, int decimals) {
    final factor = pow(10, decimals);
    return (value * factor).roundToDouble() / factor;
  }
}
