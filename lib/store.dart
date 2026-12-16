import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime parseDay(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

class Settings {
  int height = 170, weight = 70, strideCm = 70, goal = 10000;
  String theme = 'dashboard';
  bool gps = false;
  bool dailyReminder = true;
  int reminderHour = 17, reminderMinute = 0;
  bool inactivity = true;
  int activeStart = 8, activeEnd = 22;
  bool goalNotify = true;
  bool haptics = true;
  int timerMin = 30;

  Map<String, dynamic> toJson() => {
        'height': height, 'weight': weight, 'strideCm': strideCm, 'goal': goal, 'theme': theme, 'gps': gps,
        'dailyReminder': dailyReminder, 'reminderHour': reminderHour, 'reminderMinute': reminderMinute,
        'inactivity': inactivity, 'activeStart': activeStart, 'activeEnd': activeEnd, 'goalNotify': goalNotify,
        'haptics': haptics, 'timerMin': timerMin,
      };

  static Settings fromJson(Map<String, dynamic>? j) {
    final s = Settings();
    if (j == null) return s;
    s.height = j['height'] ?? s.height;
    s.weight = j['weight'] ?? s.weight;
    s.strideCm = j['strideCm'] ?? s.strideCm;
    s.goal = j['goal'] ?? s.goal;
    s.theme = j['theme'] ?? s.theme;
    s.gps = j['gps'] ?? s.gps;
    s.dailyReminder = j['dailyReminder'] ?? s.dailyReminder;
    s.reminderHour = j['reminderHour'] ?? s.reminderHour;
    s.reminderMinute = j['reminderMinute'] ?? s.reminderMinute;
    s.inactivity = j['inactivity'] ?? s.inactivity;
    s.activeStart = j['activeStart'] ?? s.activeStart;
    s.activeEnd = j['activeEnd'] ?? s.activeEnd;
    s.goalNotify = j['goalNotify'] ?? s.goalNotify;
    s.haptics = j['haptics'] ?? s.haptics;
    s.timerMin = j['timerMin'] ?? s.timerMin;
    return s;
  }
}

class Session {
  DateTime start, end;
  int steps, ms;
  double km;
  bool gps;
  List<List<double>> route; // [lat, lng]
  Session({required this.start, required this.end, required this.steps, required this.ms, required this.km, this.gps = false, List<List<double>>? route})
      : route = route ?? [];

  Map<String, dynamic> toJson() => {
        'start': start.toIso8601String(), 'end': end.toIso8601String(), 'steps': steps, 'ms': ms, 'km': km, 'gps': gps,
        'route': route.map((p) => [double.parse(p[0].toStringAsFixed(6)), double.parse(p[1].toStringAsFixed(6))]).toList(),
      };
  static Session fromJson(Map<String, dynamic> j) => Session(
        start: DateTime.parse(j['start']),
        end: DateTime.parse(j['end']),
        steps: j['steps'] ?? 0,
        ms: j['ms'] ?? 0,
        km: (j['km'] ?? 0).toDouble(),
        gps: j['gps'] ?? false,
        route: ((j['route'] ?? []) as List).map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()]).toList(),
      );
}

/// جلسة مشي جارية: تُحفظ باستمرار حتى لا تضيع إذا أُغلق التطبيق.
class ActiveSession {
  DateTime start;
  bool running;
  int baseSteps; // خطوات المقاطع السابقة (قبل آخر إيقاف مؤقت)
  int segStartTotal; // قيمة totalAll عند بداية المقطع الحالي
  int baseMs;
  DateTime? segStartTime;
  double gpsM;
  bool gps;
  List<List<double>> route;
  DateTime? timerEnd;
  int timerTotalMs;
  int lastMilestone;
  ActiveSession({
    required this.start,
    this.running = true,
    this.baseSteps = 0,
    required this.segStartTotal,
    this.baseMs = 0,
    this.segStartTime,
    this.gpsM = 0,
    this.gps = false,
    List<List<double>>? route,
    this.timerEnd,
    this.timerTotalMs = 0,
    this.lastMilestone = 0,
  }) : route = route ?? [];

