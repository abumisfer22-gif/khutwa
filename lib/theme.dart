import 'package:material_ui/material_ui.dart';

/// ألوان كل ثيم: أسود لوحة القيادة، فضي نهاري، كربوني رياضي.
class Palette {
  final String id, name;
  final Brightness brightness;
  final Color bg, bg2, panel, panel2, ink, soft, line, accent, digital, rimTop, rimBottom, face1, face2, tick;
  const Palette({
    required this.id,
    required this.name,
    required this.brightness,
    required this.bg,
    required this.bg2,
    required this.panel,
    required this.panel2,
    required this.ink,
    required this.soft,
    required this.line,
    required this.accent,
    required this.digital,
    required this.rimTop,
    required this.rimBottom,
    required this.face1,
    required this.face2,
    required this.tick,
  });

  static const dashboard = Palette(
    id: 'dashboard',
    name: 'أسود',
    brightness: Brightness.dark,
    bg: Color(0xFF0C0D10),
    bg2: Color(0xFF1D2027),
    panel: Color(0xFF16181D),
    panel2: Color(0xFF1E2128),
    ink: Color(0xFFF4F5F7),
    soft: Color(0xFF8B909C),
    line: Color(0xFF2A2E37),
    accent: Color(0xFFFF3B30),
    digital: Color(0xFF5AD1FF),
    rimTop: Color(0xFF5A606C),
    rimBottom: Color(0xFF3C414B),
    face1: Color(0xFF20242C),
    face2: Color(0xFF07080A),
    tick: Color(0xFFD9DCE2),
  );

  static const silver = Palette(
    id: 'silver',
    name: 'فضي',
    brightness: Brightness.light,
    bg: Color(0xFFE9EBEE),
    bg2: Color(0xFFFFFFFF),
    panel: Color(0xFFFFFFFF),
    panel2: Color(0xFFF1F2F4),
    ink: Color(0xFF15171B),
    soft: Color(0xFF5F6570),
    line: Color(0xFFD4D7DC),
    accent: Color(0xFFE0251B),
    digital: Color(0xFF0A6FD6),
    rimTop: Color(0xFFFFFFFF),
    rimBottom: Color(0xFF9AA0AA),
    face1: Color(0xFFFFFFFF),
    face2: Color(0xFFD9DCE1),
    tick: Color(0xFF2A2D33),
  );

  static const carbon = Palette(
    id: 'carbon',
    name: 'كربوني',
    brightness: Brightness.dark,
    bg: Color(0xFF101214),
    bg2: Color(0xFF1A1E22),
    panel: Color(0xFF171A1D),
    panel2: Color(0xFF20252A),
    ink: Color(0xFFEFF3F5),
    soft: Color(0xFF85919B),
    line: Color(0xFF2A3036),
    accent: Color(0xFF00C2FF),
    digital: Color(0xFFB6FF3B),
    rimTop: Color(0xFF3A4148),
    rimBottom: Color(0xFF15181B),
    face1: Color(0xFF1C2126),
    face2: Color(0xFF0A0C0E),
    tick: Color(0xFFCFD8DE),
  );

  static const all = [dashboard, silver, carbon];
  static Palette byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => dashboard);

  /// لون حسب السرعة (كم/س): هادئ، سريع، جري.
  Color speedColor(double kmh) {
    if (kmh < 4.5) return digital;
    if (kmh < 7) return const Color(0xFFFF8A1F);
    return const Color(0xFFFF2D2D);
  }

  ThemeData theme() {
    final base = ThemeData(
      brightness: brightness,
      fontFamily: 'Cairo',
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: brightness, primary: accent, surface: panel),
      useMaterial3: true,
    );
    return base.copyWith(
      dividerColor: line,
      cardColor: panel,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink, fontFamily: 'Cairo'),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : soft),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent : panel2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: line)),
        labelStyle: TextStyle(color: soft),
      ),
      snackBarTheme: SnackBarThemeData(backgroundColor: panel2, contentTextStyle: TextStyle(color: ink, fontFamily: 'Cairo')),
    );
  }
}

/// يتيح لأي ودجت الوصول إلى الثيم الحالي.
class PaletteScope extends InheritedWidget {
  final Palette p;
  const PaletteScope({super.key, required this.p, required super.child});
  static Palette of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<PaletteScope>()!.p;
  @override
  bool updateShouldNotify(PaletteScope old) => old.p.id != p.id;
}

const digitFont = 'Orbitron';
