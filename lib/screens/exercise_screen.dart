import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/exercise.dart';
import '../services/database_service.dart';
import '../services/exercise_planner.dart';
import '../services/pattern_learner.dart';
import '../utils/constants.dart';

class ExerciseScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const ExerciseScreen({super.key, required this.onChanged});

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  final PatternLearner _learner = PatternLearner();
  List<ExerciseRecord> _todayExercises = [];
  WeeklyExerciseSummary? _weeklySummary;
  String _goal = 'maintain';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final state = context.read<AppState>();
    final now = DateTime.now();
    _goal = state.profile?.goal ?? 'maintain';

    final exercises = await DatabaseService.getExercisesForDate(now);

    // 计算本周起始（周一）
    final weekday = now.weekday;
    final weekStart = now.subtract(Duration(days: weekday - 1));
    final weekExercises = await DatabaseService.getExercisesForWeek(weekStart);

    final totalMinutes = weekExercises.fold(0, (s, e) => s + e.durationMinutes);
    final totalCalories =
        weekExercises.fold(0.0, (s, e) => s + e.caloriesBurned);
    final workoutDays = weekExercises
        .map((e) =>
            DateTime(e.startTime.year, e.startTime.month, e.startTime.day))
        .toSet()
        .length;

    _weeklySummary = WeeklyExerciseSummary(
      weekStart: weekStart,
      totalMinutes: totalMinutes,
      totalCaloriesBurned: totalCalories,
      workoutDays: workoutDays,
      targetMinutes: AppConstants.weeklyExerciseTargets[_goal] ?? 150,
      targetDays: AppConstants.weeklyDayTargets[_goal] ?? 3,
    );

    if (mounted) {
      setState(() => _todayExercises = exercises);
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final todayMinutes =
        _todayExercises.fold(0, (s, e) => s + e.durationMinutes);
    final todayCals = _todayExercises.fold(0.0, (s, e) => s + e.caloriesBurned);

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      appBar: AppBar(
        title: const Text('运动'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, size: 24),
            onPressed: () => _showAddExerciseDialog(),
          ),
        ],
      ),
      body: RepaintBoundary(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 本周进度
              if (_weeklySummary != null) ...[
                _WeeklyProgressCard(summary: _weeklySummary!),
                const SizedBox(height: 20),
              ],

              // 今日运动
              Row(
                children: [
                  const Text(
                    '今日运动',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$todayMinutes 分钟 · ${todayCals.round()} kcal',
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFFB0B0B0)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_todayExercises.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                      '今天还没有运动记录\n点击右上角 + 添加',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFB0B0B0), fontSize: 14),
                    ),
                  ),
                )
              else
                ..._todayExercises.map((e) => _ExerciseTile(
                      exercise: e,
                      onDelete: () async {
                        await DatabaseService.deleteExercise(e.id);
                        _loadData();
                      },
                    )),

              const SizedBox(height: 20),
              const Divider(color: Color(0xFFE8E4DE)),
              const SizedBox(height: 12),

              // 运动模板快速开始
              const Text(
                '快速开始',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 12),

              ...ExercisePlanner.templates
                  .take(4)
                  .map((t) => _QuickExerciseCard(
                        template: t,
                        onTap: () => _quickAddExercise(t),
                      )),

              const SizedBox(height: 20),

              // 本周计划
              const Text(
                '本周推荐',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '根据你的${_goal == 'cut' ? '减脂' : _goal == 'bulk' ? '增肌' : '保持'}目标推荐',
                style: const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
              ),
              const SizedBox(height: 12),

              ...ExercisePlanner.generateWeeklyPlan(goal: _goal)
                  .map((p) => _WeeklyPlanCard(
                        dayOffset: p.dayOffset,
                        template: p.template,
                      )),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddExerciseDialog() async {
    final nameCtrl = TextEditingController();
    final durationCtrl = TextEditingController(text: '30');
    var type = 'cardio';
    var durationMin = 30;
    var calories = 0.0;
    var searchResults = <ExerciseTemplate>[];

    final preferred = await _learner.topExercises(limit: 5);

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
                  const Text('记录运动',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),

                  // 常用运动
                  if (preferred.isNotEmpty) ...[
                    const Text('常用运动',
                        style: TextStyle(fontSize: 13, color: Color(0xFF999999))),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: preferred.map((e) {
                        // 在 ExercisePlanner 中查找匹配模板
                        final match = ExercisePlanner.search(e.name);
                        return ActionChip(
                          label: Text(e.name, style: const TextStyle(fontSize: 13)),
                          onPressed: () {
                            if (match.isNotEmpty) {
                              final t = match.first;
                              setModalState(() {
                                nameCtrl.text = t.name;
                                type = t.type;
                                calories = t.caloriesPerMinute * durationMin;
                                searchResults = [];
                              });
                            } else {
                              setModalState(() {
                                nameCtrl.text = e.name;
                                searchResults = ExercisePlanner.search(e.name);
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],

                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: '搜索运动',
                      hintText: '输入运动名称搜索（如：跑步、瑜伽）',
                      prefixIcon: Icon(Icons.search, size: 20),
                    ),
                    autofocus: true,
                    onChanged: (q) {
                      setModalState(() {
                        searchResults = ExercisePlanner.search(q);
                      });
                    },
                  ),

                  // 搜索结果
                  if (searchResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 160,
                      child: ListView.separated(
                        itemCount: searchResults.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final t = searchResults[i];
                          final cal = t.caloriesPerMinute * durationMin;
                          return ListTile(
                            dense: true,
                            title: Text(t.name,
                                style: const TextStyle(fontSize: 14)),
                            subtitle: Text(
                              '${cal.round()} kcal ($durationMin 分钟) · ${t.description}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: const Icon(Icons.add_circle_outline,
                                size: 18, color: Color(0xFF4A7C59)),
                            onTap: () {
                              setModalState(() {
                                nameCtrl.text = t.name;
                                type = t.type;
                                calories =
                                    t.caloriesPerMinute * durationMin;
                                searchResults = [];
                              });
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (searchResults.isEmpty) ...[

                  const SizedBox(height: 12),

                  // 运动类型
                  const Text('运动类型',
                      style: TextStyle(fontSize: 13, color: Color(0xFF6B6B6B))),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ('cardio', '有氧'),
                      ('strength', '力量'),
                      ('flexibility', '拉伸'),
                      ('other', '其他'),
                    ].map((t) {
                      final selected = type == t.$1;
                      return ChoiceChip(
                        label: Text(t.$2,
                            style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) {
                          setModalState(() {
                            type = t.$1;
                            calories = _estimateCalories(type, durationMin);
                          });
                        },
                        selectedColor: const Color(0xFF4A7C59),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // 时长
                  Row(
                    children: [
                      const Text('时长 ', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: durationCtrl,
                          decoration: const InputDecoration(
                            suffixText: '分钟',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                vertical: 8, horizontal: 12),
                          ),
                          keyboardType: TextInputType.number,
                          onChanged: (v) {
                            final m = int.tryParse(v);
                            if (m != null && m > 0) {
                              setModalState(() {
                                durationMin = m;
                                calories =
                                    _estimateCalories(type, durationMin);
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 预估消耗
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4A7C59).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_fire_department,
                            color: Color(0xFF4A7C59), size: 18),
                        const SizedBox(width: 8),
                        Text(
                          '预估消耗 ${calories.round()} kcal',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4A7C59)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: nameCtrl.text.isEmpty
                          ? null
                          : () {
                              final now = DateTime.now();
                              final exercise = ExerciseRecord(
                                id: const Uuid().v4(),
                                name: nameCtrl.text,
                                startTime: now,
                                endTime:
                                    now.add(Duration(minutes: durationMin)),
                                type: type,
                                caloriesBurned: calories,
                              );
                              DatabaseService.saveExercise(exercise).then((_) {
                                _learner.recordExercise(exercise.name);
                                _loadData();
                                if (ctx.mounted) Navigator.pop(ctx);
                              });
                            },
                      child: const Text('保存'),
                    ),
                  ),
                ],
              ],
              ),
            );
          },
        );
      },
    );
  }

  void _quickAddExercise(ExerciseTemplate template) {
    final exercise = ExerciseRecord(
      id: const Uuid().v4(),
      name: template.name,
      startTime: DateTime.now(),
      endTime: DateTime.now().add(Duration(minutes: template.defaultMinutes)),
      type: template.type,
      caloriesBurned: template.caloriesPerMinute * template.defaultMinutes,
    );
    DatabaseService.saveExercise(exercise).then((_) {
      _learner.recordExercise(exercise.name);
      _loadData();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已添加 ${template.name} · ${template.defaultMinutes}分钟'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  double _estimateCalories(String type, int minutes) {
    final profile = context.read<AppState>().profile;
    final weightKg = profile?.weightKg ?? 70;

    final met = switch (type) {
      'cardio' => 8.0,
      'strength' => 6.0,
      'flexibility' => 3.0,
      _ => 5.0,
    };

    return AppConstants.caloriesFromMET(met, weightKg, minutes);
  }
}

/// 本周进度卡片
class _WeeklyProgressCard extends StatelessWidget {
  final WeeklyExerciseSummary summary;
  const _WeeklyProgressCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '本周进度',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                Text(
                  '${summary.workoutDays}/${summary.targetDays} 天',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4A7C59),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 分钟进度条
            Row(
              children: [
                const Icon(Icons.timer_outlined,
                    size: 16, color: Color(0xFF6B6B6B)),
                const SizedBox(width: 6),
                Text(
                  '${summary.totalMinutes}/${summary.targetMinutes} 分钟',
                  style:
                      const TextStyle(fontSize: 13, color: Color(0xFF6B6B6B)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: summary.minutesProgress.clamp(0, 1),
                backgroundColor: const Color(0xFFF0EDE8),
                color: summary.minutesProgress >= 0.8
                    ? const Color(0xFF4A7C59)
                    : const Color(0xFFE8A838),
                minHeight: 8,
              ),
            ),

            const SizedBox(height: 16),

            // 统计
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statItem(
                    '${summary.totalMinutes}', '分钟', Icons.timer_outlined),
                _statItem('${summary.totalCaloriesBurned.round()}', '消耗 kcal',
                    Icons.local_fire_department),
                _statItem(
                    '${summary.workoutDays}', '运动天数', Icons.calendar_today),
              ],
            ),

            // 建议
            if (summary.isBehind)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8A838).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.trending_up,
                          color: Color(0xFFE8A838), size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '进度稍落后，建议本周增加运动量',
                          style:
                              TextStyle(fontSize: 12, color: Color(0xFFE8A838)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (summary.needsIncrease)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A7C59).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.celebration,
                          color: Color(0xFF4A7C59), size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '本周目标已达成，下周可以适当加量！',
                          style:
                              TextStyle(fontSize: 12, color: Color(0xFF4A7C59)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF6B6B6B)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A1A),
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFFB0B0B0)),
        ),
      ],
    );
  }
}

