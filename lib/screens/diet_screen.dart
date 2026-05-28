import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../models/meal.dart';
import '../models/user_profile.dart';
import '../models/water_record.dart';
import '../utils/food_composition.dart';
import '../services/database_service.dart';
import '../services/meal_planner.dart';
import '../services/vision_service.dart';
import '../services/pattern_learner.dart';
import '../screens/ingredient_screen.dart';
import '../utils/food_database.dart';

class DietScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const DietScreen({super.key, required this.onChanged});

  @override
  State<DietScreen> createState() => _DietScreenState();
}

class _DietScreenState extends State<DietScreen> {
  final PatternLearner _learner = PatternLearner();
  List<MealRecord> _todayMeals = [];
  List<WaterRecord> _todayWater = [];
  DailyMealPlan? _plan;
  TDEEResult? _tdee;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  int get _totalWaterMl => _todayWater.fold(0, (s, w) => s + w.ml);

  Future<void> _loadData() async {
    final state = context.read<AppState>();
    final meals = await DatabaseService.getMealsForDate(DateTime.now());
    final water = await DatabaseService.getWaterForDate(DateTime.now());
    _tdee = state.tdee;

    if (_tdee != null) {
      _plan = MealPlanner.generateDailyPlan(
        tdee: _tdee!,
        wakeUpTime: DateTime.now(),
        todaySchedule: [],
        todaysMeals: meals,
      );
    }

    if (mounted) {
      setState(() {
        _todayMeals = meals;
        _todayWater = water;
      });
    }
    widget.onChanged();
  }

  Future<void> _addWater(int ml) async {
    final record = WaterRecord(
      id: const Uuid().v4(),
      time: DateTime.now(),
      ml: ml,
    );
    try {
      await DatabaseService.saveWater(record);
      _loadData();
    } catch (e) {
      _showError('保存失败，请重试');
    }
  }