  int steps(int totalAll) => baseSteps + (running ? max(0, totalAll - segStartTotal) : 0);
  int ms(DateTime now) => baseMs + (running && segStartTime != null ? now.difference(segStartTime!).inMilliseconds : 0);

  Map<String, dynamic> toJson() => {
        'start': start.toIso8601String(), 'running': running, 'baseSteps': baseSteps, 'segStartTotal': segStartTotal,
        'baseMs': baseMs, 'segStartTime': segStartTime?.toIso8601String(), 'gpsM': gpsM, 'gps': gps, 'route': route,
        'timerEnd': timerEnd?.toIso8601String(), 'timerTotalMs': timerTotalMs, 'lastMilestone': lastMilestone,
      };
  static ActiveSession fromJson(Map<String, dynamic> j) => ActiveSession(
        start: DateTime.parse(j['start']),
        running: j['running'] ?? false,
        baseSteps: j['baseSteps'] ?? 0,
        segStartTotal: j['segStartTotal'] ?? 0,
        baseMs: j['baseMs'] ?? 0,
        segStartTime: j['segStartTime'] == null ? null : DateTime.parse(j['segStartTime']),
        gpsM: (j['gpsM'] ?? 0).toDouble(),
        gps: j['gps'] ?? false,
        route: ((j['route'] ?? []) as List).map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()]).toList(),
        timerEnd: j['timerEnd'] == null ? null : DateTime.parse(j['timerEnd']),
        timerTotalMs: j['timerTotalMs'] ?? 0,
        lastMilestone: j['lastMilestone'] ?? 0,
      );
}

class Award {
  final String id, title, desc;
  final String icon; // اسم رمز
  const Award(this.id, this.title, this.desc, this.icon);
}

const badgeList = <Award>[
  Award('first_session', 'البداية', 'أنهيت أول جلسة مشي', 'flag'),
  Award('day_5k', '5 آلاف', '5,000 خطوة في يوم واحد', 'bolt'),
  Award('day_10k', '10 آلاف', '10,000 خطوة في يوم واحد', 'star'),
  Award('day_15k', '15 ألفاً', '15,000 خطوة في يوم واحد', 'rocket'),
  Award('day_20k', '20 ألفاً', '20,000 خطوة في يوم واحد', 'crown'),
  Award('streak_3', '3 أيام', 'حققت هدفك 3 أيام متتالية', 'fire'),
  Award('streak_7', 'أسبوع كامل', 'حققت هدفك 7 أيام متتالية', 'fire'),
  Award('streak_30', 'شهر كامل', 'حققت هدفك 30 يوماً متتالية', 'trophy'),
  Award('dist_10', 'أول 10 كم', 'مجموع مشيك 10 كم', 'route'),
  Award('dist_50', '50 كم', 'مجموع مشيك 50 كم', 'route'),
  Award('dist_100', '100 كم', 'مجموع مشيك 100 كم', 'medal'),
  Award('early_bird', 'مبكّر', 'بدأت جلسة قبل السابعة صباحاً', 'sun'),
  Award('night_walker', 'مشّاء الليل', 'بدأت جلسة بعد التاسعة مساءً', 'moon'),
  Award('long_walk', 'نَفَس طويل', 'جلسة واحدة مدتها ساعة أو أكثر', 'timer'),
  Award('sessions_10', 'منتظم', 'أنهيت 10 جلسات', 'check'),
];

class SyncResult {
  int added = 0;
  bool goalReachedNow = false;
  List<Award> newBadges = [];
}

