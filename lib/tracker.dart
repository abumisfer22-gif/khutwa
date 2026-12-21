import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vibration/vibration.dart';

import 'gauge.dart' show fmtNum, fmtDur;
import 'live_service.dart';
import 'services.dart';
import 'store.dart';

class Lap {
  final int steps, ms;
  final double km;
  Lap(this.steps, this.ms, this.km);
}

/// حدث يعرضه التطبيق للمستخدم (تهنئة، شارة، انتهاء المؤقت).
class AppEvent {
  final String kind, title, body;
  final Award? badge;
  AppEvent(this.kind, this.title, this.body, {this.badge});
}

class Tracker extends ChangeNotifier with WidgetsBindingObserver {
  final Store store;
  Tracker(this.store);

  StreamSubscription<StepCount>? _stepSub;
  StreamSubscription<PedestrianStatus>? _statusSub;
  StreamSubscription<Position>? _gpsSub;
  Timer? _tick, _saveDebounce;
  String sensorState = '';
  bool sensorOk = false, walking = false;
  final List<Lap> laps = [];
  final _events = StreamController<AppEvent>.broadcast();
  Stream<AppEvent> get events => _events.stream;

  final List<(int, int)> _window = []; // (ms, totalAll) لحساب السرعة
  double _gpsSpeed = -1;
  Position? _lastPos;
  bool _gpsActive = false;
  int _ticks = 0;

