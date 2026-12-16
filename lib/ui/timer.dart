import 'package:material_ui/material_ui.dart';

import '../gauge.dart';
import '../theme.dart';
import '../tracker.dart';
import 'common.dart';

class TimerScreen extends StatelessWidget {
  final Tracker t;
  const TimerScreen({super.key, required this.t});

  static const presets = [10, 15, 20, 30, 45, 60];

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final st = t.store;
    final left = t.timerLeftMs, total = t.timerTotalMs;
    final frac = total == 0 ? 0.0 : 1 - left / total;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Panel(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          SizedBox(
            width: 230,
            height: 230,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: frac),
                  duration: const Duration(milliseconds: 900),
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 10, backgroundColor: p.panel2, color: p.accent, strokeCap: StrokeCap.round),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(fmtDur(left),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 48, color: p.ink, shadows: [Shadow(color: p.ink.withValues(alpha: .2), blurRadius: 16)])),
                Text(t.timerOn ? (t.running ? 'متبقٍ' : 'متوقف مؤقتاً') : 'مدة المشي', style: TextStyle(color: p.soft)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            Stat(fmtNum(t.sessionSteps), 'خطوة'),
            Stat(t.sessionKm.toStringAsFixed(2), 'كم'),
            Stat(t.speedKmh.toStringAsFixed(1), 'كم/س'),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: PillButton(
                !t.timerOn ? 'شغّل المؤقت' : (t.running ? 'إيقاف مؤقت' : 'استئناف'),
                primary: true,
                icon: !t.timerOn || !t.running ? Icons.play_arrow_rounded : Icons.pause_rounded,
                onPressed: () async {
                  if (!t.timerOn) {
                    await t.startTimer(st.s.timerMin);
                  } else if (t.running) {
                    await t.pauseSession();
                  } else {
                    await t.startSession();
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: PillButton('إلغاء المؤقت', icon: Icons.stop_rounded, onPressed: t.timerOn ? t.cancelTimer : null)),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('حدّد مدة المشي'),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              for (final m in presets)
                _preset(context, p, m, selected: st.s.timerMin == m, enabled: !t.timerOn),
            ],
          ),
          const SizedBox(height: 12),
          Row(children: [
            Text('مدة أخرى', style: TextStyle(color: p.soft)),
            const Spacer(),
            IconButton.filledTonal(
              onPressed: t.timerOn || st.s.timerMin <= 1 ? null : () => _set(st.s.timerMin - 1),
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 70,
              child: Text('${st.s.timerMin}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: digitFont, fontSize: 22, fontWeight: FontWeight.w700)),
            ),
            IconButton.filledTonal(
              onPressed: t.timerOn || st.s.timerMin >= 300 ? null : () => _set(st.s.timerMin + 1),
              icon: const Icon(Icons.add_rounded),
            ),
            const SizedBox(width: 6),
            Text('دقيقة', style: TextStyle(color: p.soft)),
          ]),
          const SizedBox(height: 8),
          Text('يبدأ عدّ الجلسة مع المؤقت. عند انتهاء الوقت يهتز الهاتف ويصلك تنبيه حتى لو كان التطبيق مغلقاً، وتُحفظ الجلسة.',
              style: TextStyle(color: p.soft, fontSize: 13)),
        ]),
      ),
    ]);
  }

  void _set(int m) {
    t.tap();
    t.store.s.timerMin = m;
    t.store.save();
  }

  Widget _preset(BuildContext context, Palette p, int m, {required bool selected, required bool enabled}) {
    return Material(
      color: p.panel2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? p.accent : p.line, width: selected ? 2 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => _set(m) : null,
        child: Center(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$m', style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: 17)),
              const TextSpan(text: ' د'),
            ]),
            style: TextStyle(color: selected ? p.accent : p.ink),
          ),
        ),
      ),
    );
  }
}
