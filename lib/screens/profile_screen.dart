import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../main.dart';
import '../models/user_profile.dart';
import '../services/tdee_calculator.dart';

class ProfileScreen extends StatefulWidget {
  final bool isInitialSetup;
  const ProfileScreen({super.key, this.isInitialSetup = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  String _gender = 'male';
  String _goal = 'maintain';
  String _activityLevel = 'moderate';

  @override
  void initState() {
    super.initState();
    final profile = context.read<AppState>().profile;
    if (profile != null) {
      _nameController.text = profile.name;
      _ageController.text = profile.age.toString();
      _heightController.text = profile.heightCm.toString();
      _weightController.text = profile.weightKg.toString();
      _gender = profile.gender;
      _goal = profile.goal;
      _activityLevel = profile.activityLevel;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tdee = state.tdee;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      appBar: widget.isInitialSetup ? null : AppBar(title: const Text('个人资料')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.isInitialSetup) ...[
                  const SizedBox(height: 40),
                  const Text(
                    '欢迎使用 Aura',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '先告诉我一些基本信息，我来帮你制定计划',
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xFF6B6B6B),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],

                // 姓名
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: '你的称呼',
                    hintText: '怎么称呼你',
                  ),
                  validator: (v) => (v == null || v.isEmpty) ? '请输入称呼' : null,
                ),
                const SizedBox(height: 16),

                // 性别
                _buildSelector(
                  label: '性别',
                  value: _gender,
                  options: const [
                    ('male', '男性'),
                    ('female', '女性'),
                  ],
                  onChanged: (v) => setState(() => _gender = v),
                ),
                const SizedBox(height: 16),

                // 年龄
                TextFormField(
                  controller: _ageController,
                  decoration: const InputDecoration(labelText: '年龄'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return '请输入年龄';
                    final age = int.tryParse(v);
                    if (age == null || age < 14 || age > 100) {
                      return '请输入合理年龄(14-100)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 身高
                TextFormField(
                  controller: _heightController,
                  decoration: const InputDecoration(
                      labelText: '身高 (cm)', hintText: '例如 175'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return '请输入身高';
                    final h = double.tryParse(v);
                    if (h == null || h < 120 || h > 250) {
                      return '请输入合理身高(120-250)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 体重
                TextFormField(
                  controller: _weightController,
                  decoration: const InputDecoration(
                      labelText: '体重 (kg)', hintText: '例如 70'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.isEmpty) return '请输入体重';
                    final w = double.tryParse(v);
                    if (w == null || w < 30 || w > 200) {
                      return '请输入合理体重(30-200)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 目标
                _buildSelector(
                  label: '健身目标',
                  value: _goal,
                  options: const [
                    ('cut', '减脂'),
                    ('maintain', '保持体形'),
                    ('bulk', '增肌'),
                  ],
                  onChanged: (v) => setState(() => _goal = v),
                ),
                const SizedBox(height: 16),

                // 活动水平
                _buildSelector(
                  label: '日常活动量',
                  value: _activityLevel,
                  options: const [
                    ('sedentary', '久坐不动'),
                    ('light', '轻度活动'),
                    ('moderate', '中度活动'),
                    ('active', '高度活动'),
                    ('very_active', '高强度'),
                  ],
                  onChanged: (v) => setState(() => _activityLevel = v),
                ),

                // 实时预览 TDEE
                if (_hasValidInput()) ...[
                  const SizedBox(height: 24),
                  _TdeePreview(
                    gender: _gender,
                    age: int.parse(_ageController.text),
                    heightCm: double.parse(_heightController.text),
                    weightKg: double.parse(_weightController.text),
                    goal: _goal,
                    activityLevel: _activityLevel,
                  ),
                ],

                const SizedBox(height: 32),

                // 保存按钮
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _save,
                    child: Text(
                      widget.isInitialSetup ? '开始使用' : '保存',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),

                // 已有结果显示完整数据
                if (tdee != null && !widget.isInitialSetup) ...[
                  const SizedBox(height: 24),
                  _TdeeResultCard(tdee: tdee),
                ],

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _hasValidInput() {
    return _nameController.text.isNotEmpty &&
        int.tryParse(_ageController.text) != null &&
        double.tryParse(_heightController.text) != null &&
        double.tryParse(_weightController.text) != null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final profile = UserProfile(
      id: context.read<AppState>().profile?.id ?? const Uuid().v4(),
      name: _nameController.text.trim(),
      gender: _gender,
      age: int.parse(_ageController.text),
      heightCm: double.parse(_heightController.text),
      weightKg: double.parse(_weightController.text),
      goal: _goal,
      activityLevel: _activityLevel,
    );

    context.read<AppState>().saveProfile(profile);

    if (!widget.isInitialSetup) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('资料已更新')),
      );
      Navigator.pop(context);
    }
  }

  Widget _buildSelector({
    required String label,
    required String value,
    required List<(String, String)> options,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF6B6B6B),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final selected = value == opt.$1;
            return ChoiceChip(
              label: Text(opt.$2),
              selected: selected,
              onSelected: (_) => onChanged(opt.$1),
              selectedColor: const Color(0xFF4A7C59),
              labelStyle: TextStyle(
                color: selected ? Colors.white : const Color(0xFF1A1A1A),
                fontSize: 13,
              ),
              backgroundColor: const Color(0xFFF5F3EF),
              side: BorderSide(
                color: selected
                    ? const Color(0xFF4A7C59)
                    : const Color(0xFFE8E4DE),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// 实时 TDEE 预览
class _TdeePreview extends StatelessWidget {
  final String gender;
  final int age;
  final double heightCm;
  final double weightKg;
  final String goal;
  final String activityLevel;

  const _TdeePreview({
    required this.gender,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.activityLevel,
  });

  @override
  Widget build(BuildContext context) {
    final profile = UserProfile(
      id: 'preview',
      name: '预览',
      gender: gender,
      age: age,
      heightCm: heightCm,
      weightKg: weightKg,
      goal: goal,
      activityLevel: activityLevel,
    );
    final result = TDEECalculator.calculate(profile);

    return _TdeeResultCard(tdee: result);
  }
}

/// TDEE 结果卡片
class _TdeeResultCard extends StatelessWidget {
  final TDEEResult tdee;

  const _TdeeResultCard({required this.tdee});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '你的能量预算',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statItem('基础代谢', '${tdee.bmr.toInt()}', 'kcal'),
                Container(
                  width: 1,
                  height: 40,
                  color: const Color(0xFFE8E4DE),
                ),
                _statItem('每日消耗', '${tdee.tdee.toInt()}', 'kcal'),
                Container(
                  width: 1,
                  height: 40,
                  color: const Color(0xFFE8E4DE),
                ),
                _statItem('目标摄入', '${tdee.targetCalories.toInt()}', 'kcal'),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFE8E4DE)),
            const SizedBox(height: 8),
            const Text(
              '宏量营养素建议',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF6B6B6B),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _nutrientBar('蛋白质', tdee.proteinGrams.toInt(), 'g',
                    const Color(0xFF4A7C59)),
                _nutrientBar(
                    '脂肪', tdee.fatGrams.toInt(), 'g', const Color(0xFFE8A838)),
                _nutrientBar(
                    '碳水', tdee.carbGrams.toInt(), 'g', const Color(0xFFC0392B)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(String label, String value, String unit) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A1A),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          unit,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
        ),
      ],
    );
  }

  Widget _nutrientBar(String label, int grams, String unit, Color color) {
    return Column(
      children: [
        Text(
          '$grams$unit',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B6B6B)),
        ),
      ],
    );
  }
}
