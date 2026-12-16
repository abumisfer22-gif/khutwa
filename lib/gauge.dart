import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

const _a0 = -225 * pi / 180; // زاوية البداية
const _sweep = 270 * pi / 180;

class GaugeSpec {
  final double max;
  final int majors; // عدد الأقسام الرئيسية
  final int minors; // عدد الأقسام الفرعية بين كل رئيسيين
  final double redFrom; // نسبة بداية المنطقة الحمراء
  final String Function(double v) label;
  final String caption;
  const GaugeSpec({required this.max, this.majors = 10, this.minors = 5, this.redFrom = .8, required this.label, this.caption = ''});
}

class GaugePainter extends CustomPainter {
  final double frac; // 0..1
  final GaugeSpec spec;
  final Palette p;
  final Color needle;
  final bool small;
  GaugePainter({required this.frac, required this.spec, required this.p, required this.needle, this.small = false});

  Offset _pt(Offset c, double a, double r) => c + Offset(cos(a) * r, sin(a) * r);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);
    final k = s / 300; // مقياس نسبةً إلى تصميم 300 بكسل

    // الإطار المعدني
    canvas.drawCircle(c, 148 * k,
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.rimTop, p.face2, p.rimBottom]).createShader(Rect.fromCircle(center: c, radius: 148 * k)));
    // الوجه
    canvas.drawCircle(c, 141 * k,
        Paint()..shader = RadialGradient(center: const Alignment(0, -.15), radius: .62, colors: [p.face1, Color.lerp(p.face1, p.face2, .7)!, p.face2], stops: const [0, .85, 1]).createShader(Rect.fromCircle(center: c, radius: 141 * k)));

    final rr = 128 * k;
    final arcRect = Rect.fromCircle(center: c, radius: rr);
    final sw = (small ? 6 : 7) * k;
    canvas.drawArc(arcRect, _a0, _sweep, false, Paint()..style = PaintingStyle.stroke..strokeWidth = sw..strokeCap = StrokeCap.round..color = p.line);

    // قوس التقدّم المتوهج
    if (frac > 0.001) {
      final grad = SweepGradient(
        startAngle: 0,
        endAngle: 2 * pi,
        transform: const GradientRotation(_a0 - 0.05),
        colors: [Color.lerp(needle, Colors.white, .35)!, needle],
        stops: const [0, .75],
      ).createShader(arcRect);
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw * 2.2
        ..strokeCap = StrokeCap.round
        ..color = needle.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * k);
      canvas.drawArc(arcRect, _a0, _sweep * frac, false, glow);
      canvas.drawArc(arcRect, _a0, _sweep * frac, false, Paint()..style = PaintingStyle.stroke..strokeWidth = sw..strokeCap = StrokeCap.round..shader = grad);
    }

    // التدريجات والأرقام
    final n = spec.majors * spec.minors;
    for (var i = 0; i <= n; i++) {
      final f = i / n, a = _a0 + _sweep * f, major = i % spec.minors == 0;
      final red = f >= spec.redFrom - 1e-9;
      final col = red ? p.accent : p.tick;
      canvas.drawLine(_pt(c, a, (major ? 111 : 116) * k), _pt(c, a, 121 * k),
          Paint()..color = col.withValues(alpha: major ? 1 : .55)..strokeWidth = (major ? 2.6 : 1.2) * k);
      if (major) {
        final tp = TextPainter(
          text: TextSpan(text: spec.label(spec.max * f), style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: (small ? 15 : 12) * k, color: red ? p.accent : p.ink)),
          textDirection: TextDirection.ltr,
        )..layout();
        final pos = _pt(c, a, (small ? 92 : 97) * k);
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
      }
    }

    if (spec.caption.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(text: spec.caption, style: TextStyle(fontFamily: digitFont, fontSize: (small ? 11 : 8) * k, letterSpacing: 1.5 * k, color: p.soft)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - (small ? 52 : 62) * k));
    }

    // الإبرة
    final a = _a0 + _sweep * frac.clamp(0.0, 1.0);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(a);
    final len = rr - 16 * k;
    final path = Path()
      ..moveTo(-18 * k, -1.2 * k)
      ..lineTo(0, -4 * k)
      ..lineTo(len, -.8 * k)
      ..lineTo(len, .8 * k)
      ..lineTo(0, 4 * k)
      ..lineTo(-18 * k, 1.2 * k)
      ..close();
    canvas.drawPath(path, Paint()..color = needle.withValues(alpha: .5)..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * k));
    canvas.drawPath(path, Paint()..color = needle);
    canvas.restore();
    canvas.drawCircle(c, 11 * k, Paint()..color = p.line);
    canvas.drawCircle(c, 11 * k, Paint()..style = PaintingStyle.stroke..strokeWidth = 2 * k..color = p.rimTop.withValues(alpha: .6));
    canvas.drawCircle(c, 4 * k, Paint()..color = needle);
  }

  @override
  bool shouldRepaint(GaugePainter o) => o.frac != frac || o.needle != needle || o.p.id != p.id || o.spec.max != spec.max;
}