  Future<void> _deleteWater(String id) async {
    try {
      await DatabaseService.deleteWater(id);
      _loadData();
    } catch (e) {
      _showError('删除失败，请重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalCalories = _todayMeals.fold(0.0, (s, m) => s + m.calories);
    final totalProtein = _todayMeals.fold(0.0, (s, m) => s + m.proteinGrams);
    final totalFat = _todayMeals.fold(0.0, (s, m) => s + m.fatGrams);
    final totalCarbs = _todayMeals.fold(0.0, (s, m) => s + m.carbGrams);
    final targetCals = _tdee?.targetCalories ?? 2000;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('饮食'),
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt_outlined, size: 22),
            tooltip: '拍照识食',
            onPressed: () => _showImagePicker(),
          ),
          IconButton(
            icon: const Icon(Icons.kitchen, size: 22),
            tooltip: '我的食材',
            onPressed: () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const IngredientScreen()));
            },
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 24),
            onPressed: () => _showAddMealDialog(),
          ),
        ],
      ),
      body: RepaintBoundary(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 热量概览
              _CalorieOverview(
                consumed: totalCalories,
                target: targetCals,
                protein: totalProtein,
                fat: totalFat,
                carbs: totalCarbs,
                proteinTarget: _tdee?.proteinGrams ?? 0,
                fatTarget: _tdee?.fatGrams ?? 0,
                carbTarget: _tdee?.carbGrams ?? 0,
              ),
              const SizedBox(height: 20),

              // 今日饮食计划
              if (_plan != null) ...[
                if (_plan!.note != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8A838).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline,
                            color: Color(0xFFE8A838), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _plan!.note!,
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFFE8A838)),
                          ),
                        ),
                      ],
                    ),
                  ),
                const Text(
                  '今日建议',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 12),
                ...(_plan?.suggestions.map((s) => _MealSuggestionCard(
                          suggestion: s,
                        )) ??
                    []),
                const SizedBox(height: 8),
              ],

              // 饮水量追踪
              const SizedBox(height: 20),
              _WaterTracker(
                totalMl: _totalWaterMl,
                onAdd: _addWater,
                onDelete: _deleteWater,
                records: _todayWater,
              ),
              const SizedBox(height: 12),

              // 分隔线
              const Divider(color: Color(0xFFE8E4DE)),
              const SizedBox(height: 8),

              // 今日已记录
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '今日记录',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  Text(
                    '${_todayMeals.length} 餐',
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFFB0B0B0)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_todayMeals.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                      '还没有记录饮食\n点击右上角 + 开始记录',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFB0B0B0), fontSize: 14),
                    ),
                  ),
                )
              else
                ..._todayMeals.map((m) => _MealTile(
                      meal: m,
                      onDelete: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('确认删除'),
                            content: Text('确定要删除「${m.name}」吗？此操作不可撤销。'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('取消')),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('删除',
                                    style: TextStyle(color: Color(0xFFC0392B))),
                              ),
                            ],
                          ),
                        );
                        if (confirm != true) return;
                        try {
                          await DatabaseService.deleteMeal(m.id);
                          _loadData();
                        } catch (e) {
                          _showError('删除失败，请重试');
                        }
                      },
                    )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showImagePicker() async {
    final picker = ImagePicker();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    iconSize: 48,
                    icon:
                        const Icon(Icons.camera_alt, color: Color(0xFF4A7C59)),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final picked = await picker.pickImage(
                        source: ImageSource.camera,
                        maxWidth: 2048,
                        maxHeight: 2048,
                      );
                      if (picked != null) {
                        _processFoodImage(picked.path);
                      }
                    },
                  ),
                  const Text('拍照', style: TextStyle(fontSize: 12)),
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    iconSize: 48,
                    icon: const Icon(Icons.photo_library,
                        color: Color(0xFF4A7C59)),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final picked = await picker.pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 2048,
                        maxHeight: 2048,
                      );
                      if (picked != null) {
                        _processFoodImage(picked.path);
                      }
                    },
                  ),
                  const Text('相册', style: TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _processFoodImage(String imagePath) async {
    // 显示加载中
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                const Text('正在识别食物...', style: TextStyle(fontSize: 14)),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消',
                      style: TextStyle(color: Color(0xFF999999))),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final result = await VisionService.recognizeFoodQuick(imagePath);

    if (!mounted) return;
    Navigator.pop(context); // 关闭加载中

    switch (result) {
      case VisionSuccess(data: final results):
        _showFoodRecognitionResult(results, imagePath);
      case VisionNoFood():
        _showError('未识别到食物，请确认图片中包含食物');
      case VisionError(message: final msg):
        _showError(msg);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFC0392B),
      ),
    );
  }

  void _showFoodRecognitionResult(
      List<FoodRecognitionResult> foods, String imagePath) {
    final preciseCache = <int, _PreciseData>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final gramsList = foods.map((f) => f.estimatedWeight).toList();
        final mealTypeList = foods.map((_) => 'lunch').toList();
        final currentCalories =
            foods.map((f) => ValueNotifier(f.estimatedCalories)).toList();
        var isDetailLoading = false;
        var detailLoadingIndex = -1;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome,
                          color: Color(0xFF4A7C59), size: 20),
                      const SizedBox(width: 8),
                      Text('AI 识别结果（${foods.length}种）',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (int i = 0; i < foods.length; i++) ...[
                    _buildFoodCard(
                      foods[i],
                      i,
                      gramsList[i],
                      currentCalories[i],
                      gramsList,
                      currentCalories,
                      setModalState,
                      preciseCache,
                      imagePath,
                      isDetailLoading,
                      detailLoadingIndex,
                      (v) {
                        isDetailLoading = v.$1;
                        detailLoadingIndex = v.$2;
                        setModalState(() {});
                      },
                      mealTypeList,
                    ),
                    if (i < foods.length - 1) const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        int saved = 0;
                        for (int i = 0; i < foods.length; i++) {
                          final f = foods[i];
                          final ratio = gramsList[i] / f.estimatedWeight;
                          var cal = f.estimatedCalories * ratio;
                          var p = 0.0, ft = 0.0, c = 0.0, method = '';
                          final cache = preciseCache[i];
                          if (cache != null) {
                            method = cache.method;
                            cal =
                                f.estimatedCalories * cache.multiplier * ratio;
                            p = cache.protein * ratio;
                            ft = cache.fat * ratio;
                            c = cache.carbs * ratio;
                          } else {
                            // 兜底：从食物成分表获取宏量营养素
                            final lookup = _lookupMacros(f.name);
                            p = lookup.protein * ratio;
                            ft = lookup.fat * ratio;
                            c = lookup.carbs * ratio;
                          }
                          final notes =
                              method.isNotEmpty ? 'AI识别·$method' : 'AI识别';
                          final meal = MealRecord(
                            id: const Uuid().v4(),
                            name: f.name,
                            time: DateTime.now().add(Duration(seconds: saved)),
                            mealType: mealTypeList[i],
                            calories: cal,
                            proteinGrams: p,
                            fatGrams: ft,
                            carbGrams: c,
                            notes: notes,
                          );
                          try {
                            await DatabaseService.saveMeal(meal);
                            _learner.recordFood(f.name);
                            saved++;
                          } catch (e) {
                            print('[Diet] 保存失败: $e');
                          }
                        }
                        _loadData();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text('保存 ${foods.length} 项'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 查找食物在成分表中的宏量营养素（兜底）
  ({double protein, double fat, double carbs}) _lookupMacros(String name) {
    // 去掉括号和多余描述，提取核心食物名
    final cleanName = name.replaceAll(RegExp(r'[（(].*[）)]'), '').trim();

    // 1. 精确匹配
    for (final f in FoodCompositionData.all) {
      if (f.name == cleanName || f.name.contains(cleanName)) {
        return (protein: f.proteinPer100g, fat: f.fatPer100g, carbs: f.carbPer100g);
      }
    }

    // 2. 关键词拆分匹配（取 2 字及以上词组）
    final keywords = <String>[];
    for (var i = 0; i < cleanName.length - 1; i++) {
      for (var j = i + 2; j <= cleanName.length; j++) {
        keywords.add(cleanName.substring(i, j));
      }
    }
    // 按长度降序，优先匹配长词
    keywords.sort((a, b) => b.length.compareTo(a.length));

    for (final kw in keywords) {
      for (final f in FoodCompositionData.all) {
        if (f.name.contains(kw)) {
          return (protein: f.proteinPer100g, fat: f.fatPer100g, carbs: f.carbPer100g);
        }
      }
    }

    return (protein: 0, fat: 0, carbs: 0);
  }

  Widget _buildMacroRow(
      FoodRecognitionResult food, int index, Map<int, _PreciseData> cache) {
    final precise = cache[index];
    final lookup = _lookupMacros(food.name);

    final p = precise?.protein ?? lookup.protein;
    final f = precise?.fat ?? lookup.fat;
    final c = precise?.carbs ?? lookup.carbs;

    if (p == 0 && f == 0 && c == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        '蛋白 ${p.toStringAsFixed(1)}g · '
        '脂肪 ${f.toStringAsFixed(1)}g · '
        '碳水 ${c.toStringAsFixed(1)}g',
        style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
      ),
    );
  }

  Widget _buildFoodCard(
    FoodRecognitionResult food,
    int index,
    double grams,
    ValueNotifier<double> calNotifier,
    List<double> gramsList,
    List<ValueNotifier<double>> calNotifiers,
    void Function(void Function()) setModalState,
    Map<int, _PreciseData> preciseCache,
    String imagePath,
    bool isDetailLoading,
    int detailLoadingIndex,
    void Function((bool, int)) setDetailLoading,
    List<String> mealTypeList,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3EF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 食物名 + 热量
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              '${index + 1}. ${food.name}',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A1A)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              softWrap: true,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            food.isBeverage
                ? '${food.estimatedCalories.round()} kcal / ${food.estimatedWeight.round()}ml'
                : '${food.estimatedCalories.round()} kcal / ${food.estimatedWeight.round()}g',
            style: const TextStyle(fontSize: 14, color: Color(0xFF4A7C59)),
          ),

          // 宏量营养素
          _buildMacroRow(food, index, preciseCache),

          const SizedBox(height: 8),

          // 份量调整
          Row(
            children: [
              const Text('份量: ', style: TextStyle(fontSize: 13)),
              SizedBox(
                width: 80,
                child: TextField(
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  keyboardType: TextInputType.number,
                  controller:
                      TextEditingController(text: grams.round().toString()),
                  onChanged: (v) {
                    final g = double.tryParse(v) ?? food.estimatedWeight;
                    setModalState(() {
                      gramsList[index] = g;
                      calNotifier.value =
                          food.estimatedCalories * g / food.estimatedWeight;
                    });
                  },
                ),
              ),
              const SizedBox(width: 4),
              Text(food.isBeverage ? 'ml' : 'g',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0))),
              const Spacer(),
              ValueListenableBuilder(
                valueListenable: calNotifier,
                builder: (_, cal, __) => Text('${cal.round()} kcal',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4A7C59))),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 餐食类型（每个食物可单独选择）
          Wrap(
            spacing: 6,
            children: [
              ('breakfast', '早餐'),
              ('lunch', '午餐'),
              ('dinner', '晚餐'),
              ('snack', '加餐'),
            ].map((t) {
              final selected = mealTypeList[index] == t.$1;
              return ChoiceChip(
                label: Text(t.$2, style: const TextStyle(fontSize: 11)),
                selected: selected,
                onSelected: (_) =>
                    setModalState(() => mealTypeList[index] = t.$1),
                selectedColor: const Color(0xFF4A7C59),
                labelStyle: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF1A1A1A),
                    fontSize: 11),
              );
            }).toList(),
          ),

          // 精确计算结果（缓存的）
          if (preciseCache.containsKey(index)) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xFFE8E4DE)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _nutrientBox('蛋白质', '${preciseCache[index]!.protein.round()}g',
                    const Color(0xFF4A7C59)),
                _nutrientBox('脂肪', '${preciseCache[index]!.fat.round()}g',
                    const Color(0xFFE8A838)),
                _nutrientBox('碳水', '${preciseCache[index]!.carbs.round()}g',
                    const Color(0xFFC0392B)),
                if (food.isBeverage && preciseCache[index]!.sugar > 0)
                  _nutrientBox('糖分', '${preciseCache[index]!.sugar.round()}g',
                      const Color(0xFFE8A838)),
              ],
            ),
            if (!food.isBeverage) ...[
              const SizedBox(height: 6),
              Text('烹饪方式: ${preciseCache[index]!.methodLabel}',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF4A7C59))),
            ],
          ],

          const SizedBox(height: 6),

          // 精确计算按钮行
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: (isDetailLoading && detailLoadingIndex == index)
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome, size: 14),
                  label: Text(
                    preciseCache.containsKey(index) ? '重新精确计算' : '需要精确计算？',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: (isDetailLoading && detailLoadingIndex >= 0)
                      ? null
                      : () async {
                          setDetailLoading((true, index));
                          final result =
                              await VisionService.recognizeFoodDetailed(
                                  imagePath, food.name);
                          if (context.mounted) {
                            switch (result) {
                              case VisionSuccess(data: final detailed):
                                setModalState(() {
                                  preciseCache[index] = _PreciseData(
                                    protein: detailed.proteinGrams,
                                    fat: detailed.fatGrams,
                                    carbs: detailed.carbGrams,
                                    sugar: detailed.sugarGrams ?? 0,
                                    method: detailed.cookingMethod,
                                    methodLabel: CookingMethod.fromId(
                                            detailed.cookingMethod)
                                        .label,
                                    multiplier: CookingMethod.fromId(
                                            detailed.cookingMethod)
                                        .calorieMultiplier,
                                  );
                                  calNotifier.value = food.estimatedCalories *
                                      preciseCache[index]!.multiplier;
                                });
                              case VisionError(message: final msg):
                                _showError(msg);
                              case VisionNoFood():
                                break;
                            }
                          }
                          setDetailLoading((false, -1));
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: preciseCache.containsKey(index)
                        ? const Color(0xFFE8A838)
                        : const Color(0xFF4A7C59),
                    side: BorderSide(
                        color: preciseCache.containsKey(index)
                            ? const Color(0xFFE8A838)
                            : const Color(0xFF4A7C59)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nutrientBox(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: color)),
        const SizedBox(height: 1),
        Text(label,
            style: const TextStyle(fontSize: 10, color: Color(0xFF6B6B6B))),
      ],
    );
  }

  /// 精确计算缓存数据

  void _showAddMealDialog() async {
    final nameCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var mealType = 'breakfast';
    var calories = 0.0;
    var grams = 100.0;
    var searchResults = <FoodItem>[];
    FoodItem? selectedFood;
    var wholeMeal = false;

    // 预加载常用食物
    final frequentFoods = await _learner.topFoods(limit: 6);

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('记录饮食',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),

                  // 常用食物
                  if (frequentFoods.isNotEmpty) ...[
                    const Text('常用食物',
                        style: TextStyle(fontSize: 13, color: Color(0xFF999999))),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: frequentFoods.map((f) {
                        return ActionChip(
                          label: Text(f.name, style: const TextStyle(fontSize: 13)),
                          onPressed: () {
                            setModalState(() {
                              nameCtrl.text = f.name;
                              searchResults = FoodDatabase.search(f.name);
                              selectedFood = searchResults.isNotEmpty ? searchResults.first : null;
                              if (selectedFood != null) {
                                calories = selectedFood!.caloriesPer100g * grams / 100;
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 食物搜索
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '搜索食物',
                      hintText: '输入食物名称',
                      prefixIcon: Icon(Icons.search, size: 20),
                    ),
                    autofocus: true,
                    onChanged: (q) {
                      _searchDebounce?.cancel();
                      _searchDebounce =
                          Timer(const Duration(milliseconds: 200), () {
                        setModalState(() {
                          searchResults = FoodDatabase.search(q);
                          selectedFood = null;
                        });
                      });
                    },
                  ),

                  // 搜索结果
                  if (searchResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        itemCount: searchResults.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final food = searchResults[i];
                          return ListTile(
                            dense: true,
                            leading: _mealTypeIcon(mealType),
                            title: Text(food.name,
                                style: const TextStyle(fontSize: 14)),
                            subtitle: Text(
                              '${food.caloriesPer100g} kcal/100g · '
                              '蛋白${food.proteinPer100g}g · '
                              '脂肪${food.fatPer100g}g · '
                              '碳水${food.carbPer100g}g',
                              style: const TextStyle(fontSize: 11),
                            ),
                            selected: selectedFood == food,
                            onTap: () {
                              setModalState(() {
                                selectedFood = food;
                                nameCtrl.text = food.name;
                                calories = food.caloriesPer100g;
                                searchResults = [];
                              });
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  // 手动输入模式
                  if (selectedFood == null && searchResults.isEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text('或手动输入',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFF6B6B6B))),
                        const Spacer(),
                        GestureDetector(
                          onTap: () =>
                              setModalState(() => wholeMeal = !wholeMeal),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4A7C59)
                                  .withValues(alpha: wholeMeal ? 0.15 : 0.05),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFF4A7C59)
                                      .withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.restaurant,
                                    size: 12, color: Color(0xFF4A7C59)),
                                const SizedBox(width: 4),
                                Text(wholeMeal ? '整份' : '每100g',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF4A7C59))),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                                labelText:
                                    wholeMeal ? '总热量 (kcal)' : '热量 (kcal)'),
                            keyboardType: TextInputType.number,
                            onChanged: (v) =>
                                calories = double.tryParse(v) ?? 0,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            decoration: InputDecoration(
                                labelText: wholeMeal ? '菜品名称' : '份量 (g)'),
                            keyboardType: wholeMeal
                                ? TextInputType.text
                                : TextInputType.number,
                            onChanged: (v) {
                              if (!wholeMeal) grams = double.tryParse(v) ?? 100;
                            },
                          ),
                        ),
                      ],
                    ),
                    if (wholeMeal)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('整份模式：直接输入一道菜的总热量和菜名',
                            style: TextStyle(
                                fontSize: 11, color: const Color(0xFFB0B0B0))),
                      ),
                  ],

                  if (selectedFood != null) ...[
                    const SizedBox(height: 12),
                    TextField(
                      decoration: const InputDecoration(labelText: '份量 (g)'),
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        final g = double.tryParse(v) ?? 100;
                        setModalState(() {
                          grams = g;
                          calories = selectedFood!.caloriesPer100g * g / 100;
                        });
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '预估热量: ${calories.round()} kcal',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4A7C59)),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // 餐食类型
                  const Text('餐食类型',
                      style: TextStyle(fontSize: 13, color: Color(0xFF6B6B6B))),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ('breakfast', '早餐'),
                      ('lunch', '午餐'),
                      ('dinner', '晚餐'),
                      ('snack', '加餐'),
                    ].map((t) {
                      final selected = mealType == t.$1;
                      return ChoiceChip(
                        label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setModalState(() => mealType = t.$1),
                        selectedColor: const Color(0xFF4A7C59),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // 备注
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: '备注（可选）'),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (nameCtrl.text.isEmpty && selectedFood == null) {
                          return;
                        }
                        final meal = MealRecord(
                          id: const Uuid().v4(),
                          name: selectedFood?.name ?? nameCtrl.text,
                          time: DateTime.now(),
                          mealType: mealType,
                          calories: calories,
                          proteinGrams: selectedFood != null
                              ? selectedFood!.proteinPer100g * grams / 100
                              : 0,
                          fatGrams: selectedFood != null
                              ? selectedFood!.fatPer100g * grams / 100
                              : 0,
                          carbGrams: selectedFood != null
                              ? selectedFood!.carbPer100g * grams / 100
                              : 0,
                          notes: notesCtrl.text.isEmpty ? null : notesCtrl.text,
                        );
                        try {
                          await DatabaseService.saveMeal(meal);
                          _learner.recordFood(meal.name);
                          _loadData();
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          _showError('保存失败，请重试');
                        }
                      },
                      child: const Text('保存'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _mealTypeIcon(String type) {
    return Icon(
      switch (type) {
        'breakfast' => Icons.wb_sunny,
        'lunch' => Icons.wb_cloudy,
        'dinner' => Icons.nights_stay,
        _ => Icons.cookie,
      },
      size: 18,
      color: switch (type) {
        'breakfast' => const Color(0xFFE8A838),
        'lunch' => const Color(0xFF4A7C59),
        'dinner' => const Color(0xFF6B6B6B),
        _ => const Color(0xFFC0392B),
      },
    );
  }
}

/// 热量概览卡片
class _CalorieOverview extends StatelessWidget {
  final double consumed;
  final double target;
  final double protein;
  final double fat;
  final double carbs;
  final double proteinTarget;
  final double fatTarget;
  final double carbTarget;

  const _CalorieOverview({
    required this.consumed,
    required this.target,
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.proteinTarget,
    required this.fatTarget,
    required this.carbTarget,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = target - consumed;
    final ratio = target > 0 ? (consumed / target).clamp(0.0, 1.5) : 0.0;
    final barColor = ratio > 1.0
        ? const Color(0xFFC0392B)
        : ratio > 0.8
            ? const Color(0xFFE8A838)
            : const Color(0xFF4A7C59);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // 大圆环进度
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: CircularProgressIndicator(
                      value: ratio > 1.0 ? 1.0 : ratio,
                      strokeWidth: 8,
                      backgroundColor: const Color(0xFFF0EDE8),
                      color: barColor,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        consumed.round().toString(),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      const Text(
                        'kcal',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '目标 $target kcal · '
              '${remaining > 0 ? "还可摄入 ${remaining.round()}" : "已超出 ${(-remaining).round()}"} kcal',
              style: TextStyle(
                fontSize: 13,
                color: remaining > 0
                    ? const Color(0xFF4A7C59)
                    : const Color(0xFFC0392B),
              ),
            ),
            const SizedBox(height: 16),

            // 宏量营养素
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _macroBar('蛋白质', protein, proteinTarget, 'g',
                    const Color(0xFF4A7C59)),
                _macroBar('脂肪', fat, fatTarget, 'g', const Color(0xFFE8A838)),
                _macroBar(
                    '碳水', carbs, carbTarget, 'g', const Color(0xFFC0392B)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroBar(
      String label, double value, double target, String unit, Color color) {
    final pct = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      children: [
        Text(
          '${value.round()}/$target$unit',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: 60,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: const Color(0xFFF0EDE8),
              color: color,
              minHeight: 3,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF6B6B6B)),
        ),
      ],
    );
  }
}

/// 餐食建议卡片
class _MealSuggestionCard extends StatelessWidget {
  final MealSuggestion suggestion;
  const _MealSuggestionCard({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(suggestion.suggestedTime);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _mealTypeIcon(suggestion.mealType),
                const SizedBox(width: 8),
                Text(
                  '${_mealLabel(suggestion.mealType)} · $time',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const Spacer(),
                Text(
                  '${suggestion.targetCalories.round()} kcal',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4A7C59),
                  ),
                ),
              ],
            ),
            if (suggestion.foodIdeas.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...suggestion.foodIdeas.map((idea) => Padding(
                    padding: const EdgeInsets.only(left: 26, bottom: 2),
                    child: Text(
                      '· $idea',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF6B6B6B)),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  Icon _mealTypeIcon(String type) {
    return Icon(
      switch (type) {
        'breakfast' || 'brunch' => Icons.wb_sunny,
        'lunch' => Icons.wb_cloudy,
        'dinner' => Icons.nights_stay,
        _ => Icons.cookie,
      },
      size: 18,
      color: switch (type) {
        'breakfast' || 'brunch' => const Color(0xFFE8A838),
        'lunch' => const Color(0xFF4A7C59),
        'dinner' => const Color(0xFF6B6B6B),
        _ => const Color(0xFFC0392B),
      },
    );
  }

  String _mealLabel(String type) {
    return switch (type) {
      'breakfast' => '早餐',
      'brunch' => '早午餐',
      'lunch' => '午餐',
      'dinner' => '晚餐',
      _ => '加餐',
    };
  }
}

/// 饮食记录项
class _MealTile extends StatelessWidget {
  final MealRecord meal;
  final VoidCallback onDelete;

  const _MealTile({required this.meal, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(meal.time);
    final typeLabel = {
      'breakfast': '早餐',
      'lunch': '午餐',
      'dinner': '晚餐',
      'snack': '加餐',
    }[meal.mealType];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF4A7C59).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child:
              const Icon(Icons.restaurant, color: Color(0xFF4A7C59), size: 20),
        ),
        title: Text(
          meal.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '$time · $typeLabel · P${meal.proteinGrams.round()}g F${meal.fatGrams.round()}g C${meal.carbGrams.round()}g',
          style: const TextStyle(fontSize: 11, color: Color(0xFFB0B0B0)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${meal.calories.round()}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(width: 4),
            const Text('kcal',
                style: TextStyle(fontSize: 10, color: Color(0xFFB0B0B0))),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onDelete,
              child:
                  const Icon(Icons.close, size: 16, color: Color(0xFFB0B0B0)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 饮水量追踪组件
class _WaterTracker extends StatelessWidget {
  final int totalMl;
  final ValueChanged<int> onAdd;
  final ValueChanged<String> onDelete;
  final List<WaterRecord> records;

  const _WaterTracker({
    required this.totalMl,
    required this.onAdd,
    required this.onDelete,
    required this.records,
  });

  static const int _dailyTarget = 2000; // 每日目标 2000ml

  @override
  Widget build(BuildContext context) {
    final progress = (totalMl / _dailyTarget).clamp(0.0, 1.0);
    final barColor = totalMl >= _dailyTarget
        ? const Color(0xFF4A7C59)
        : const Color(0xFF4A7C59).withValues(alpha: 0.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.water_drop, color: Color(0xFF4A7C59), size: 18),
                SizedBox(width: 6),
                Text(
                  '饮水量',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Text(
                  '$totalMl / $_dailyTarget ml',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: totalMl >= _dailyTarget
                        ? const Color(0xFF4A7C59)
                        : const Color(0xFF6B6B6B),
                  ),
                ),
                const SizedBox(width: 8),
                _waterButton(100, '小杯'),
                _waterButton(250, '中杯'),
                _waterButton(350, '大杯'),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: const Color(0xFFF0EDE8),
            color: barColor,
            minHeight: 8,
          ),
        ),
        if (records.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 24,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: records.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final r = records[i];
                final time = DateFormat('HH:mm').format(r.time);
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A7C59).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$time ${r.ml}ml',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF4A7C59),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => onDelete(r.id),
                        child: const Icon(Icons.close,
                            size: 12, color: Color(0xFFB0B0B0)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _waterButton(int ml, String label) {
    return GestureDetector(
      onTap: () => onAdd(ml),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        margin: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF4A7C59).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF4A7C59).withValues(alpha: 0.2),
          ),
        ),
        child: Text(
          '$label +',
          style: const TextStyle(fontSize: 11, color: Color(0xFF4A7C59)),
        ),
      ),
    );
  }
}

class _PreciseData {
  final double protein, fat, carbs, sugar;
  final String method, methodLabel;
  final double multiplier;
  _PreciseData({
    required this.protein,
    required this.fat,
    required this.carbs,
    required this.sugar,
    required this.method,
    required this.methodLabel,
    required this.multiplier,
  });
}
