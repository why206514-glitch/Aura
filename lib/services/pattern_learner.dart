import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 行为模式学习器
///
/// 记录用户的饮食、运动习惯，基于频率统计改进后续推荐。
/// 数据持久化到 shared_preferences，以 JSON 格式存储。
class PatternLearner {
  static const String _key = 'pattern_data';

  Map<String, int> _foodCounts = {};
  Map<String, int> _exerciseCounts = {};

  bool _loaded = false;

  // ============================================================
  // 初始化
  // ============================================================

  Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _foodCounts = _toIntMap(data['foods'] as Map?);
        _exerciseCounts = _toIntMap(data['exercises'] as Map?);
      } catch (_) {
        // 数据损坏，用空映射从头开始
        _foodCounts = {};
        _exerciseCounts = {};
      }
    }
    _loaded = true;
  }

  Map<String, int> _toIntMap(Map? raw) {
    if (raw == null) return {};
    return raw.map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
  }

  // ============================================================
  // 记录
  // ============================================================

  /// 记录一次食物选择（保存时调用）
  Future<void> recordFood(String name) async {
    await init();
    final clean = _clean(name);
    _foodCounts[clean] = (_foodCounts[clean] ?? 0) + 1;
    await _save();
  }

  /// 记录一次运动选择（保存时调用）
  Future<void> recordExercise(String name) async {
    await init();
    final clean = _clean(name);
    _exerciseCounts[clean] = (_exerciseCounts[clean] ?? 0) + 1;
    await _save();
  }

  // ============================================================
  // 查询
  // ============================================================

  /// 最常吃的食物，按频率降序
  Future<List<({String name, int count})>> topFoods({int limit = 8}) async {
    await init();
    return _topN(_foodCounts, limit);
  }

  /// 最常做的运动，按频率降序
  Future<List<({String name, int count})>> topExercises({int limit = 5}) async {
    await init();
    return _topN(_exerciseCounts, limit);
  }

  /// 某食物被记录次数
  Future<int> foodCount(String name) async {
    await init();
    return _foodCounts[_clean(name)] ?? 0;
  }

  /// 是否有足够的偏好数据（至少 3 种食物被记录过）
  Future<bool> get hasEnoughData async {
    await init();
    return _foodCounts.values.where((c) => c > 0).length >= 3;
  }

  // ============================================================
  // 内部
  // ============================================================

  List<({String name, int count})> _topN(Map<String, int> map, int limit) {
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted
        .take(limit)
        .map((e) => (name: e.key, count: e.value))
        .toList();
  }

  String _clean(String s) => s.trim();

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonEncode({
      'foods': _foodCounts,
      'exercises': _exerciseCounts,
    });
    await prefs.setString(_key, data);
  }
}
