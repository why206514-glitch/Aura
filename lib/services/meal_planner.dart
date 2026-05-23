import 'dart:math';
import '../models/user_profile.dart';
import '../models/meal.dart';
import '../models/schedule.dart';
import '../services/schedule_engine.dart';
import '../utils/food_database.dart';

/// 单餐建议
class MealSuggestion {
  final String mealType;
  final double targetCalories;
  final List<String> foodIdeas;
  final DateTime suggestedTime;

  MealSuggestion({
    required this.mealType,
    required this.targetCalories,
    required this.foodIdeas,
    required this.suggestedTime,
  });
}

/// 一天饮食计划
class DailyMealPlan {
  final DateTime date;
  final double totalTargetCalories;
  final double breakfastCalories;
  final double lunchCalories;
  final double dinnerCalories;
  final double snackCalories;
  final List<MealSuggestion> suggestions;
  final String? note; // 特殊说明，如"今天起晚了，合并早午餐"

  DailyMealPlan({
    required this.date,
    required this.totalTargetCalories,
    required this.breakfastCalories,
    required this.lunchCalories,
    required this.dinnerCalories,
    required this.snackCalories,
    required this.suggestions,
    this.note,
  });
}

class MealPlanner {
  /// 根据当天情况生成饮食计划
  /// [wakeUpTime] 实际起床时间
  /// [exercisesToday] 今天已做的运动（运动日多吃一点）
  /// [todaysMeals] 今天已吃的
  static DailyMealPlan generateDailyPlan({
    required TDEEResult tdee,
    required DateTime wakeUpTime,
    required List<ScheduleItem> todaySchedule,
    List<MealRecord> todaysMeals = const [],
    double exerciseCaloriesBurned = 0,
  }) {
    final now = DateTime.now();
    final totalTarget = tdee.targetCalories + exerciseCaloriesBurned;

    // 已经吃过的热量
    final alreadyEaten = todaysMeals.fold(0.0, (sum, m) => sum + m.calories);
    final remaining = max(0, totalTarget - alreadyEaten);

    // 判断是否起晚了
    final isLateWakeUp = wakeUpTime.hour >= 11;
    String? note;

    double breakfastCals, lunchCals, dinnerCals, snackCals;

    if (isLateWakeUp) {
      // 起晚了：合并早午餐
      note = '今天起晚了，早午餐合并，总热量不变';
      breakfastCals = 0;
      lunchCals = remaining * 0.40; // 早午餐
      dinnerCals = remaining * 0.40;
      snackCals = remaining * 0.20;
    } else {
      breakfastCals = totalTarget * 0.25;
      lunchCals = totalTarget * 0.35;
      dinnerCals = totalTarget * 0.25;
      snackCals = totalTarget * 0.15;
    }

    // 减去已吃的
    if (alreadyEaten > 0) {
      // 按比例从剩余餐食中扣除
      final factor = remaining / totalTarget;
      lunchCals *= factor;
      dinnerCals *= factor;
      snackCals *= factor;
    }

    // 生成餐食建议
    final mealTimes = ScheduleEngine.suggestMealTimes(
      wakeUpTime: wakeUpTime,
      existingItems: todaySchedule,
    );

    final suggestions = <MealSuggestion>[];

    for (final mt in mealTimes) {
      if (mt.suggestedTime.isBefore(now) && todaysMeals.isNotEmpty) {
        continue; // 已过时间且有进食记录，跳过
      }

      double targetCals;
      switch (mt.mealType) {
        case 'breakfast':
          targetCals = breakfastCals;
          break;
        case 'brunch':
          targetCals = lunchCals;
          break;
        case 'lunch':
          targetCals = lunchCals;
          break;
        case 'dinner':
          targetCals = dinnerCals;
          break;
        default:
          targetCals = snackCals;
      }

      // 匹配食物库中的建议
      final ideas = suggestFoods(mt.mealType, targetCals, tdee);

      suggestions.add(MealSuggestion(
        mealType: mt.mealType,
        targetCalories: targetCals,
        foodIdeas: ideas,
        suggestedTime: mt.suggestedTime,
      ));
    }

    return DailyMealPlan(
      date: DateTime.now(),
      totalTargetCalories: totalTarget,
      breakfastCalories: breakfastCals,
      lunchCalories: lunchCals,
      dinnerCalories: dinnerCals,
      snackCalories: snackCals,
      suggestions: suggestions,
      note: note,
    );
  }

  /// 根据餐食类型和目标热量推荐食物
  static List<String> suggestFoods(
      String mealType, double targetCalories, TDEEResult tdee) {
    final allFoods = FoodDatabase.getFoods();

    // 根据不同餐食类型筛选
    final suitable = allFoods.where((f) {
      switch (mealType) {
        case 'breakfast':
          return f.category == '早餐' || f.category == '饮品';
        case 'brunch':
          return f.category == '主食' ||
              f.category == '蛋白质' ||
              f.category == '蔬菜';
        case 'lunch':
        case 'dinner':
          return f.category == '主食' ||
              f.category == '蛋白质' ||
              f.category == '蔬菜';
        default:
          return f.category == '零食' || f.category == '水果';
      }
    }).toList();

    // 简单贪心：选热量最接近目标的组合
    final ideas = <String>[];
    var remaining = targetCalories;

    suitable.shuffle();
    for (final food in suitable) {
      if (remaining <= 50) break;
      if (food.caloriesPer100g <= remaining * 1.2) {
        final grams =
            min(200, (remaining / food.caloriesPer100g * 100).round());
        ideas.add(
            '${food.name} ${grams}g (约${(food.caloriesPer100g * grams / 100).round()}kcal)');
        remaining -= food.caloriesPer100g * grams / 100;
      }
    }

    if (ideas.isEmpty) {
      ideas.add('自由搭配，控制在 ${targetCalories.round()}kcal 以内');
    }

    return ideas;
  }

  /// 动态调整饮食计划
  /// 当用户吃了一餐后，重新计算后续餐食
  static DailyMealPlan adjustAfterMeal({
    required DailyMealPlan currentPlan,
    required List<MealRecord> todaysMeals,
    required TDEEResult tdee,
    required DateTime wakeUpTime,
    required List<ScheduleItem> todaySchedule,
  }) {
    final totalEaten = todaysMeals.fold(0.0, (s, m) => s + m.calories);
    final overBudget = totalEaten - tdee.targetCalories;

    if (overBudget > 0) {
      // 超了，后续餐食缩减
      return generateDailyPlan(
        tdee: tdee,
        wakeUpTime: wakeUpTime,
        todaySchedule: todaySchedule,
        todaysMeals: todaysMeals,
      );
    }

    return currentPlan;
  }
}
