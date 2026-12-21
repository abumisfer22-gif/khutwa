import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:pedometer/pedometer.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'store.dart';

const _channelId = 'khutwa_main';
const _channelName = 'تنبيهات المشي';
const nDaily = 1, nInactive = 2, nGoal = 3, nTimer = 4, nBadge = 5;

class Notifier {
  static final plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {}
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_walk'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
    );
    _ready = true;
  }

  static NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(_channelId, _channelName,
            channelDescription: 'التذكير بالمشي، الهدف اليومي، المؤقت والشارات',
            importance: Importance.high,
            priority: Priority.high,
            color: Color(0xFFFF3B30)),
        iOS: DarwinNotificationDetails(),
      );

  static Future<void> requestPermission() async {
    await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
  }

  static Future<void> show(int id, String title, String body) async {
    await init();
    await plugin.show(id: id, title: title, body: body, notificationDetails: _details);
  }

  static Future<void> _schedule(int id, DateTime at, String title, String body, {DateTimeComponents? repeat, bool exact = false}) async {
    await init();
    final when = tz.TZDateTime.from(at, tz.local);
    Future<void> go(AndroidScheduleMode m) => plugin.zonedSchedule(
        id: id, scheduledDate: when, notificationDetails: _details, androidScheduleMode: m, title: title, body: body, matchDateTimeComponents: repeat);
    try {
      // المنبّه الدقيق: يرنّ في وقته حتى في وضع السكون
      await go(exact ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.inexactAllowWhileIdle);
    } catch (_) {
      try {
        await go(AndroidScheduleMode.exactAllowWhileIdle);
      } catch (_) {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
      }
    }
  }

  static Future<void> cancel(int id) async {
    await init();
    await plugin.cancel(id: id);
  }

  /// تذكير يومي بالمشي في الوقت الذي يحدده المستخدم.
  static Future<void> scheduleDaily(Settings s) async {
    await cancel(nDaily);
    if (!s.dailyReminder) return;
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, s.reminderHour, s.reminderMinute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _schedule(nDaily, at, 'وقت المشي', 'حان موعد مشيك اليومي. هدفك ${s.goal} خطوة، هيا نبدأ!', repeat: DateTimeComponents.time);
  }

  static Future<void> scheduleTimerEnd(DateTime at) =>
      _schedule(nTimer, at, 'انتهى الوقت المحدد', 'أحسنت! اكتملت مدة المشي، افتح التطبيق لترى نتيجتك.', exact: true);
}

/// قراءة واحدة لعدّاد الخطوات في الهاتف.
Future<int?> readCounterOnce({Duration timeout = const Duration(seconds: 8)}) async {
  try {
    final e = await Pedometer.stepCountStream.first.timeout(timeout);
    return e.steps;
  } catch (_) {
    return null;
  }
}

/// يعالج نتيجة المزامنة: تنبيه الهدف والشارات.
Future<void> announce(Store st, SyncResult r, {bool foreground = false}) async {
  if (r.goalReachedNow && st.s.goalNotify && !foreground) {
    await Notifier.show(nGoal, 'مبروك! حققت هدفك اليوم', 'وصلت إلى ${st.s.goal} خطوة. استمر!');
  }
  if (!foreground) {
    for (final b in r.newBadges) {
      await Notifier.show(nBadge + Random().nextInt(1000), 'شارة جديدة: ${b.title}', b.desc);
    }
  }
}

/// فحص الخمول: لا خطوات تقريباً خلال ساعة ضمن ساعات النشاط.
Future<void> checkInactivity(Store st) async {
  final s = st.s;
  if (!s.inactivity) return;
  final now = DateTime.now();
  if (now.hour < s.activeStart || now.hour >= s.activeEnd) return;
  if (st.active?.running == true) return;
  final last = st.lastInactivityNotify ?? 0;
  if (now.millisecondsSinceEpoch - last < 90 * 60000) return;
  if (st.stepsInLast(60) < 60) {
    st.lastInactivityNotify = now.millisecondsSinceEpoch;
    await Notifier.show(nInactive, 'تحرّك قليلاً', 'جلست ساعة تقريباً دون حركة. قم وامشِ بضع دقائق.');
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      final st = await Store.load();
      final c = await readCounterOnce();
      if (c != null) {
        final r = st.sync(c);
        await announce(st, r);
      }
      await checkInactivity(st);
      await st.save(notify: false);
    } catch (_) {}
    return true;
  });
}

class Background {
  static Future<void> init() async {
    try {
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask('khutwa-sync', 'sync',
          frequency: const Duration(minutes: 15), existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
    } catch (_) {}
  }
}