  ActiveSession? get active => store.active;
  bool get running => active?.running == true;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    await _ensureActivityPermission();
    _listenSteps();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    if (active?.running == true) {
      if (active!.gps) await _startGps();
      await _startLive();
    }
  }

  /// إشعار الجلسة الثابت: يُبقي التطبيق يعمل والشاشة مقفلة.
  Future<void> _startLive() async {
    final ok = await LiveService.start(gps: _gpsActive, text: _liveText());
    // إن رفض النظام الخدمة، نعتمد على خدمة GPS الخاصة بالموقع لإبقاء التتبع
    if (!ok && _gpsActive) await _startGps(withFgs: true);
  }

  String _liveText() {
    var t =
        '${fmtNum(sessionSteps)} خطوة · ${sessionKm.toStringAsFixed(2)} كم · ${fmtDur(sessionMs)}';
    if (timerOn) t += ' · متبقٍ ${fmtDur(timerLeftMs)}';
    return t;
  }

  /// اهتزاز حقيقي يعمل حتى والشاشة مقفلة.
  void _vibrate(List<int> pattern) {
    if (!store.s.haptics) return;
    Vibration.vibrate(pattern: pattern)
        .catchError((_) => HapticFeedback.vibrate());
  }

  Future<void> _ensureActivityPermission() async {
    if (Platform.isAndroid) {
      final st = await Permission.activityRecognition.request();
      if (!st.isGranted) {
        sensorState = 'يجب السماح بـ«النشاط البدني» لعدّ الخطوات';
      }
    } else if (Platform.isIOS) {
      await Permission.sensors.request();
    }
  }

  void _listenSteps() {
    _stepSub?.cancel();
    _stepSub = Pedometer.stepCountStream.listen(
      (e) {
        sensorOk = true;
        sensorState = '';
        final r = store.sync(e.steps);
        _window.add((DateTime.now().millisecondsSinceEpoch, store.totalAll));
        if (r.goalReachedNow && store.s.goalNotify) {
          _events.add(
            AppEvent(
              'goal',
              'مبروك! حققت هدفك',
              'وصلت اليوم إلى ${store.s.goal} خطوة',
            ),
          );
          _haptic(heavy: true);
        }
        for (final b in r.newBadges) {
          _events.add(AppEvent('badge', 'شارة جديدة', b.desc, badge: b));
        }
        _checkMilestone();
        _saveSoon();
        notifyListeners();
      },
      onError: (_) {
        sensorOk = false;
        sensorState =
            'هذا الهاتف لا يحتوي على حساس خطوات، أو لم يُسمح بالوصول إليه';
        notifyListeners();
      },
    );
    _statusSub?.cancel();
    _statusSub = Pedometer.pedestrianStatusStream.listen((s) {
      walking = s.status == 'walking';
      notifyListeners();
    }, onError: (_) {});
  }

  void _saveSoon() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(seconds: 2),
      () => store.save(notify: false),
    );
  }

  void _haptic({bool heavy = false}) {
    if (!store.s.haptics) return;
    heavy ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
  }

  void tap() => _haptic();

  // ---------- الجلسة ----------
  int get sessionSteps => active?.steps(store.totalAll) ?? 0;
  int get sessionMs => active?.ms(DateTime.now()) ?? 0;
  double get sessionKm {
    final a = active;
    if (a == null) return 0;
    if (a.gps && a.gpsM > 0) return a.gpsM / 1000;
    return store.kmFor(sessionSteps);
  }

  /// السرعة الحالية كم/س.
  double get speedKmh {
    if (!running) return 0;
    if (active!.gps && _gpsSpeed >= 0) return _gpsSpeed;
    final now = DateTime.now().millisecondsSinceEpoch;
    _window.removeWhere((x) => now - x.$1 > 20000);
    if (_window.length < 2) return 0;
    final dt = (now - _window.first.$1) / 1000;
    if (dt < 4) return 0;
    final steps = store.totalAll - _window.first.$2;
    return steps / dt * (store.s.strideCm / 100) * 3.6;
  }

  double get cadence =>
      speedKmh <= 0 ? 0 : speedKmh / 3.6 / (store.s.strideCm / 100) * 60;

  Future<String?> startSession() async {
    _haptic(heavy: true);
    final a = active;
    if (a != null && !a.running) {
      a.running = true;
      a.segStartTotal = store.totalAll;
      a.segStartTime = DateTime.now();
      if (a.timerEnd != null) {
        a.timerEnd = DateTime.now().add(
          Duration(milliseconds: max(0, a.timerTotalMs - a.baseMs)),
        );
        await Notifier.scheduleTimerEnd(a.timerEnd!);
      }
    } else if (a == null) {
      laps.clear();
      store.active = ActiveSession(
        start: DateTime.now(),
        segStartTotal: store.totalAll,
        segStartTime: DateTime.now(),
        gps: store.s.gps,
      );
    }
    String? warn;
    if (store.active!.gps) warn = await _startGps();
    await _startLive();
    _window.clear();
    await store.save();
    notifyListeners();
    return warn;
  }

  Future<void> pauseSession() async {
    final a = active;
    if (a == null || !a.running) return;
    _haptic();
    a.baseSteps = a.steps(store.totalAll);
    a.baseMs = a.ms(DateTime.now());
    a.running = false;
    a.segStartTime = null;
    _stopGps();
    await LiveService.stop();
    if (a.timerEnd != null) await Notifier.cancel(nTimer);
    await store.save();
    notifyListeners();
  }

  void lap() {
    _haptic();
    laps.add(Lap(sessionSteps, sessionMs, sessionKm));
    notifyListeners();
  }

  Future<Session?> finishSession({DateTime? at}) async {
    final a = active;
    if (a == null) return null;
    final steps = sessionSteps, km = sessionKm;
    var ms = sessionMs;
    if (at != null) {
      ms = min(
        ms,
        a.baseMs +
            (a.segStartTime == null
                ? 0
                : at.difference(a.segStartTime!).inMilliseconds),
      );
    }
    _stopGps();
    await LiveService.stop();
    if (a.timerEnd != null) await Notifier.cancel(nTimer);
    Session? saved;
    if (steps > 0 || ms > 10000) {
      saved = Session(
        start: a.start,
        end: at ?? DateTime.now(),
        steps: steps,
        ms: ms,
        km: km,
        gps: a.gps,
        route: a.route,
      );
      store.sessions.add(saved);
      for (final b in store.checkBadges()) {
        _events.add(AppEvent('badge', 'شارة جديدة', b.desc, badge: b));
      }
    }
    store.active = null;
    laps.clear();
    _haptic(heavy: true);
    await store.save();
    notifyListeners();
    return saved;
  }

  Future<void> resetSession() async {
    _stopGps();
    await LiveService.stop();
    if (active?.timerEnd != null) await Notifier.cancel(nTimer);
    store.active = null;
    laps.clear();
    await store.save();
    notifyListeners();
  }

  void _checkMilestone() {
    final a = active;
    if (a == null || !a.running) return;
    final m = sessionSteps ~/ 1000;
    if (m > a.lastMilestone) {
      a.lastMilestone = m;
      _vibrate([0, 250, 120, 250]);
      LiveService.update(
        _liveText(),
        title: 'أحسنت! ${fmtNum(m * 1000)} خطوة في هذه الجلسة',
      );
    }
  }

  // ---------- المؤقت ----------
  int get timerLeftMs {
    final a = active;
    if (a?.timerEnd == null) return store.s.timerMin * 60000;
    if (!a!.running) {
      return a.timerTotalMs - a.ms(DateTime.now()).clamp(0, a.timerTotalMs);
    }
    return max(0, a.timerEnd!.difference(DateTime.now()).inMilliseconds);
  }

  int get timerTotalMs => active?.timerEnd != null
      ? active!.timerTotalMs
      : store.s.timerMin * 60000;
  bool get timerOn => active?.timerEnd != null;

  Future<void> startTimer(int minutes) async {
    if (active == null || !running) await startSession();
    final a = active!;
    a.timerTotalMs = a.ms(DateTime.now()) + minutes * 60000;
    a.timerEnd = DateTime.now().add(Duration(minutes: minutes));
    await Notifier.scheduleTimerEnd(a.timerEnd!);
    await store.save();
    notifyListeners();
  }

  Future<void> cancelTimer() async {
    final a = active;
    if (a == null) return;
    a.timerEnd = null;
    a.timerTotalMs = 0;
    await Notifier.cancel(nTimer);
    await store.save();
    notifyListeners();
  }

  void _onTick() {
    final a = active;
    if (a != null &&
        a.running &&
        a.timerEnd != null &&
        !DateTime.now().isBefore(a.timerEnd!)) {
      final end = a.timerEnd!;
      finishSession(at: end).then((s) {
        _vibrate([0, 600, 250, 600, 250, 600]);
        _events.add(
          AppEvent(
            'timer',
            'انتهى الوقت المحدد',
            s == null
                ? 'تم إنهاء الجلسة'
                : 'مشيت ${s.steps} خطوة (${s.km.toStringAsFixed(2)} كم)',
          ),
        );
      });
    }
    if (a != null && a.running) {
      notifyListeners();
      if (LiveService.running && _ticks++ % 3 == 0) {
        LiveService.update(_liveText());
      }
    }
  }

  // ---------- GPS ----------
  Future<String?> _startGps({bool withFgs = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return 'خدمة الموقع مغلقة، المسافة ستُحسب من الخطوات';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return 'لم يُسمح بالموقع، المسافة ستُحسب من الخطوات';
      }
      final LocationSettings ls = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 4,
              foregroundNotificationConfig: !withFgs
                  ? null
                  : const ForegroundNotificationConfig(
                      notificationTitle: 'جلسة مشي جارية',
                      notificationText: 'يتم تتبع مسارك والمسافة',
                      notificationIcon: AndroidResource(name: 'ic_stat_walk'),
                      enableWakeLock: true,
                      setOngoing: true,
                    ),
            )
          : AppleSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 4,
              activityType: ActivityType.fitness,
              allowBackgroundLocationUpdates: false,
            );
      _gpsSub?.cancel();
      _lastPos = null;
      _gpsSub = Geolocator.getPositionStream(locationSettings: ls)
          .listen(_onPos, onError: (_) {});
      _gpsActive = true;
      return null;
    } catch (_) {
      return 'تعذّر تشغيل GPS';
    }
  }

  void _onPos(Position p) {
    final a = active;
    if (a == null || !a.running) return;
    if (p.accuracy > 30) return;
    _gpsSpeed = p.speed >= 0 ? p.speed * 3.6 : -1;
    if (_lastPos != null) {
      final d = Geolocator.distanceBetween(
        _lastPos!.latitude,
        _lastPos!.longitude,
        p.latitude,
        p.longitude,
      );
      if (d < 3) return;
      if (d < 150) a.gpsM += d;
    }
    _lastPos = p;
    a.route.add([p.latitude, p.longitude]);
    _saveSoon();
    notifyListeners();
  }

  void _stopGps() {
    _gpsSub?.cancel();
    _gpsSub = null;
    _lastPos = null;
    _gpsSpeed = -1;
    _gpsActive = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _listenSteps();
      notifyListeners();
    } else if (state == AppLifecycleState.paused) {
      store.save(notify: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stepSub?.cancel();
    _statusSub?.cancel();
    _gpsSub?.cancel();
    _tick?.cancel();
    _events.close();
    super.dispose();
  }
}
