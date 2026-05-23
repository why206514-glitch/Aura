/// 行程条目
class ScheduleItem {
  final String id;
  final String title;
  final String? description;
  final DateTime startTime;
  final DateTime endTime;
  final String category; // 'work' | 'personal' | 'exercise' | 'meal' | 'other'
  final bool isRecurring;
  final String? recurrenceRule; // 'daily' | 'weekly' | 'weekday' | null
  final bool completed;
  final DateTime createdAt;

  ScheduleItem({
    required this.id,
    required this.title,
    this.description,
    required this.startTime,
    required this.endTime,
    this.category = 'other',
    this.isRecurring = false,
    this.recurrenceRule,
    this.completed = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Duration get duration => endTime.difference(startTime);

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'category': category,
        'isRecurring': isRecurring ? 1 : 0,
        'recurrenceRule': recurrenceRule,
        'completed': completed ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ScheduleItem.fromMap(Map<String, dynamic> m) => ScheduleItem(
        id: m['id'],
        title: m['title'],
        description: m['description'],
        startTime: DateTime.parse(m['startTime']),
        endTime: DateTime.parse(m['endTime']),
        category: m['category'] ?? 'other',
        isRecurring: (m['isRecurring'] is int ? m['isRecurring'] : 0) == 1,
        recurrenceRule: m['recurrenceRule'],
        completed: (m['completed'] is int ? m['completed'] : 0) == 1,
        createdAt: DateTime.parse(m['createdAt']),
      );

  ScheduleItem copyWith({
    String? title,
    String? description,
    DateTime? startTime,
    DateTime? endTime,
    String? category,
    bool? completed,
  }) =>
      ScheduleItem(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        category: category ?? this.category,
        isRecurring: isRecurring,
        recurrenceRule: recurrenceRule,
        completed: completed ?? this.completed,
        createdAt: createdAt,
      );
}
