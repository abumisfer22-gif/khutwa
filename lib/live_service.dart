import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// خدمة أمامية أثناء جلسة المشي: تُبقي التطبيق يعمل والشاشة مقفلة،
/// وتعرض إشعاراً ثابتاً بالخطوات والمسافة والوقت يتحدّث مباشرة.
@pragma('vm:entry-point')
void liveServiceCallback() {
  FlutterForegroundTask.setTaskHandler(_LiveHandler());
}

class _LiveHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();
}

class LiveService {
  static const _serviceId = 701;
  static bool _inited = false;
  static bool running = false;
  static String _lastText = '';

  static bool get supported => Platform.isAndroid;

  static void _init() {
    if (_inited) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'khutwa_live',
        channelName: 'جلسة المشي الجارية',
        channelDescription: 'يعرض خطواتك ووقتك أثناء الجلسة والشاشة مقفلة',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowAutoRestart: false,
      ),
    );
    _inited = true;
  }

  /// يبدأ الخدمة (أو يحدّثها). يرجع false إذا رفض النظام تشغيلها.
  static Future<bool> start({required bool gps, required String text}) async {
    if (!supported) return false;
    try {
      _init();
      if (await FlutterForegroundTask.isRunningService) await FlutterForegroundTask.stopService();
      final r = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: [ForegroundServiceTypes.health, if (gps) ForegroundServiceTypes.location],
        notificationTitle: 'جلسة مشي جارية',
        notificationText: text,
        notificationIcon: const NotificationIcon(metaDataName: 'com.stepcounter.khutwa.service_icon'),
        callback: liveServiceCallback,
      );
      running = r is ServiceRequestSuccess;
      _lastText = text;
      return running;
    } catch (_) {
      running = false;
      return false;
    }
  }

  static Future<void> update(String text, {String? title}) async {
    if (!running || text == _lastText) return;
    _lastText = text;
    try {
      await FlutterForegroundTask.updateService(notificationTitle: title, notificationText: text);
    } catch (_) {}
  }

  static Future<void> stop() async {
    if (!supported) return;
    running = false;
    _lastText = '';
    try {
      if (await FlutterForegroundTask.isRunningService) await FlutterForegroundTask.stopService();
    } catch (_) {}
  }

  static Future<bool> get batteryExempt async {
    if (!supported) return true;
    try {
      return await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestBatteryExemption() async {
    if (!supported) return;
    try {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    } catch (_) {}
  }
}
