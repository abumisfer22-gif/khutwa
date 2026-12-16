import 'dart:math';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../gauge.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

class StatsScreen extends StatefulWidget {
  final Store store;
  const StatsScreen({super.key, required this.store});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _range = 7;

  @override
  Widget build(BuildContext context) {
    final st = widget.store, p = PaletteScope.of(context);
    final (thisW, lastW) = st.weekCompare();
    final change = lastW == 0 ? null : (thisW - lastW) / lastW * 100;
    final best = st.bestDay;
    final data = st.lastNDays(_range);
    final sessions = st.sessions.reversed.take(50).toList();

    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(
            _range == 7 ? 'آخر 7 أيام' : 'آخر 30 يوماً',
            trailing: SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: p.accent,
                selectedForegroundColor: Colors.white,
                foregroundColor: p.soft,
                side: BorderSide(color: p.line),
                visualDensity: VisualDensity.compact,
              ),
              segments: const [ButtonSegment(value: 7, label: Text('أسبوع')), ButtonSegment(value: 30, label: Text('شهر'))],
              selected: {_range},
              onSelectionChanged: (v) => setState(() => _range = v.first),
            ),
          ),
          SizedBox(height: 170, child: BarChart(values: data, goal: st.s.goal, days: _range)),
        ]),
      ),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.25,
        children: [
          Chip2(fmtNum(st.avg(7)), 'متوسط الأسبوع'),
          Chip2(fmtNum(st.avg(30)), 'متوسط الشهر'),
          Chip2(best == null ? '--' : fmtNum(best.value), best == null ? 'أفضل يوم' : 'أفضل يوم\n${fmtDate(parseDay(best.key))}'),
          Chip2(fmtNum(thisW), 'هذا الأسبوع'),
          Chip2(change == null ? '--' : '${change >= 0 ? '+' : ''}${change.round()}%', 'مقارنة بالأسبوع الماضي',
              color: change == null ? null : (change >= 0 ? const Color(0xFF2ECC71) : p.accent)),
          Chip2(st.kmFor(st.totalSteps).toStringAsFixed(1), 'مجموع الكيلومترات'),
        ],
      ),
      const SizedBox(height: 16),
      SectionTitle('الجلسات', trailing: Text('${st.sessions.length}', style: TextStyle(color: p.soft, fontFamily: digitFont))),
      if (sessions.isEmpty)
        Panel(child: Text('لا توجد جلسات بعد. اضغط «ابدأ» في صفحة العدّاد لتسجيل أول جلسة.', style: TextStyle(color: p.soft)))
      else
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(children: [
            for (var i = 0; i < sessions.length; i++) ...[
              if (i > 0) Divider(height: 1, color: p.line),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                leading: Icon(sessions[i].route.length > 1 ? Icons.map_rounded : Icons.directions_walk_rounded, color: p.accent),
                title: Text(fmtDate(sessions[i].start), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${fmtTime(sessions[i].start)} – ${fmtTime(sessions[i].end)}', style: TextStyle(color: p.soft, fontSize: 13)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(fmtNum(sessions[i].steps), style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700)),
                  Text('${sessions[i].km.toStringAsFixed(2)} km · ${fmtDur(sessions[i].ms)}', textDirection: TextDirection.ltr, style: TextStyle(color: p.soft, fontSize: 12)),
                ]),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SessionDetail(
                          s: sessions[i],
                          onDelete: () {
                            st.sessions.remove(sessions[i]);
                            st.save();
                          },
                        ))),
              ),
            ],
          ]),
        ),
    ]);
  }
}

