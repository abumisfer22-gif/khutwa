import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../gauge.dart';
import '../live_service.dart';
import '../services.dart';
import '../store.dart';
import '../theme.dart';
import '../tracker.dart';
import 'common.dart';

class SettingsScreen extends StatelessWidget {
  final Tracker t;
  const SettingsScreen({super.key, required this.t});

  Store get st => t.store;
  Settings get s => st.s;

  Future<void> _save() async {
    await st.save();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
      const SectionTitle('بياناتك'),
      Panel(
        child: Column(children: [
          _stepper(context, 'الطول', s.height, 'سم', 100, 230, (v) {
            s.height = v;
            s.strideCm = (v * 0.415).round();
          }),
          _stepper(context, 'الوزن', s.weight, 'كغ', 25, 250, (v) => s.weight = v),
          _stepper(context, 'طول الخطوة', s.strideCm, 'سم', 30, 150, (v) => s.strideCm = v),
          _stepper(context, 'الهدف اليومي', s.goal, 'خطوة', 1000, 50000, (v) => s.goal = v, step: 500),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: PillButton('معايرة طول الخطوة', icon: Icons.straighten_rounded, onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => CalibrateScreen(t: t)));
            }),
          ),
          const SizedBox(height: 6),
          Text('طول الخطوة يُقدَّر من طولك، والمعايرة تجعله أدق: تمشي مسافة معروفة ويحسبه التطبيق.', style: TextStyle(color: p.soft, fontSize: 12)),
        ]),
      ),
      const SizedBox(height: 18),
      const SectionTitle('حساب المسافة'),
      Panel(
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          RadioGroup<bool>(
            groupValue: s.gps,
            onChanged: (v) {
              s.gps = v ?? false;
              _save();
            },
            child: Column(children: [
              RadioListTile<bool>(value: false, activeColor: p.accent, title: const Text('من الخطوات'), subtitle: Text('لا يحتاج الموقع، ويوفّر البطارية', style: TextStyle(color: p.soft, fontSize: 12))),
              RadioListTile<bool>(value: true, activeColor: p.accent, title: const Text('من GPS مع رسم المسار'), subtitle: Text('أدق في الخارج، ويرسم طريقك على الخريطة', style: TextStyle(color: p.soft, fontSize: 12))),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      const SectionTitle('المظهر'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (final th in Palette.all) ...[
              Expanded(child: _themeTile(context, th, selected: s.theme == th.id)),
              if (th != Palette.all.last) const SizedBox(width: 10),
            ],
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('الاهتزاز'),
            subtitle: Text('عند الأزرار وعند كل 1000 خطوة في الجلسة', style: TextStyle(color: p.soft, fontSize: 12)),
            value: s.haptics,
            onChanged: (v) {
              s.haptics = v;
              _save();
            },
          ),
        ]),
      ),
      const SizedBox(height: 18),
      const SectionTitle('التذكيرات'),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تذكير يومي بالمشي'),
            subtitle: Text('كل يوم الساعة ${_hm(s.reminderHour, s.reminderMinute)}', style: TextStyle(color: p.soft, fontSize: 12)),
            value: s.dailyReminder,
            onChanged: (v) async {
              s.dailyReminder = v;
              if (v) await Notifier.requestPermission();
              await _save();
              await Notifier.scheduleDaily(s);
            },
          ),
          if (s.dailyReminder)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.schedule_rounded),
                label: const Text('تغيير الوقت'),
                onPressed: () async {
                  final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute));
                  if (r == null) return;
                  s.reminderHour = r.hour;
                  s.reminderMinute = r.minute;
                  await _save();
                  await Notifier.scheduleDaily(s);
                },
              ),
            ),
          Divider(color: p.line),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تنبيه الجلوس الطويل'),
            subtitle: Text('إذا لم تتحرك ساعة بين ${_hm(s.activeStart, 0)} و${_hm(s.activeEnd, 0)}', style: TextStyle(color: p.soft, fontSize: 12)),
            value: s.inactivity,
            onChanged: (v) async {
              s.inactivity = v;
              if (v) await Notifier.requestPermission();
              await _save();
            },
          ),
          if (s.inactivity)
            Row(children: [
              Expanded(
                child: TextButton(
                  onPressed: () => _pickHour(context, s.activeStart, (h) => s.activeStart = h),
                  child: Text('من ${_hm(s.activeStart, 0)}'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => _pickHour(context, s.activeEnd, (h) => s.activeEnd = h),
                  child: Text('إلى ${_hm(s.activeEnd, 0)}'),
                ),
              ),
            ]),
          Divider(color: p.line),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تهنئة عند تحقيق الهدف'),
            value: s.goalNotify,
            onChanged: (v) {
              s.goalNotify = v;
              _save();
            },
          ),
        ]),
      ),
      const SizedBox(height: 18),
      const SectionTitle('العمل في الخلفية'),
      Panel(
        child: FutureBuilder<bool>(
          future: LiveService.batteryExempt,
          builder: (context, snap) {
            final ok = snap.data ?? true;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(ok ? Icons.battery_charging_full_rounded : Icons.battery_alert_rounded, color: ok ? const Color(0xFF2ECC71) : p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(ok ? 'التطبيق مستثنى من توفير البطارية' : 'توفير البطارية قد يؤخّر العدّ والتذكيرات',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 6),
              Text('أثناء جلسة المشي يظهر إشعار ثابت بالخطوات والوقت، ويبقى التطبيق يعمل والشاشة مقفلة.',
                  style: TextStyle(color: p.soft, fontSize: 13)),
              if (!ok) ...[
                const SizedBox(height: 10),
                PillButton('استثناء التطبيق من توفير البطارية', icon: Icons.bolt_rounded, onPressed: () async {
                  await LiveService.requestBatteryExemption();
                  await st.save();
                }),
              ],
            ]);
          },
        ),
      ),
      const SizedBox(height: 18),
      const SectionTitle('النسخ الاحتياطي'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('احفظ سجلك في ملف لتنقله إلى هاتف آخر أو تسترجعه لاحقاً.', style: TextStyle(color: p.soft, fontSize: 13)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: PillButton('تصدير', icon: Icons.upload_file_rounded, onPressed: () => _export(context))),
            const SizedBox(width: 10),
            Expanded(child: PillButton('استيراد', icon: Icons.download_rounded, onPressed: () => _import(context))),
          ]),
        ]),
      ),
      const SizedBox(height: 18),
      Center(child: Text('عدّاد الخطوات · الإصدار 1.1', style: TextStyle(color: p.soft, fontSize: 12))),
    ]);
  }

  String _hm(int h, int m) {
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '$hh:${m.toString().padLeft(2, '0')} ${h < 12 ? 'ص' : 'م'}';
  }

  Future<void> _pickHour(BuildContext context, int cur, void Function(int) set) async {
    final r = await showTimePicker(context: context, initialTime: TimeOfDay(hour: cur, minute: 0));
    if (r == null) return;
    set(r.hour);
    await _save();
  }

  Widget _stepper(BuildContext context, String label, int value, String unit, int minV, int maxV, void Function(int) set, {int step = 1}) {
    final p = PaletteScope.of(context);
    void change(int d) {
      t.tap();
      set((value + d).clamp(minV, maxV));
      _save();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label)),
        IconButton(visualDensity: VisualDensity.compact, onPressed: value <= minV ? null : () => change(-step), icon: Icon(Icons.remove_circle_outline_rounded, color: p.soft)),
        GestureDetector(
          onTap: () => _editNumber(context, label, value, minV, maxV, set),
          child: Container(
            constraints: const BoxConstraints(minWidth: 84),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: BoxDecoration(color: p.panel2, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.line)),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: fmtNum(value), style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700)),
                TextSpan(text: ' $unit', style: TextStyle(color: p.soft, fontSize: 12)),
              ]),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        IconButton(visualDensity: VisualDensity.compact, onPressed: value >= maxV ? null : () => change(step), icon: Icon(Icons.add_circle_outline_rounded, color: p.soft)),
      ]),
    );
  }

  Future<void> _editNumber(BuildContext context, String label, int value, int minV, int maxV, void Function(int) set) async {
    final c = TextEditingController(text: '$value');
    final r = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true, textDirection: TextDirection.ltr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())), child: const Text('حفظ')),
        ],
      ),
    );
    if (r == null) return;
    set(r.clamp(minV, maxV));
    await _save();
  }

  Widget _themeTile(BuildContext context, Palette th, {required bool selected}) {
    final p = PaletteScope.of(context);
    return GestureDetector(
      onTap: () {
        t.tap();
        s.theme = th.id;
        _save();
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: th.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? p.accent : p.line, width: selected ? 2.5 : 1),
        ),
        child: Column(children: [
          SizedBox(
            height: 62,
            child: AnimatedGaugePreview(palette: th),
          ),
          const SizedBox(height: 4),
          Text(th.name, style: TextStyle(color: th.ink, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    try {
      final now = DateTime.now();
      final name = 'khutwa-backup-${dayKey(now)}.json';
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent(' ').convert(st.toJson(backup: true))));
      final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: 'application/json', dialogTitle: 'حفظ النسخة الاحتياطية');
      if (context.mounted && uri != null) toast(context, 'تم حفظ النسخة الاحتياطية');
    } catch (e) {
      if (context.mounted) toast(context, 'تعذّر الحفظ: $e');
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final files = await FilePicker.pickFiles(dialogTitle: 'اختر ملف النسخة الاحتياطية');
      if (files.isEmpty) return;
      final raw = utf8.decode(await files.first.readAsBytes());
      final msg = st.importBackup(raw);
      st.checkBadges();
      await st.save();
      await Notifier.scheduleDaily(st.s);
      if (context.mounted) toast(context, msg);
    } catch (e) {
      if (context.mounted) toast(context, e is FormatException ? e.message : 'تعذّر الاستيراد');
    }
  }
}

