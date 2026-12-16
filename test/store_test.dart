import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khutwa/store.dart';

void main() {
  test('first reading only sets the baseline', () {
    final s = Store();
    final r = s.sync(5000);
    expect(r.added, 0);
    expect(s.today, 0);
  });

  test('steps add up within a day', () {
    final s = Store()..sync(5000);
    s.sync(5100);
    s.sync(5350);
    expect(s.today, 350);
    expect(s.totalAll, 350);
  });

  test('phone reboot (counter resets) counts steps since reboot', () {
    final s = Store()..sync(9000);
    s.sync(9100);
    s.sync(40); // reboot
    expect(s.today, 140);
  });

  test('steps go to the day they are read', () {
    final s = Store();
    final y = DateTime(2026, 12, 15, 22);
    final t = DateTime(2026, 12, 16, 8);
    s.sync(100, now: y);
    s.sync(600, now: y);
    s.sync(900, now: t);
    expect(s.days['2026-12-15'], 500);
    expect(s.days['2026-12-16'], 300);
  });

  test('goal reached fires once per day', () {
    final s = Store()..s.goal = 1000;
    s.sync(0);
    expect(s.sync(999).goalReachedNow, false);
    expect(s.sync(1001).goalReachedNow, true);
    expect(s.sync(1500).goalReachedNow, false);
  });

  test('streak counts consecutive goal days, today optional', () {
    final s = Store()..s.goal = 1000;
    final n = DateTime.now();
    for (var i = 1; i <= 3; i++) {
      s.days[dayKey(DateTime(n.year, n.month, n.day - i))] = 1200;
    }
    expect(s.streak, 3);
    s.days[dayKey(n)] = 1500;
    expect(s.streak, 4);
    expect(s.bestStreak, 4);
  });

  test('badges are awarded once', () {
    final s = Store();
    s.days[dayKey(DateTime.now())] = 10500;
    final b = s.checkBadges().map((e) => e.id).toList();
    expect(b, containsAll(['day_5k', 'day_10k']));
    expect(s.checkBadges(), isEmpty);
  });

  test('backup round trip merges without duplicates', () {
    final a = Store();
    a.days['2026-12-01'] = 8000;
    a.sessions.add(Session(start: DateTime(2026, 12, 1, 7), end: DateTime(2026, 12, 1, 8), steps: 5000, ms: 3600000, km: 3.5));
    final raw = jsonEncode(a.toJson(backup: true));
    final b = Store();
    b.days['2026-12-01'] = 9000;
    b.importBackup(raw);
    b.importBackup(raw);
    expect(b.days['2026-12-01'], 9000);
    expect(b.sessions.length, 1);
    expect(() => b.importBackup('{"x":1}'), throwsFormatException);
  });

  test('active session excludes paused steps', () {
    final s = Store()..sync(0);
    s.sync(100);
    final a = ActiveSession(start: DateTime.now(), segStartTotal: s.totalAll, segStartTime: DateTime.now());
    s.sync(400);
    expect(a.steps(s.totalAll), 300);
    a.baseSteps = a.steps(s.totalAll);
    a.running = false;
    s.sync(900); // walking while paused
    expect(a.steps(s.totalAll), 300);
    a.running = true;
    a.segStartTotal = s.totalAll;
    s.sync(1000);
    expect(a.steps(s.totalAll), 400);
  });
}
