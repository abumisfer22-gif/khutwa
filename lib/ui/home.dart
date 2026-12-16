import 'package:material_ui/material_ui.dart';

import '../gauge.dart';
import '../theme.dart';
import '../tracker.dart';
import 'common.dart';
import 'walk_mode.dart';

GaugeSpec stepsSpec(int goal) => GaugeSpec(max: goal.toDouble(), label: shortK, caption: goal >= 1000 ? 'STEPS ×1000' : 'STEPS');
const speedSpec = GaugeSpec(max: 16, majors: 8, minors: 4, redFrom: .5, label: _speedLabel, caption: 'KM/H');
String _speedLabel(double v) => v.round().toString();

class HomeScreen extends StatefulWidget {
  final Tracker t;
  const HomeScreen({super.key, required this.t});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showSpeed = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.t, st = t.store, p = PaletteScope.of(context);
    final a = t.active;
    final speed = t.speedKmh;
    final needle = a?.running == true ? p.speedColor(speed) : p.accent;
    final today = st.today;
    final km = a != null ? t.sessionKm : st.kmFor(today);
    final ms = t.sessionMs;
    final kcal = km * st.s.weight * 0.75;
    final pace = km > 0.02 && ms > 0 ? (ms / 60000) / km : 0.0;

    final big = _showSpeed
        ? AnimatedGauge(
            value: speed,
            spec: speedSpec,
            needle: needle,
            center: _center(p, speed, 'كم/س', decimals: 1, km: km, ms: ms, session: a != null),
          )
        : AnimatedGauge(
            value: today.toDouble(),
            spec: stepsSpec(st.s.goal),
            needle: needle,
            sweepOnStart: true,
            center: _center(p, today.toDouble(), 'خطوة اليوم', km: km, ms: ms, session: a != null),
          );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (t.sensorState.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(t.sensorState, textAlign: TextAlign.center, style: TextStyle(color: p.soft, fontSize: 13)),
          ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: GestureDetector(
              onTap: () {
                t.tap();
                setState(() => _showSpeed = !_showSpeed);
              },
              child: big,
            ),
          ),
        ),
        Center(child: Text('المس العدّاد للتبديل بين الخطوات والسرعة', style: TextStyle(fontSize: 11, color: p.soft))),
        const SizedBox(height: 12),
        Row(children: [
          SizedBox(
            width: 128,
            child: _showSpeed
                ? AnimatedGauge(value: today.toDouble(), spec: stepsSpec(st.s.goal), needle: p.accent, small: true)
                : AnimatedGauge(value: speed, spec: speedSpec, needle: needle, small: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.55,
              children: [
                Chip2(pace > 0 ? '${pace.floor()}:${((pace % 1) * 60).round().clamp(0, 59).toString().padLeft(2, '0')}' : '--', 'دقيقة/كم'),
                Chip2(fmtNum(t.cadence), 'خطوة/دقيقة'),
                Chip2(fmtNum(kcal), 'سعرة'),
                Chip2('${(today / st.s.goal * 100).clamp(0, 999).round()}%', 'من الهدف', color: today >= st.s.goal ? p.accent : null),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(child: PillButton('لفّة', icon: Icons.flag_outlined, onPressed: a?.running == true ? t.lap : null)),
          const SizedBox(width: 18),
          EngineButton(
            on: a?.running == true,
            label: a?.running == true ? 'إيقاف' : (a != null ? 'استئناف' : 'ابدأ'),
            sub: a?.running == true ? 'STOP' : 'START',
            onTap: () async {
              if (a?.running == true) {
                await t.pauseSession();
              } else {
                final w = await t.startSession();
                if (w != null && context.mounted) toast(context, w);
              }
            },
          ),
          const SizedBox(width: 18),
          Expanded(
            child: PillButton('حفظ', icon: Icons.check_rounded, onPressed: a == null ? null : () async {
              final s = await t.finishSession();
              if (context.mounted) toast(context, s == null ? 'الجلسة قصيرة جداً ولم تُحفظ' : 'تم حفظ الجلسة: ${fmtNum(s.steps)} خطوة');
            }),
          ),
        ]),
        const SizedBox(height: 18),
        if (a != null)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              Stat(fmtNum(t.sessionSteps), 'خطوات الجلسة'),
              Stat(t.sessionKm.toStringAsFixed(2), 'كم'),
              Stat(fmtDur(ms), 'المدة'),
            ]),
          ),
        if (t.laps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Panel(
            child: Column(children: [
              for (var i = t.laps.length - 1; i >= 0; i--) _lapRow(p, i, t.laps),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: PillButton('وضع المشي', icon: Icons.fullscreen_rounded, onPressed: () {
              t.tap();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => WalkMode(t: t)));
            }),
          ),
          if (a != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: PillButton('تصفير', icon: Icons.restart_alt_rounded, onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('تصفير الجلسة؟'),
                    content: const Text('ستُحذف الجلسة الحالية دون حفظ. خطوات اليوم لن تتأثر.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تصفير')),
                    ],
                  ),
                );
                if (ok == true) await t.resetSession();
              }),
            ),
          ],
        ]),
      ],
    );
  }

  Widget _lapRow(Palette p, int i, List<Lap> laps) {
    final l = laps[i], prev = i > 0 ? laps[i - 1] : Lap(0, 0, 0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text('لفّة ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
        Expanded(child: Text(fmtNum(l.steps - prev.steps), textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: digitFont, fontSize: 13))),
        Expanded(child: Text('${(l.km - prev.km).toStringAsFixed(2)} km', textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: digitFont, fontSize: 13))),
        Expanded(child: Text(fmtDur(l.ms - prev.ms), textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: digitFont, fontSize: 13))),
      ]),
    );
  }

  Widget _center(Palette p, double v, String unit, {int decimals = 0, required double km, required int ms, required bool session}) {
    return LayoutBuilder(builder: (_, c) {
      final k = c.maxWidth / 300;
      return Column(children: [
        SizedBox(height: 172 * k),
        RollingNumber(value: v, decimals: decimals, style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 34 * k, color: p.ink, height: 1)),
        SizedBox(height: 4 * k),
        Text(unit, style: TextStyle(fontSize: 11 * k, color: p.soft, height: 1)),
        SizedBox(height: 10 * k),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          DigitalWindow(value: km.toStringAsFixed(2), caption: session ? 'TRIP KM' : 'KM', scale: k),
          SizedBox(width: 10 * k),
          DigitalWindow(value: fmtDur(ms), caption: 'TIME', scale: k),
        ]),
      ]);
    });
  }
}

