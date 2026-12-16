import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.line));
    return Material(
      color: p.panel,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? Padding(padding: padding, child: child) : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          ?trailing,
        ]),
      );
}

/// قراءة صغيرة: رقم كبير وتحته وصف.
class Stat extends StatelessWidget {
  final String value, label;
  final Color? color;
  final double size;
  const Stat(this.value, this.label, {super.key, this.color, this.size = 18});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: size, color: color ?? p.ink)),
      ),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 12, color: p.soft), textAlign: TextAlign.center),
    ]);
  }
}

class Chip2 extends StatelessWidget {
  final String value, label;
  final Color? color;
  const Chip2(this.value, this.label, {super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
      child: Stat(value, label, color: color, size: 16),
    );
  }
}

class PillButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool primary;
  final IconData? icon;
  const PillButton(this.text, {super.key, this.onPressed, this.primary = false, this.icon});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final fg = primary ? Colors.white : p.ink;
    return SizedBox(
      height: 50,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: primary ? p.accent : p.panel2,
          foregroundColor: fg,
          disabledForegroundColor: p.soft.withValues(alpha: .5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: primary ? p.accent : p.line)),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 15),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 6)],
          Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }
}

/// زر التشغيل الدائري مثل زر تشغيل المحرك.
class EngineButton extends StatelessWidget {
  final bool on;
  final String label, sub;
  final VoidCallback onTap;
  final double size;
  const EngineButton({super.key, required this.on, required this.label, required this.sub, required this.onTap, this.size = 100});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(center: const Alignment(0, -.3), colors: [p.panel2, p.bg]),
          border: Border.all(color: on ? p.accent : p.line, width: 3),
          boxShadow: [
            BoxShadow(color: p.bg, spreadRadius: 6),
            BoxShadow(color: on ? p.accent : p.line, spreadRadius: 8),
            if (on) BoxShadow(color: p.accent.withValues(alpha: .45), blurRadius: 30, spreadRadius: 8),
          ],
        ),
        child: Semantics(
          button: true,
          label: label,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w900, fontSize: size * .17, color: on ? p.accent : p.ink, height: 1.1)),
            Text(sub, style: TextStyle(fontFamily: digitFont, fontSize: size * .1, letterSpacing: 1, color: p.soft)),
          ]),
        ),
      ),
    );
  }
}

IconData badgeIcon(String name) => switch (name) {
      'flag' => Icons.flag_rounded,
      'bolt' => Icons.bolt_rounded,
      'star' => Icons.star_rounded,
      'rocket' => Icons.rocket_launch_rounded,
      'crown' => Icons.workspace_premium_rounded,
      'fire' => Icons.local_fire_department_rounded,
      'trophy' => Icons.emoji_events_rounded,
      'route' => Icons.route_rounded,
      'medal' => Icons.military_tech_rounded,
      'sun' => Icons.wb_twilight_rounded,
      'moon' => Icons.nightlight_round,
      'timer' => Icons.timer_rounded,
      'check' => Icons.task_alt_rounded,
      _ => Icons.star_rounded,
    };

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

const arabicDays = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const shortDays = ['إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
const arabicMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
String fmtDate(DateTime d) => '${arabicDays[d.weekday - 1]} ${d.day} ${arabicMonths[d.month - 1]}';
String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
}