/// معاينة صغيرة لعدّاد الثيم.
class AnimatedGaugePreview extends StatelessWidget {
  final Palette palette;
  const AnimatedGaugePreview({super.key, required this.palette});
  @override
  Widget build(BuildContext context) => PaletteScope(
        p: palette,
        child: AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            painter: GaugePainter(
              frac: .62,
              spec: const GaugeSpec(max: 10, majors: 5, minors: 2, label: _noLabel),
              p: palette,
              needle: palette.accent,
              small: true,
            ),
          ),
        ),
      );
}

String _noLabel(double v) => '';

/// معايرة طول الخطوة: تمشي مسافة معروفة فيُحسب طول خطوتك.
class CalibrateScreen extends StatefulWidget {
  final Tracker t;
  const CalibrateScreen({super.key, required this.t});
  @override
  State<CalibrateScreen> createState() => _CalibrateScreenState();
}

class _CalibrateScreenState extends State<CalibrateScreen> {
  int? _base;
  int _meters = 100;

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, foregroundColor: p.ink, title: const Text('معايرة طول الخطوة')),
      body: ListenableBuilder(
        listenable: widget.t,
        builder: (context, _) {
          final st = widget.t.store;
          final steps = _base == null ? 0 : st.totalAll - _base!;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('الطريقة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 6),
                Text('1. اختر مسافة تعرف طولها بدقة، مثل ملعب أو مضمار (100 متر مثلاً).\n2. اضغط «ابدأ» وامشِ بخطوتك العادية والهاتف في جيبك.\n3. عند نهاية المسافة اضغط «انتهيت».',
                    style: TextStyle(color: p.soft, height: 1.7)),
              ]),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Row(children: [
                const Expanded(child: Text('المسافة')),
                IconButton(onPressed: _base != null || _meters <= 20 ? null : () => setState(() => _meters -= 10), icon: const Icon(Icons.remove_rounded)),
                Text('$_meters م', style: const TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w700, fontSize: 18)),
                IconButton(onPressed: _base != null || _meters >= 1000 ? null : () => setState(() => _meters += 10), icon: const Icon(Icons.add_rounded)),
              ]),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(fmtNum(steps), textDirection: TextDirection.ltr, style: TextStyle(fontFamily: digitFont, fontWeight: FontWeight.w900, fontSize: 72, color: p.ink)),
            ),
            Center(child: Text('خطوة', style: TextStyle(color: p.soft))),
            const SizedBox(height: 8),
            Center(child: Text('طول خطوتك الحالي: ${st.s.strideCm} سم', style: TextStyle(color: p.soft, fontSize: 13))),
            const SizedBox(height: 24),
            Center(
              child: EngineButton(
                on: _base != null,
                label: _base == null ? 'ابدأ' : 'انتهيت',
                sub: _base == null ? 'START' : 'DONE',
                onTap: () async {
                  widget.t.tap();
                  if (_base == null) {
                    setState(() => _base = st.totalAll);
                    return;
                  }
                  if (steps < 15) {
                    toast(context, 'الخطوات قليلة جداً. امشِ المسافة كاملة ثم اضغط «انتهيت».');
                    return;
                  }
                  final stride = (_meters * 100 / steps).round().clamp(30, 150);
                  st.s.strideCm = stride;
                  await st.save();
                  if (!context.mounted) return;
                  await showDialog(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('تمت المعايرة'),
                      content: Text('مشيت $_meters متر في $steps خطوة.\nطول خطوتك الآن $stride سم.'),
                      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
            if (_base != null)
              Center(child: TextButton(onPressed: () => setState(() => _base = null), child: const Text('إلغاء'))),
            const SizedBox(height: 12),
            Text('ملاحظة: بعض الهواتف تحدّث عدد الخطوات كل بضع ثوانٍ، فانتظر لحظة بعد التوقف قبل أن تضغط «انتهيت».',
                textAlign: TextAlign.center, style: TextStyle(color: p.soft, fontSize: 12)),
          ]);
        },
      ),
    );
  }
}