class BarChart extends StatelessWidget {
  final List<int> values;
  final int goal, days;
  const BarChart({super.key, required this.values, required this.goal, required this.days});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(days),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, t, _) => CustomPaint(size: Size.infinite, painter: _BarPainter(values, goal, p, t)),
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<int> v;
  final int goal;
  final Palette p;
  final double t;
  _BarPainter(this.v, this.goal, this.p, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 20.0;
    final h = size.height - labelH;
    final mx = max(goal, v.fold(0, max)).toDouble() * 1.08;
    final n = v.length, bw = size.width / n;
    final gy = h - h * goal / mx;
    // خط الهدف المتقطع
    final dash = Paint()..color = p.accent.withValues(alpha: .7)..strokeWidth = 1.2;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, gy), Offset(min(x + 4, size.width), gy), dash);
    }
    final today = DateTime.now();
    for (var i = 0; i < n; i++) {
      // الأحدث على اليسار في الواجهة العربية
      final x = size.width - (i + 1) * bw;
      final bh = max(3.0, h * v[i] / mx * t);
      final r = RRect.fromRectAndRadius(Rect.fromLTWH(x + bw * .18, h - bh, bw * .64, bh), Radius.circular(min(6, bw * .3)));
      final hit = v[i] >= goal;
      canvas.drawRRect(
          r,
          Paint()
            ..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: hit ? [p.accent.withValues(alpha: .7), p.accent] : [p.line, p.soft.withValues(alpha: .7)])
                .createShader(r.outerRect));
      final d = DateTime(today.year, today.month, today.day - (n - 1 - i));
      final showLabel = n <= 7 || d.day % 5 == 0 || i == n - 1;
      if (showLabel) {
        final txt = n <= 7 ? shortDays[d.weekday - 1] : '${d.day}';
        final tp = TextPainter(text: TextSpan(text: txt, style: TextStyle(fontSize: 11, color: i == n - 1 ? p.ink : p.soft, fontFamily: 'Cairo')), textDirection: TextDirection.rtl)..layout();
        tp.paint(canvas, Offset(x + bw / 2 - tp.width / 2, h + 3));
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) => o.t != t || o.v != v || o.p.id != p.id;
}

class SessionDetail extends StatelessWidget {
  final Session s;
  final VoidCallback onDelete;
  const SessionDetail({super.key, required this.s, required this.onDelete});
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    final pts = s.route.map((e) => LatLng(e[0], e[1])).toList();
    final min = s.ms / 60000;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.ink,
        title: Text(fmtDate(s.start)),
        actions: [
          IconButton(
            tooltip: 'حذف الجلسة',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('حذف الجلسة؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ],
                ),
              );
              if (ok == true && context.mounted) {
                onDelete();
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (pts.length > 1)
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 300,
              child: FlutterMap(
                options: MapOptions(
                  initialCameraFit: CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(36)),
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                ),
                children: [
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.stepcounter.khutwa'),
                  PolylineLayer(polylines: [
                    Polyline(points: pts, strokeWidth: 9, color: Colors.black.withValues(alpha: .35)),
                    Polyline(points: pts, strokeWidth: 5, color: p.accent),
                  ]),
                  MarkerLayer(markers: [
                    Marker(point: pts.first, width: 22, height: 22, child: _dot(const Color(0xFF2ECC71))),
                    Marker(point: pts.last, width: 22, height: 22, child: _dot(p.accent)),
                  ]),
                  Align(
                    alignment: AlignmentDirectional.bottomEnd,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      color: Colors.white.withValues(alpha: .8),
                      child: const Text('© OpenStreetMap', style: TextStyle(fontSize: 10, color: Colors.black)),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Panel(child: Text('لا يوجد مسار لهذه الجلسة. فعّل «GPS» من الإعدادات ليُرسم طريقك على الخريطة.', style: TextStyle(color: p.soft))),
        const SizedBox(height: 14),
        Panel(
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              Stat(fmtNum(s.steps), 'خطوة', size: 22),
              Stat(s.km.toStringAsFixed(2), 'كم', size: 22),
              Stat(fmtDur(s.ms), 'المدة', size: 22),
            ]),
            Divider(height: 28, color: p.line),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              Stat(min > 0 ? (s.km / (min / 60)).toStringAsFixed(1) : '0', 'كم/س'),
              Stat(s.km > 0.02 ? '${(min / s.km).floor()}:${(((min / s.km) % 1) * 60).round().clamp(0, 59).toString().padLeft(2, '0')}' : '--', 'دقيقة/كم'),
              Stat(min > 0 ? fmtNum(s.steps / min) : '0', 'خطوة/دقيقة'),
            ]),
            const SizedBox(height: 12),
            Text('${fmtTime(s.start)} – ${fmtTime(s.end)}', style: TextStyle(color: p.soft)),
          ]),
        ),
      ]),
    );
  }

  Widget _dot(Color c) => Container(decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)));
}
