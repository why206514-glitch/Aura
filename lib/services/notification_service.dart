import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String channelMeal = 'meal_reminders';
  static const String channelWater = 'water_reminders';
  static const String channelExercise = 'exercise_reminders';
  static const String channelSchedule = 'schedule_reminders';

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // 初始化时区
    tz_data.initializeTimeZones();

    await _createChannels();

    _initialized = true;
  }

  Future<void> _createChannels() async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        channelMeal,
        '餐食提醒',
        description: '每日餐食记录提醒',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        channelWater,
        '饮水提醒',
        description: '定时喝水提醒',
        importance: Importance.defaultImportance,
        playSound: true,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        channelExercise,
        '运动提醒',
        description: '运动计划提醒',
        importance: Importance.defaultImportance,
        playSound: true,
      ),
    );
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        channelSchedule,
        '行程提醒',
        description: '日程事项提醒',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
  }

  void _onNotificationTap(NotificationResponse response) {
    // 点击通知时的处理（可选）
  }

  // ========= 餐食提醒 =========

  Future<void> scheduleMealReminders() async {
    await _scheduleDaily(0, 8, 0, '🥣 该吃早餐了', '别忘了记录早餐哦', channelMeal);
    await _scheduleDaily(1, 12, 0, '🥗 午餐时间', '记得记录午餐和热量', channelMeal);
    await _scheduleDaily(2, 18, 0, '🍽️ 晚餐时间', '均衡饮食，七分饱就好', channelMeal);
  }

  // ========= 饮水提醒 =========

  Future<void> scheduleWaterReminders() async {
    for (int i = 9; i <= 21; i += 2) {
      final notifId = 100 + (i ~/ 2);
      await _scheduleDaily(
          notifId, i, 0, '💧 该喝水了', '记得补充水分，保持身体状态', channelWater);
    }
  }

  // ========= 运动提醒 =========

  Future<void> scheduleExerciseReminders() async {
    // 每周一三五下午 5 点提醒（weekday: 1=mon, 3=wed, 5=fri）
    for (final day in [1, 3, 5]) {
      final notifId = 200 + (day ~/ 2); // 200, 201, 202
      await _scheduleWeekly(
          notifId, 17, 0, day, '🏃 运动时间到', '该活动活动了，坚持就是胜利', channelExercise);
    }
  }

  // ========= 行程提醒 =========

  Future<void> scheduleScheduleReminder(
      int id, String title, String description, DateTime time) async {
    final remindTime = time.subtract(const Duration(minutes: 10));
    final now = DateTime.now();
    if (remindTime.isBefore(now)) return;
    await _scheduleOnce(
        id + 300, remindTime, '📋 $title', description, channelSchedule);
  }

  // ========= 底层调度 =========

  Future<void> _scheduleDaily(int id, int hour, int minute, String title,
      String body, String channelId) async {
    final now = DateTime.now();
    var scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    await _scheduleOnce(id, scheduledDate, title, body, channelId);
  }

  /// [targetWeekday]: DateTime.weekday, 1=mon ~ 7=sun
  Future<void> _scheduleWeekly(int id, int hour, int minute, int targetWeekday,
      String title, String body, String channelId) async {
    final now = DateTime.now();
    var diff = targetWeekday - now.weekday;
    if (diff < 0 ||
        (diff == 0 && now.hour * 60 + now.minute >= hour * 60 + minute)) {
      diff += 7;
    }
    final scheduledDate =
        DateTime(now.year, now.month, now.day + diff, hour, minute);
    await _scheduleOnce(id, scheduledDate, title, body, channelId);
  }

  Future<void> _scheduleOnce(int id, DateTime dateTime, String title,
      String body, String channelId) async {
    final duration = dateTime.difference(DateTime.now());
    if (duration.isNegative) return;

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelId == channelMeal
          ? '餐食提醒'
          : channelId == channelWater
              ? '饮水提醒'
              : channelId == channelExercise
                  ? '运动提醒'
                  : '行程提醒',
      channelDescription: body,
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    final details =
        NotificationDetails(android: androidDetails, iOS: iosDetails);

    final location = tz.local;
    final tzDateTime = tz.TZDateTime.from(dateTime, location);
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzDateTime,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ========= 取消提醒 =========

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  Future<void> cancel(int id) async {
    await _plugin.cancel(id);
  }
}
