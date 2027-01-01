import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _ready;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'goals',
      'Goals and reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }();

  static Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// Notifies once a day when the step goal is reached.
  static Future<void> checkGoal(int steps, int goal) async {
    if (steps < goal) return;
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString('goal_notified') == today) return;
    await prefs.setString('goal_notified', today);

    await _init();
    await _plugin.show(
      id: 1,
      title: 'Aaj ka goal poora ho gaya 🎉',
      body: 'You reached $goal steps today.',
      notificationDetails: _details,
    );
  }

  static Future<void> scheduleReminder(int hour, int minute) async {
    await _init();
    final now = tz.TZDateTime.now(tz.local);
    var time = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!time.isAfter(now)) time = time.add(const Duration(days: 1));

    await _plugin.zonedSchedule(
      id: 2,
      title: 'Time for a walk 🚶',
      body: 'Work towards today\'s step goal.',
      scheduledDate: time,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // Repeats every day at the same time.
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelReminder() async {
    await _init();
    await _plugin.cancel(id: 2);
  }
}
