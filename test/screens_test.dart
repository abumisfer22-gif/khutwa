import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khutwa/main.dart';
import 'package:khutwa/store.dart';
import 'package:khutwa/tracker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  for (final fam in {'Cairo': ['400', '600', '700', '900'], 'Orbitron': ['500', '700', '900']}.entries) {
    final l = FontLoader(fam.key);
    for (final w in fam.value) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/${fam.key}-$w.ttf').readAsBytesSync())));
    }
    await l.load();
  }
  final icons = FontLoader('MaterialIcons');
  final f = File('/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (f.existsSync()) {
    icons.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await icons.load();
  }
}

Store _sample(String theme) {
  final st = Store();
  st.s.theme = theme;
  final r = Random(4);
  final now = DateTime.now();
  for (var i = 0; i < 30; i++) {
    final d = DateTime(now.year, now.month, now.day - i);
    st.days[dayKey(d)] = i == 0 ? 7420 : 4000 + r.nextInt(9000);
  }
  for (var i = 1; i <= 4; i++) {
    st.days[dayKey(DateTime(now.year, now.month, now.day - i))] = 10500 + i * 300;
  }
  st.totalAll = 200000;
  st.lastCounter = 1000;
  final base = DateTime(now.year, now.month, now.day - 1, 17, 30);
  st.sessions = [
    for (var i = 0; i < 4; i++)
      Session(start: base.subtract(Duration(days: i * 2)), end: base.subtract(Duration(days: i * 2)).add(const Duration(minutes: 42)), steps: 4800 + i * 120, ms: 42 * 60000, km: 3.4 + i * .1),
  ];
  st.active = ActiveSession(start: now.subtract(const Duration(minutes: 24)), segStartTotal: st.totalAll - 2650, segStartTime: now.subtract(const Duration(minutes: 24, seconds: 37)));
  st.checkBadges();
  return st;
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  for (final theme in ['dashboard', 'silver', 'carbon']) {
    for (final tab in [0, 1, 2, 3, 4]) {
      if (theme != 'dashboard' && tab != 0) continue;
      testWidgets('screen $theme $tab', (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.625;
        final st = _sample(theme);
        final t = Tracker(st);
        await tester.pumpWidget(KhutwaApp(store: st, tracker: t));
        await tester.pump(const Duration(seconds: 3));
        if (tab > 0) {
          await tester.tap(find.byType(NavigationDestination).at(tab));
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        await expectLater(find.byType(KhutwaApp), matchesGoldenFile('shots/$theme-$tab.png'));
        t.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }
}