/// كل بيانات التطبيق. تُحفظ كنص JSON واحد في SharedPreferences.
class Store extends ChangeNotifier {
  static const _key = 'khutwa.data.v1';
  Settings s = Settings();
  Map<String, int> days = {};
  List<Session> sessions = [];
  Map<String, String> badges = {};
  int? lastCounter;
  int totalAll = 0;
  List<List<int>> snaps = []; // [ms, totalAll]
  String? goalNotifiedDay;
  int? lastInactivityNotify;
  ActiveSession? active;
  bool sweptOnce = false;

  static Future<Store> load() async {
    final st = Store();
    await st.reload();
    return st;
  }

  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_key);
    if (raw != null) fromJson(jsonDecode(raw));
    notifyListeners();
  }

  void fromJson(Map<String, dynamic> j) {
    s = Settings.fromJson(j['settings']);
    days = Map<String, int>.from(j['days'] ?? {});
    sessions = ((j['sessions'] ?? []) as List).map((e) => Session.fromJson(Map<String, dynamic>.from(e))).toList();
    badges = Map<String, String>.from(j['badges'] ?? {});
    lastCounter = j['lastCounter'];
    totalAll = j['totalAll'] ?? 0;
    snaps = ((j['snaps'] ?? []) as List).map((e) => List<int>.from(e)).toList();
    goalNotifiedDay = j['goalNotifiedDay'];
    lastInactivityNotify = j['lastInactivityNotify'];
    active = j['active'] == null ? null : ActiveSession.fromJson(Map<String, dynamic>.from(j['active']));
  }

  Map<String, dynamic> toJson({bool backup = false}) => {
        'app': 'khutwa',
        'version': 1,
        'settings': s.toJson(),
        'days': days,
        'sessions': sessions.map((e) => e.toJson()).toList(),
        'badges': badges,
        if (!backup) ...{
          'lastCounter': lastCounter,
          'totalAll': totalAll,
          'snaps': snaps,
          'goalNotifiedDay': goalNotifiedDay,
          'lastInactivityNotify': lastInactivityNotify,
          'active': active?.toJson(),
        },
      };

  Future<void> save({bool notify = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(toJson()));
    if (notify) notifyListeners();
  }

  /// يستورد نسخة احتياطية: يدمج الأيام (الأكبر يفوز) والجلسات (بدون تكرار) والشارات.
  String importBackup(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map || j['app'] != 'khutwa') throw const FormatException('ليس ملف نسخة احتياطية من هذا التطبيق');
    final other = Store()..fromJson(Map<String, dynamic>.from(j));
    other.days.forEach((k, v) => days[k] = max(days[k] ?? 0, v));
    final seen = sessions.map((e) => e.start.toIso8601String()).toSet();
    var added = 0;
    for (final x in other.sessions) {
      if (seen.add(x.start.toIso8601String())) {
        sessions.add(x);
        added++;
      }
    }
    sessions.sort((a, b) => a.start.compareTo(b.start));
    other.badges.forEach((k, v) => badges.putIfAbsent(k, () => v));
    s = other.s;
    return 'تم استيراد ${other.days.length} يوماً و$added جلسة';
  }

  // ---------- العدّ ----------
  int get today => days[dayKey(DateTime.now())] ?? 0;
  double get strideKm => s.strideCm / 100000;
  double kmFor(int steps) => steps * strideKm;

  /// يُستدعى بقيمة عدّاد الخطوات في الهاتف (تراكمي منذ تشغيل الجهاز).
  SyncResult sync(int counter, {DateTime? now}) {
    now ??= DateTime.now();
    final r = SyncResult();
    final last = lastCounter;
    lastCounter = counter;
    if (last == null) return r;
    var delta = counter - last;
    if (delta < 0) delta = counter; // أُعيد تشغيل الهاتف فبدأ العدّاد من الصفر
    if (delta <= 0) return r;
    if (delta > 60000) delta = 0; // قراءة غير منطقية
    final k = dayKey(now);
    final before = days[k] ?? 0;
    days[k] = before + delta;
    totalAll += delta;
    r.added = delta;
    final nowMs = now.millisecondsSinceEpoch;
    if (snaps.isEmpty || nowMs - snaps.last[0] > 5 * 60000) snaps.add([nowMs, totalAll]);
    snaps.removeWhere((x) => nowMs - x[0] > 4 * 3600000);
    if (before < s.goal && days[k]! >= s.goal && goalNotifiedDay != k) {
      goalNotifiedDay = k;
      r.goalReachedNow = true;
    }
    r.newBadges = checkBadges();
    return r;
  }

  /// خطوات آخر [minutes] دقيقة من اللقطات المحفوظة.
  int stepsInLast(int minutes, {DateTime? now}) {
    now ??= DateTime.now();
    final from = now.millisecondsSinceEpoch - minutes * 60000;
    final older = snaps.where((x) => x[0] <= from).toList();
    if (older.isEmpty) return 1 << 30; // لا توجد بيانات كافية: لا نزعج المستخدم
    return totalAll - older.last[1];
  }

  // ---------- الإحصائيات ----------
  int daySteps(DateTime d) => days[dayKey(d)] ?? 0;
  List<int> lastNDays(int n) {
    final t = DateTime.now();
    return List.generate(n, (i) => daySteps(DateTime(t.year, t.month, t.day - (n - 1 - i))));
  }

  int get streak {
    final t = DateTime.now();
    var d = DateTime(t.year, t.month, t.day);
    if (daySteps(d) < s.goal) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (daySteps(d) >= s.goal) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  int get bestStreak {
    if (days.isEmpty) return 0;
    final ks = days.keys.where((k) => days[k]! >= s.goal).map(parseDay).toList()..sort();
    var best = 0, cur = 0;
    DateTime? prev;
    for (final d in ks) {
      cur = (prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d) ? cur + 1 : 1;
      best = max(best, cur);
      prev = d;
    }
    return best;
  }

  MapEntry<String, int>? get bestDay {
    if (days.isEmpty) return null;
    return days.entries.reduce((a, b) => b.value > a.value ? b : a);
  }

  int get totalSteps => days.values.fold(0, (a, b) => a + b);

  double avg(int n) {
    final l = lastNDays(n);
    return l.reduce((a, b) => a + b) / n;
  }

  /// مجموع هذا الأسبوع (آخر 7 أيام) والأسبوع الذي قبله.
  (int, int) weekCompare() {
    final l = lastNDays(14);
    return (l.sublist(7).fold(0, (a, b) => a + b), l.sublist(0, 7).fold(0, (a, b) => a + b));
  }

  // ---------- الشارات ----------
  List<Award> checkBadges() {
    final earned = <String>{};
    final maxDay = days.values.fold(0, max);
    if (sessions.isNotEmpty) earned.add('first_session');
    if (maxDay >= 5000) earned.add('day_5k');
    if (maxDay >= 10000) earned.add('day_10k');
    if (maxDay >= 15000) earned.add('day_15k');
    if (maxDay >= 20000) earned.add('day_20k');
    final bs = max(streak, bestStreak);
    if (bs >= 3) earned.add('streak_3');
    if (bs >= 7) earned.add('streak_7');
    if (bs >= 30) earned.add('streak_30');
    final km = kmFor(totalSteps);
    if (km >= 10) earned.add('dist_10');
    if (km >= 50) earned.add('dist_50');
    if (km >= 100) earned.add('dist_100');
    if (sessions.any((x) => x.start.hour < 7 && x.ms > 5 * 60000)) earned.add('early_bird');
    if (sessions.any((x) => x.start.hour >= 21 && x.ms > 5 * 60000)) earned.add('night_walker');
    if (sessions.any((x) => x.ms >= 3600000)) earned.add('long_walk');
    if (sessions.length >= 10) earned.add('sessions_10');
    final fresh = <Award>[];
    for (final b in badgeList) {
      if (earned.contains(b.id) && !badges.containsKey(b.id)) {
        badges[b.id] = DateTime.now().toIso8601String();
        fresh.add(b);
      }
    }
    return fresh;
  }
}