/// عدّاد متحرك: الإبرة تنتقل بنعومة، ومع أول ظهور تدور إلى النهاية ثم تعود (مثل السيارة).
class AnimatedGauge extends StatefulWidget {
  final double value;
  final GaugeSpec spec;
  final Color needle;
  final bool sweepOnStart, small;
  final Widget? center;
  const AnimatedGauge({super.key, required this.value, required this.spec, required this.needle, this.sweepOnStart = false, this.small = false, this.center});
  @override
  State<AnimatedGauge> createState() => _AnimatedGaugeState();
}

class _AnimatedGaugeState extends State<AnimatedGauge> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late Animation<double> _anim;
  double _from = 0;

  double get _target => (widget.value / widget.spec.max).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    if (widget.sweepOnStart && !MediaQueryData.fromView(WidgetsBinding.instance.platformDispatcher.views.first).disableAnimations) {
      _c.duration = const Duration(milliseconds: 1700);
      _anim = TweenSequence<double>([
        TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeInOutCubic)), weight: 45),
        TweenSequenceItem(tween: ConstantTween(1.0), weight: 10),
        TweenSequenceItem(tween: Tween(begin: 1.0, end: _target).chain(CurveTween(curve: Curves.easeOutBack)), weight: 45),
      ]).animate(_c);
      _c.forward().then((_) => _c.duration = const Duration(milliseconds: 700));
    } else {
      _anim = AlwaysStoppedAnimation(_target);
      _from = _target;
    }
  }

  @override
  void didUpdateWidget(AnimatedGauge old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value || old.spec.max != widget.spec.max) {
      if (_c.isAnimating && _c.duration!.inMilliseconds > 1000) return; // دع حركة البداية تكتمل
      _from = _anim.value;
      _anim = Tween(begin: _from, end: _target).chain(CurveTween(curve: Curves.easeOutBack)).animate(_c);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return AspectRatio(
      aspectRatio: 1,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) => CustomPaint(
          painter: GaugePainter(frac: _anim.value, spec: widget.spec, p: p, needle: widget.needle, small: widget.small),
          child: child,
        ),
        child: widget.center,
      ),
    );
  }
}

/// رقم يتصاعد بنعومة بدل القفز.
class RollingNumber extends StatelessWidget {
  final double value;
  final int decimals;
  final TextStyle style;
  final bool grouping;
  const RollingNumber({super.key, required this.value, this.decimals = 0, required this.style, this.grouping = true});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(fmtNum(v, decimals: decimals, grouping: grouping), style: style, textDirection: TextDirection.ltr),
    );
  }
}

String fmtNum(num v, {int decimals = 0, bool grouping = true}) {
  if (decimals > 0) return v.toStringAsFixed(decimals);
  final s = v.round().toString();
  if (!grouping) return s;
  return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}

String fmtDur(int ms) {
  final s = ms ~/ 1000, h = s ~/ 3600, m = (s ~/ 60) % 60, ss = s % 60;
  String two(int x) => x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(ss)}' : '${two(m)}:${two(ss)}';
}

String shortK(double v) {
  if (v >= 1000) {
    final k = v / 1000;
    return k == k.roundToDouble() ? k.round().toString() : k.toStringAsFixed(1);
  }
  return v.round().toString();
}

/// شاشة رقمية صغيرة مثل عدّاد المسافة في السيارة.
class DigitalWindow extends StatelessWidget {
  final String value, caption;
  final Color? color;
  final double scale;
  const DigitalWindow({super.key, required this.value, required this.caption, this.color, this.scale = 1});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final col = color ?? p.digital;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 4 * scale),
        decoration: BoxDecoration(
          color: p.brightness == Brightness.dark ? const Color(0xFF050607) : const Color(0xFF1B1E23),
          borderRadius: BorderRadius.circular(6 * scale),
          border: Border.all(color: p.line),
        ),
        child: Text(value,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: 14 * scale, color: col, shadows: [Shadow(color: col.withValues(alpha: .6), blurRadius: 6)])),
      ),
      SizedBox(height: 3 * scale),
      Text(caption, style: TextStyle(fontFamily: digitFont, fontSize: 8 * scale, letterSpacing: 1, color: p.soft)),
    ]);
  }
}
