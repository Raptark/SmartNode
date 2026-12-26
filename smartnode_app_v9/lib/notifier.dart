import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// إشعارات أندرويد للإنذارات (غاز، مياه، دخان، نار، كارت مرفوض)
class Notifier {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  int _id = 1;

  Future<void> init() async {
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission();
    return ok ?? true;
  }

  /// تذكير كل أسبوع إن التقرير جاهز
  Future<void> weekly(bool on) async {
    if (!_ready) return;
    await _plugin.cancel(9001);
    if (!on) return;
    await _plugin.periodicallyShow(
      9001,
      'تقرير بيتك الأسبوعي جاهز',
      'شوف صرفت كام، وإيه اللي زاد عن الأسبوع اللي فات.',
      RepeatInterval.weekly,
      const NotificationDetails(android: AndroidNotificationDetails('report', 'التقرير الأسبوعي', channelDescription: 'تذكير مرة في الأسبوع')),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> show(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(
      _id++,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'alarms',
          'الإنذارات',
          channelDescription: 'تنبيهات الغاز والمياه والدخان والدخول',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
    );
  }
}
