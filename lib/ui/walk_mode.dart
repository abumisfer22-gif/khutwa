import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../gauge.dart';
import '../theme.dart';
import '../tracker.dart';
import 'common.dart';
import 'home.dart';

/// وضع المشي: شاشة كاملة بالعدّاد فقط، والشاشة تبقى مضاءة.
class WalkMode extends StatefulWidget {
  final Tracker t;
  const WalkMode({super.key, required this.t});
  @override
  State<WalkMode> createState() => _WalkModeState();
}

class _WalkModeState extends State<WalkMode> {
  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: ListenableBuilder(
        listenable: widget.t,
        builder: (context, _) {
          final t = widget.t, a = t.active;
          final speed = t.speedKmh;
          final needle = a?.running == true ? p.speedColor(speed) : p.accent;
          final steps = a != null ? t.sessionSteps : t.store.today;
          return SafeArea(
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth > c.maxHeight;
              final gauge = AnimatedGauge(
                value: steps.toDouble(),
                spec: stepsSpec(t.store.s.goal),
                needle: needle,
                center: LayoutBuilder(builder: (_, cc) {
                  final k = cc.maxWidth / 300;
                  return Column(children: [
                    SizedBox(height: 168 * k),
                    RollingNumber(value: steps.toDouble(), style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 40 * k, color: p.ink, height: 1)),
                    Text(a != null ? 'خطوات الجلسة' : 'خطوة اليوم', style: TextStyle(fontSize: 11 * k, color: p.soft)),
                    SizedBox(height: 6 * k),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      DigitalWindow(value: (a != null ? t.sessionKm : t.store.kmFor(steps)).toStringAsFixed(2), caption: 'KM', scale: k * 1.1),
                      SizedBox(width: 10 * k),
                      DigitalWindow(value: speed.toStringAsFixed(1), caption: 'KM/H', scale: k * 1.1, color: needle),
                    ]),
                  ]);
                }),
              );
              final side = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(fmtDur(t.sessionMs),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 56, color: p.ink, shadows: [Shadow(color: p.ink.withValues(alpha: .2), blurRadius: 18)])),
                if (t.timerOn)
                  Text('متبقٍ ${fmtDur(t.timerLeftMs)}', textDirection: TextDirection.rtl, style: TextStyle(color: p.accent, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                EngineButton(
                  on: a?.running == true,
                  size: 110,
                  label: a?.running == true ? 'إيقاف' : (a != null ? 'استئناف' : 'ابدأ'),
                  sub: a?.running == true ? 'STOP' : 'START',
                  onTap: () => a?.running == true ? t.pauseSession() : t.startSession(),
                ),
              ]);
              return Stack(children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: wide
                      ? Row(children: [Expanded(child: Center(child: gauge)), Expanded(child: side)])
                      : Column(children: [Expanded(flex: 5, child: Center(child: gauge)), Expanded(flex: 3, child: side)]),
                ),
                PositionedDirectional(
                  top: 4,
                  start: 4,
                  child: IconButton(
                    tooltip: 'خروج',
                    icon: Icon(Icons.close_rounded, color: p.soft, size: 28),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ]);
            }),
          );
        },
      ),
    );
  }
}
