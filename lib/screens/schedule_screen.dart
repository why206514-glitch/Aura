import 'dart:io';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../services/volcengine_asr_service.dart';
import '../models/schedule.dart';
import '../services/database_service.dart';
import '../services/schedule_engine.dart';
import '../services/voice_schedule_service.dart';

class ScheduleScreen extends StatefulWidget {
  final VoidCallback onChanged;
  const ScheduleScreen({super.key, required this.onChanged});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  List<ScheduleItem> _items = [];
  DateTime _selectedDate = DateTime.now();
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String _partialText = '';
  String? _currentRecordingPath;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    final items = await DatabaseService.getScheduleForDate(_selectedDate);
    if (!mounted) return;

    // 如果是今天，检测是否需要自动重排
    if (_isToday(_selectedDate)) {
      final result = ScheduleEngine.autoFixOverdue(
        now: DateTime.now(),
        items: items,
      );
      if (result != null) {
        // 保存调整后的结果
        for (final item in result.items) {
          await DatabaseService.saveSchedule(item);
        }
        setState(() => _items = result.items);
        widget.onChanged();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.message),
              backgroundColor: const Color(0xFF4A7C59),
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return;
      }
    }

    setState(() => _items = items);
    widget.onChanged();
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  void _changeDate(int offset) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: offset));
    });
    _loadItems();
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('M月d日 EEEE', 'zh_CN').format(_selectedDate);
    final isToday = _isSameDay(_selectedDate, DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('行程'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, size: 24),
            onPressed: () => _showAddDialog(),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // 日期选择器
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFFFAF8F5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => _changeDate(-1),
                    ),
                    Column(
                      children: [
                        Text(
                          dateStr,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A1A1A),
                          ),
                        ),
                        if (!isToday)
                          TextButton(
                            onPressed: () {
                              setState(() => _selectedDate = DateTime.now());
                              _loadItems();
                            },
                            child: const Text('回到今天',
                                style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () => _changeDate(1),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE8E4DE)),

              // 行程列表
              Expanded(
                child: _items.isEmpty
                    ? const Center(
                        child: Text(
                          '今天还没有行程\n点击右上角 + 添加',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: Color(0xFFB0B0B0), fontSize: 14),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(
                            left: 16, right: 16, top: 16, bottom: 80),
                        itemCount: _items.length,
                        itemBuilder: (_, i) => _ScheduleTile(
                          item: _items[i],
                          onToggle: (completed) async {
                            await DatabaseService.toggleScheduleComplete(
                                _items[i].id, completed);
                            _loadItems();
                          },
                          onDelete: () async {
                            await DatabaseService.deleteSchedule(_items[i].id);
                            _loadItems();
                          },
                        ),
                      ),
              ),
            ],
          ),

          // 麦克风按钮
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: Center(
              child: _isRecording
                  ? const SizedBox.shrink()
                  : FloatingActionButton(
                      mini: true,
                      backgroundColor: const Color(0xFF4A7C59),
                      onPressed: _startVoiceInput,
                      child: const Icon(Icons.mic, color: Colors.white),
                    ),
            ),
          ),

          // 全屏录音覆盖层
          if (_isRecording)
            Positioned.fill(
              child: _VoiceRecordingOverlay(
                partialText: _partialText,
                onStop: _stopVoiceInput,
                onCancel: _cancelVoiceInput,
              ),
            ),
        ],
      ),
    );
  }

  void _startVoiceInput() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      _showError(
          '\u9700\u8981\u9ea6\u514b\u98ce\u6743\u9650\uff0c\u8bf7\u5728\u7cfb\u7edf\u8bbe\u7f6e\u4e2d\u5f00\u542f');
      return;
    }
    setState(() {
      _isRecording = true;
      _partialText = '\u6b63\u5728\u804a\u542c...';
    });
    try {
      final tempDir = await getTemporaryDirectory();
      final fp =
          '${tempDir.path}/aura_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _recorder.start(
          const RecordConfig(
              encoder: AudioEncoder.wav,
              sampleRate: 16000,
              numChannels: 1,
              bitRate: 256000),
          path: fp);
      _currentRecordingPath = fp;
    } catch (e) {
      if (mounted) {
        setState(() => _isRecording = false);
        _showError(
            '\u5f55\u97f3\u542f\u52a8\u5931\u8d25\uff0c\u8bf7\u91cd\u8bd5');
      }
    }
  }

  Future<void> _stopVoiceInput() async {
    if (!_isRecording) return;
    final path = _currentRecordingPath;
    _currentRecordingPath = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isRecording = false);
    if (path != null) {
      final file = File(path);
      if (file.existsSync() && file.lengthSync() > 0) {
        setState(() => _partialText = '\u6b63\u5728\u8bc6\u522b...');
        final result = await VolcengineAsrService.recognize(path);
        try {
          file.deleteSync();
        } catch (_) {}
        if (!mounted) return;
        if (result != null && result.isSuccess) {
          setState(() => _partialText = result.text);
          _parseVoiceSchedule(result.text);
        } else {
          final reason = result?.error ?? '\u672a\u77e5\u9519\u8bef';
          print('[\u8bed\u97f3] \u8bc6\u522b\u5931\u8d25: $reason');
          setState(() => _partialText = '');
          _showError('\u8bc6\u522b\u5931\u8d25: $reason');
        }
      } else {
        setState(() => _partialText = '');
        _showError(
            '\u5f55\u97f3\u6587\u4ef6\u4e3a\u7a7a\uff0c\u8bf7\u91cd\u8bd5');
      }
    }
  }

  void _cancelVoiceInput() {
    if (!_isRecording) return;
    _recorder.stop();
    _currentRecordingPath = null;
    if (mounted) setState(() => _isRecording = false);
  }

  Future<void> _parseVoiceSchedule(String text) async {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('正在解析日程...', style: TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ),
      ),
    );

    final parsed = await VoiceScheduleParser.parse(text);

    if (!mounted) return;
    Navigator.pop(context); // 关闭加载

    if (parsed == null) {
      _showError('解析失败，请重试或手动添加');
      return;
    }

    // 显示解析结果，让用户确认
    _showVoiceResult(text, parsed);
  }

  void _showVoiceResult(String originalText, VoiceParsedSchedule parsed) {
    final dateStr = DateFormat('M月d日', 'zh_CN').format(parsed.targetDate);
    final startStr =
        '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
    final categoryLabels = {
      'work': '工作',
      'exercise': '运动',
      'meal': '用餐',
      'personal': '个人',
      'other': '其他',
    };

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        var title = parsed.title;
        var category = parsed.category;
        var hour = parsed.hour;
        var minute = parsed.minute;
        var duration = parsed.durationMinutes;
        var desc = parsed.description;
        final titleCtrl = TextEditingController(text: title);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.mic,
                                color: Color(0xFF4A7C59), size: 20),
                            const SizedBox(width: 8),
                            const Text('语音识别结果',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F3EF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '你说: $originalText',
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF6B6B6B)),
                          ),
                        ),
                        const SizedBox(height: 16),

                        TextField(
                          decoration: const InputDecoration(
                              labelText: '标题', hintText: '日程标题'),
                          controller: titleCtrl,
                          onChanged: (v) => title = v,
                        ),
                        const SizedBox(height: 12),

                        // 日期与时间
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F3EF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today,
                                  size: 16, color: Color(0xFF4A7C59)),
                              const SizedBox(width: 8),
                              Text(
                                '$dateStr $startStr · $duration分钟 · ${categoryLabels[category] ?? '其他'}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 可调整的字段
                        Row(
                          children: [
                            const Text('时间 ', style: TextStyle(fontSize: 13)),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: hour,
                              items: List.generate(
                                  24,
                                  (h) => DropdownMenuItem(
                                      value: h,
                                      child: Text(
                                          '${h.toString().padLeft(2, '0')}:00'))),
                              onChanged: (v) => setModalState(() => hour = v!),
                            ),
                            const Text(' : '),
                            DropdownButton<int>(
                              value: minute ~/ 15 * 15,
                              items: [0, 15, 30, 45]
                                  .map((m) => DropdownMenuItem(
                                      value: m,
                                      child:
                                          Text(m.toString().padLeft(2, '0'))))
                                  .toList(),
                              onChanged: (v) =>
                                  setModalState(() => minute = v!),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text('时长 ', style: TextStyle(fontSize: 13)),
                            const SizedBox(width: 8),
                            DropdownButton<int>(
                              value: duration,
                              items: [15, 30, 45, 60, 90, 120, 180]
                                  .map((m) => DropdownMenuItem(
                                      value: m, child: Text('$m 分钟')))
                                  .toList(),
                              onChanged: (v) =>
                                  setModalState(() => duration = v!),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 分类
                        Wrap(
                          spacing: 8,
                          children: [
                            ('work', '工作'),
                            ('exercise', '运动'),
                            ('meal', '用餐'),
                            ('personal', '个人'),
                            ('other', '其他'),
                          ].map((cat) {
                            final selected = category == cat.$1;
                            return ChoiceChip(
                              label: Text(cat.$2,
                                  style: const TextStyle(fontSize: 12)),
                              selected: selected,
                              onSelected: (_) =>
                                  setModalState(() => category = cat.$1),
                              selectedColor: const Color(0xFF4A7C59),
                              labelStyle: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF1A1A1A)),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              final startTime = DateTime(
                                parsed.targetDate.year,
                                parsed.targetDate.month,
                                parsed.targetDate.day,
                                hour,
                                minute,
                              );
                              final endTime =
                                  startTime.add(Duration(minutes: duration));

                              final item = ScheduleItem(
                                id: const Uuid().v4(),
                                title: title,
                                startTime: startTime,
                                endTime: endTime,
                                category: category,
                                description: desc,
                              );
                              DatabaseService.saveSchedule(item).then((_) {
                                _loadItems();
                                if (!mounted) return;
                                if (ctx.mounted) Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('已添加行程')),
                                );
                              });
                            },
                            child: const Text('确认添加'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.of(ctx).viewInsets.bottom),
              ],
            );
          },
        );
      },
    );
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

  void _showAddDialog({ScheduleItem? existing}) {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final durationCtrl =
        TextEditingController(text: '${existing?.duration.inMinutes ?? 60}');
    var category = existing?.category ?? 'other';
    var startHour = existing?.startTime.hour ?? DateTime.now().hour;
    var startMin = existing?.startTime.minute ?? 0;
    var startTime = TimeOfDay(hour: startHour, minute: startMin);
    var durationMin = existing?.duration.inMinutes ?? 60;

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
                  const Text('添加行程',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),

                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: '标题',
                      hintText: '例如：项目会议',
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: '备注（可选）'),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),

                  // 开始时间
                  Row(
                    children: [
                      const Text('开始时间 ', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: startTime,
                            builder: (context, child) {
                              return MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                    alwaysUse24HourFormat: true),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setModalState(() {
                              startTime = picked;
                              startHour = picked.hour;
                              startMin = picked.minute;
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            border:
                                Border.all(color: const Color(0xFFB0B0B0)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(startTime.format(context),
                                  style: const TextStyle(fontSize: 14)),
                              const SizedBox(width: 4),
                              const Icon(Icons.access_time,
                                  size: 16, color: Color(0xFF6B6B6B)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 时长
                  Row(
                    children: [
                      const Text('持续时长 ', style: TextStyle(fontSize: 13)),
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
                              setModalState(() => durationMin = m);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 分类
                  InputDecorator(
                    decoration: const InputDecoration(labelText: '分类'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: category,
                        isDense: true,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(value: 'work', child: Text('工作')),
                          DropdownMenuItem(
                              value: 'exercise', child: Text('运动')),
                          DropdownMenuItem(value: 'meal', child: Text('用餐')),
                          DropdownMenuItem(
                              value: 'personal', child: Text('个人')),
                          DropdownMenuItem(value: 'other', child: Text('其他')),
                        ],
                        onChanged: (v) => setModalState(() => category = v!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (titleCtrl.text.isEmpty) return;
                        final startTime = DateTime(
                          _selectedDate.year,
                          _selectedDate.month,
                          _selectedDate.day,
                          startHour,
                          startMin,
                        );
                        final endTime =
                            startTime.add(Duration(minutes: durationMin));
                        final item = ScheduleItem(
                          id: existing?.id ?? const Uuid().v4(),
                          title: titleCtrl.text,
                          description:
                              descCtrl.text.isEmpty ? null : descCtrl.text,
                          startTime: startTime,
                          endTime: endTime,
                          category: category,
                        );
                        DatabaseService.saveSchedule(item).then((_) {
                          _loadItems();
                          if (ctx.mounted) Navigator.pop(ctx);
                        });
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

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

/// 行程列表项
class _ScheduleTile extends StatelessWidget {
  final ScheduleItem item;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const _ScheduleTile({
    required this.item,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${item.startTime.hour.toString().padLeft(2, '0')}:${item.startTime.minute.toString().padLeft(2, '0')}'
        ' - '
        '${item.endTime.hour.toString().padLeft(2, '0')}:${item.endTime.minute.toString().padLeft(2, '0')}';

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFC0392B),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => onToggle(!item.completed),
                child: Icon(
                  item.completed
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: item.completed
                      ? const Color(0xFF4A7C59)
                      : const Color(0xFFB0B0B0),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        decoration:
                            item.completed ? TextDecoration.lineThrough : null,
                        color: item.completed
                            ? const Color(0xFFB0B0B0)
                            : const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          timeStr,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFFB0B0B0)),
                        ),
                        const SizedBox(width: 8),
                        _categoryBadge(item.category),
                      ],
                    ),
                    if (item.description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.description!,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFB0B0B0)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryBadge(String category) {
    final (label, color) = switch (category) {
      'work' => ('工作', const Color(0xFF4A7C59)),
      'exercise' => ('运动', const Color(0xFFE8A838)),
      'meal' => ('用餐', const Color(0xFFC0392B)),
      'personal' => ('个人', const Color(0xFF6B6B6B)),
      _ => ('其他', const Color(0xFFB0B0B0)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, color: color),
      ),
    );
  }
}

/// 全屏录音覆盖层（类似微信语音）
class _VoiceRecordingOverlay extends StatefulWidget {
  final String partialText;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  const _VoiceRecordingOverlay({
    required this.partialText,
    required this.onStop,
    required this.onCancel,
  });

  @override
  State<_VoiceRecordingOverlay> createState() => _VoiceRecordingOverlayState();
}

class _VoiceRecordingOverlayState extends State<_VoiceRecordingOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A1A1A).withValues(alpha: 0.92),
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),

            // 麦克风图标动画
            AnimatedBuilder(
              animation: _pulseController,
              builder: (_, child) {
                final scale = 0.9 + _pulseController.value * 0.2;
                final opacity = 0.6 + _pulseController.value * 0.4;
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A7C59).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mic,
                        size: 48,
                        color: Color(0xFF4A7C59),
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),
            const Text(
              '说出你的日程',
              style: TextStyle(
                fontSize: 18,
                color: Colors.white70,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 8),
            const Text(
              '说完了点「完成」',
              style: TextStyle(fontSize: 13, color: Colors.white38),
            ),

            // 识别到的文字
            if (widget.partialText.isNotEmpty) ...[
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 120),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      widget.partialText,
                      style: const TextStyle(
                        fontSize: 20,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      softWrap: true,
                    ),
                  ),
                ),
              ),
            ],

            const Spacer(),

            // 底部操作按钮
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 取消
                  GestureDetector(
                    onTap: widget.onCancel,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          color: Colors.white54, size: 24),
                    ),
                  ),
                  const SizedBox(width: 60),
                  // 完成（停止录音）
                  GestureDetector(
                    onTap: widget.onStop,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A7C59),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check,
                          color: Colors.white, size: 28),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
