import 'package:material_ui/material_ui.dart';

import '../gauge.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

class AchievementsScreen extends StatelessWidget {
  final Store store;
  const AchievementsScreen({super.key, required this.store});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context), st = store;
    final streak = st.streak, best = st.bestStreak;
    final todayDone = st.today >= st.s.goal;
    final earned = badgeList.where((b) => st.badges.containsKey(b.id)).length;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Panel(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [streak > 0 ? const Color(0xFFFF8A1F) : p.panel2, streak > 0 ? p.accent : p.line]),
              boxShadow: streak > 0 ? [BoxShadow(color: p.accent.withValues(alpha: .4), blurRadius: 24)] : null,
            ),
            child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 48),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '$streak', style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 40)),
                TextSpan(text: '  ${streak == 1 ? 'يوم' : 'أيام'} متتالية', style: TextStyle(fontSize: 16, color: p.soft)),
              ])),
              Text(
                todayDone
                    ? 'حققت هدف اليوم. أحسنت!'
                    : 'باقي ${fmtNum((st.s.goal - st.today).clamp(0, st.s.goal))} خطوة لتحافظ على السلسلة',
                style: TextStyle(color: todayDone ? p.accent : p.soft, fontSize: 13),
              ),
              Text('أطول سلسلة: $best ${best == 1 ? 'يوم' : 'أيام'}', style: TextStyle(color: p.soft, fontSize: 13)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      SectionTitle('الشارات', trailing: Text('$earned / ${badgeList.length}', style: TextStyle(fontFamily: digitFont, color: p.soft))),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .82,
        children: [for (final b in badgeList) BadgeTile(b: b, earnedAt: st.badges[b.id])],
      ),
    ]);
  }
}

class BadgeTile extends StatelessWidget {
  final Award b;
  final String? earnedAt;
  final double size;
  const BadgeTile({super.key, required this.b, this.earnedAt, this.size = 54});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final on = earnedAt != null;
    return Tooltip(
      message: b.desc,
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: on ? p.accent.withValues(alpha: .6) : p.line)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: on ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [const Color(0xFFFFB03A), p.accent]) : null,
              color: on ? null : p.panel2,
              boxShadow: on ? [BoxShadow(color: p.accent.withValues(alpha: .35), blurRadius: 14)] : null,
            ),
            child: Icon(on ? badgeIcon(b.icon) : Icons.lock_rounded, color: on ? Colors.white : p.soft, size: size * .52),
          ),
          const SizedBox(height: 6),
          Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? p.ink : p.soft)),
          Text(b.desc, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: p.soft, height: 1.3)),
        ]),
      ),
    );
  }
}
