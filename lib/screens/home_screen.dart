import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/schedule.dart';
import '../services/database_service.dart';

import '../models/user_profile.dart';
import '../utils/constants.dart';
import 'schedule_screen.dart';
import 'diet_screen.dart';
import 'exercise_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ScheduleItem> _upcomingSchedule = [];
  double _todayCalories = 0;
  int _todayExerciseMinutes = 0;
  int _currentTab = 0;

  // 对话模块

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final schedule = await DatabaseService.getUpcomingSchedule(limit: 3);
    final calories = await DatabaseService.getTodayCalories();
    final exercises = await DatabaseService.getExercisesForDate(DateTime.now());
    final minutes = exercises.fold(0, (sum, e) => sum + e.durationMinutes);

    if (mounted) {
      setState(() {
        _upcomingSchedule = schedule;
        _todayCalories = calories;
        _todayExerciseMinutes = minutes;
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tdee = state.tdee;
    final profile = state.profile;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: RepaintBoundary(
          key: ValueKey('tab_$_currentTab'),
          child: _currentTab == 0
              ? _buildDashboard(context, profile, tdee)
              : _currentTab == 1
                  ? ScheduleScreen(onChanged: _loadData)
                  : _currentTab == 2
                      ? DietScreen(onChanged: _loadData)
                      : ExerciseScreen(onChanged: _loadData),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFE8E4DE), width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentTab,
          onTap: (i) {
            setState(() => _currentTab = i);
            if (i == 0) _loadData();
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF4A7C59),
          unselectedItemColor: const Color(0xFFB0B0B0),
          selectedFontSize: 11,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_rounded, size: 22),
              label: '概览',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today_rounded, size: 22),
              label: '行程',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.restaurant_rounded, size: 22),
              label: '饮食',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.fitness_center_rounded, size: 22),
              label: '运动',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboard(
      BuildContext context, UserProfile? profile, TDEEResult? tdee) {
    final now = DateTime.now();
    final dateStr = DateFormat('M月d日 EEEE', 'zh_CN').format(now);

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 顶部问候
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${profile?.name ?? "你好"}，$dateStr',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    if (profile != null)
                      Text(
                        '${_goalLabel(profile.goal)} · ${tdee?.targetCalories.toInt() ?? 0} kcal/天',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF6B6B6B),
                        ),
                      ),
                  ],
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    ).then((_) => _loadData());
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4A7C59).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.person_outline,
                        color: Color(0xFF4A7C59), size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Aura 对话入口
            GestureDetector(
              onTap: null,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF4A7C59).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF4A7C59).withValues(alpha: 0.2),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.headphones_rounded,
                        color: Color(0xFF4A7C59), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '双击耳机开始对话',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF4A7C59),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right,
                        color: Color(0xFF4A7C59), size: 18),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 核心指标卡片
            if (tdee != null) ...[
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.local_fire_department_rounded,
                      iconColor: const Color(0xFFE8A838),
                      title: '今日摄入',
                      value: '${_todayCalories.toInt()}',
                      unit: 'kcal',
                      target: '${tdee.targetCalories.toInt()}',
                      progress: tdee.targetCalories > 0
                          ? (_todayCalories / tdee.targetCalories).clamp(0, 1)
                          : 0,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.fitness_center_rounded,
                      iconColor: const Color(0xFF4A7C59),
                      title: '今日运动',
                      value: '$_todayExerciseMinutes',
                      unit: '分钟',
                      target:
                          '目标 ${AppConstants.weeklyDayTargets[profile?.goal ?? 'maintain']} 天/周',
                      isExercise: true,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 24),

            // 即将到来的行程
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '即将到来',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _currentTab = 1),
                  child: const Text('查看全部'),
                ),
              ],
            ),
            if (_upcomingSchedule.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '暂无行程',
                    style: TextStyle(color: Color(0xFFB0B0B0)),
                  ),
                ),
              )
            else
              ..._upcomingSchedule.map((item) => _ScheduleCard(item: item)),

            const SizedBox(height: 24),

            // 快速操作
            const Text(
              '快速操作',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.add_circle_outline,
                    label: '添加行程',
                    onTap: () => setState(() => _currentTab = 1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.restaurant_menu,
                    label: '记录饮食',
                    onTap: () => setState(() => _currentTab = 2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.directions_run,
                    label: '记录运动',
                    onTap: () => setState(() => _currentTab = 3),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  String _goalLabel(String goal) {
    switch (goal) {
      case 'cut':
        return '减脂中';
      case 'bulk':
        return '增肌中';
      default:
        return '保持体形';
    }
  }
}

/// 核心指标卡片
class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String unit;
  final String target;
  final double? progress;
  final bool isExercise;

  const _MetricCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.unit,
    required this.target,
    this.progress,
    this.isExercise = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 18),
                const SizedBox(width: 6),
                Text(
                  title,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    unit,
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFF6B6B6B)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              target,
              style: const TextStyle(fontSize: 11, color: Color(0xFFB0B0B0)),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: const Color(0xFFF0EDE8),
                  color: progress! > 1.0
                      ? const Color(0xFFC0392B)
                      : const Color(0xFF4A7C59),
                  minHeight: 4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 行程卡片
class _ScheduleCard extends StatelessWidget {
  final ScheduleItem item;
  const _ScheduleCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${item.startTime.hour.toString().padLeft(2, '0')}:${item.startTime.minute.toString().padLeft(2, '0')}'
        ' - '
        '${item.endTime.hour.toString().padLeft(2, '0')}:${item.endTime.minute.toString().padLeft(2, '0')}';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 36,
              decoration: BoxDecoration(
                color: _categoryColor(item.category),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeStr,
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFFB0B0B0)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'work':
        return const Color(0xFF4A7C59);
      case 'exercise':
        return const Color(0xFFE8A838);
      case 'meal':
        return const Color(0xFFC0392B);
      default:
        return const Color(0xFF6B6B6B);
    }
  }
}

/// 快速操作按钮
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(icon, color: const Color(0xFF4A7C59), size: 24),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