/// 快速运动卡片
class _QuickExerciseCard extends StatelessWidget {
  final ExerciseTemplate template;
  final VoidCallback onTap;

  const _QuickExerciseCard({
    required this.template,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          _typeIcon(template.type),
          color: const Color(0xFF4A7C59),
        ),
        title: Text(
          template.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '${template.defaultMinutes}分钟 · 约${(template.caloriesPerMinute * template.defaultMinutes).round()} kcal',
          style: const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
        ),
        trailing:
            const Icon(Icons.add_circle_outline, color: Color(0xFF4A7C59)),
      ),
    );
  }

  IconData _typeIcon(String type) {
    return switch (type) {
      'cardio' => Icons.directions_run,
      'strength' => Icons.fitness_center,
      'flexibility' => Icons.self_improvement,
      _ => Icons.sports,
    };
  }
}

/// 本周计划卡片
class _WeeklyPlanCard extends StatelessWidget {
  final int dayOffset;
  final ExerciseTemplate template;

  const _WeeklyPlanCard({
    required this.dayOffset,
    required this.template,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekday = now.weekday;
    final dayOfWeek = ((weekday - 1 + dayOffset) % 7) + 1;
    final dayLabel = ['一', '二', '三', '四', '五', '六', '日'][dayOfWeek - 1];
    final isToday = dayOffset == 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isToday ? const Color(0xFF4A7C59).withValues(alpha: 0.05) : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color:
                    isToday ? const Color(0xFF4A7C59) : const Color(0xFFF5F3EF),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                '周$dayLabel',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: isToday ? Colors.white : const Color(0xFF6B6B6B),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${template.defaultMinutes} 分钟 · ${template.description}',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
                  ),
                ],
              ),
            ),
            if (isToday)
              const Icon(Icons.today, color: Color(0xFF4A7C59), size: 20),
          ],
        ),
      ),
    );
  }
}

/// 运动记录项
class _ExerciseTile extends StatelessWidget {
  final ExerciseRecord exercise;
  final VoidCallback onDelete;

  const _ExerciseTile({required this.exercise, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(exercise.startTime);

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
          child: const Icon(Icons.fitness_center,
              color: Color(0xFF4A7C59), size: 20),
        ),
        title: Text(
          exercise.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '$time · ${exercise.durationMinutes}分钟 · ${exercise.type == 'cardio' ? '有氧' : exercise.type == 'strength' ? '力量' : exercise.type == 'flexibility' ? '拉伸' : '其他'}',
          style: const TextStyle(fontSize: 11, color: Color(0xFFB0B0B0)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${exercise.caloriesBurned.round()}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const Text('kcal',
                    style: TextStyle(fontSize: 10, color: Color(0xFFB0B0B0))),
              ],
            ),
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
