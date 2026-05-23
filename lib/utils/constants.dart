class AppConstants {
  // 应用名称
  static const String appName = 'Aura';

  // 默认起床时间
  static const int defaultWakeHour = 7;
  static const int defaultWakeMinute = 0;

  // 运动目标（分钟/周）
  static const Map<String, int> weeklyExerciseTargets = {
    'cut': 200, // 减脂：每周 200 分钟
    'bulk': 180, // 增肌：每周 180 分钟
    'maintain': 150, // 保持：每周 150 分钟
  };

  // 运动目标（天/周）
  static const Map<String, int> weeklyDayTargets = {
    'cut': 5,
    'bulk': 4,
    'maintain': 3,
  };

  // 热量调整值
  static const double cutDeficit = 500; // 减脂赤字
  static const double bulkSurplus = 300; // 增肌盈余

  // 餐食比例（正常起床）
  static const Map<String, double> mealRatios = {
    'breakfast': 0.25,
    'lunch': 0.35,
    'dinner': 0.25,
    'snack': 0.15,
  };

  // 餐食比例（起晚了，合并早午餐）
  static const Map<String, double> lateMealRatios = {
    'brunch': 0.40,
    'dinner': 0.40,
    'snack': 0.20,
  };

  // 主题色彩
  static const int primaryColor = 0xFF2C2C2C;
  static const int accentColor = 0xFF4A7C59;
  static const int warningColor = 0xFFE8A838;
  static const int dangerColor = 0xFFC0392B;
  static const int bgColor = 0xFFFAF8F5;
  static const int surfaceColor = 0xFFFFFFFF;
  static const int textPrimary = 0xFF1A1A1A;
  static const int textSecondary = 0xFF6B6B6B;
  static const int borderColor = 0xFFE8E4DE;

  // 常见的 MET 值（用于估算热量消耗）
  static const Map<String, double> metValues = {
    'running_6mph': 9.8,
    'running_5mph': 8.3,
    'cycling_moderate': 7.5,
    'swimming': 8.0,
    'weight_training': 6.0,
    'yoga': 3.0,
    'hiit': 12.0,
    'walking': 3.5,
  };

  /// 根据 MET 值和体重估算热量消耗 (kcal/min)
  static double caloriesFromMET(double met, double weightKg, int minutes) {
    return met * weightKg * minutes / 60;
  }
}
