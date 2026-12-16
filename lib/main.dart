import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'gauge.dart';
import 'services.dart';
import 'store.dart';
import 'theme.dart';
import 'tracker.dart';
import 'ui/achievements.dart';
import 'ui/home.dart';
import 'ui/settings.dart';
import 'ui/stats.dart';
import 'ui/timer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.load();
  final tracker = Tracker(store);
  runApp(KhutwaApp(store: store, tracker: tracker));
  // التهيئة التي لا تحتاجها الشاشة الأولى تتم بعد ظهورها
  unawaited(() async {
    await Notifier.init();
    await Notifier.requestPermission();
    await Notifier.scheduleDaily(store.s);
    await Background.init();
    await tracker.start();
  }());
}

class KhutwaApp extends StatelessWidget {
  final Store store;
  final Tracker tracker;
  const KhutwaApp({super.key, required this.store, required this.tracker});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = Palette.byId(store.s.theme);
        SystemChrome.setSystemUIOverlayStyle(p.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
        return PaletteScope(
          p: p,
          child: MaterialApp(
            title: 'عدّاد الخطوات',
            debugShowCheckedModeBanner: false,
            theme: p.theme(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => PaletteScope(p: p, child: child!),
            home: Shell(tracker: tracker),
          ),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  final Tracker tracker;
  const Shell({super.key, required this.tracker});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  StreamSubscription<AppEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.tracker.events.listen(_onEvent);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onEvent(AppEvent e) {
    if (!mounted) return;
    final p = Palette.byId(widget.tracker.store.s.theme);
    showDialog(
      context: context,
      builder: (c) => PaletteScope(
        p: p,
        child: AlertDialog(
          backgroundColor: p.panel,
          icon: e.badge != null
              ? SizedBox(width: 120, height: 130, child: BadgeTile(b: e.badge!, earnedAt: 'now', size: 64))
              : Icon(e.kind == 'timer' ? Icons.timer_rounded : Icons.emoji_events_rounded, size: 64, color: p.accent),
          title: Text(e.title, textAlign: TextAlign.center),
          content: Text(e.body, textAlign: TextAlign.center),
          actions: [Center(child: TextButton(onPressed: () => Navigator.pop(c), child: const Text('رائع!')))],
        ),
      ),
    );
  }

  static const _titles = ['عدّاد الخطوات', 'المؤقت', 'الإحصائيات', 'الإنجازات', 'الإعدادات'];

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final t = widget.tracker;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(0, -1.1), radius: 1.3, colors: [p.bg2, p.bg], stops: const [0, .6]),
        ),
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: t,
            builder: (context, _) {
              final st = t.store;
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                  child: Row(children: [
                    Expanded(child: Text(_titles[_tab], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
                    if (st.streak > 0) ...[
                      Icon(Icons.local_fire_department_rounded, color: p.accent, size: 20),
                      Text('${st.streak}', style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 12),
                    ],
                    Text.rich(TextSpan(children: [
                      TextSpan(text: 'اليوم ', style: TextStyle(color: p.soft, fontSize: 13)),
                      TextSpan(text: fmtNum(st.today), style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: 14)),
                    ])),
                  ]),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        0 => HomeScreen(t: t),
                        1 => TimerScreen(t: t),
                        2 => StatsScreen(store: st),
                        3 => AchievementsScreen(store: st),
                        _ => SettingsScreen(t: t),
                      },
                    ),
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: p.bg.withValues(alpha: .96),
          indicatorColor: p.accent.withValues(alpha: .18),
          labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600, color: s.contains(WidgetState.selected) ? p.accent : p.soft)),
          iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? p.accent : p.soft)),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: NavigationBar(
            height: 66,
            selectedIndex: _tab,
            onDestinationSelected: (i) {
              t.tap();
              setState(() => _tab = i);
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.speed_rounded), label: 'العدّاد'),
              NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'المؤقت'),
              NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'الإحصائيات'),
              NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'الإنجازات'),
              NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'الإعدادات'),
            ],
          ),
        ),
      ),
    );
  }
}
