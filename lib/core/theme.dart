import 'package:material_ui/material_ui.dart';

/// WINGABOX brand (logo colours: navy #08024A for trust, bright blue #0A77F8 for money and action):
/// the same tokens as the web frontend (frontend/src/styles.css). Text on navy and on bright blue is white.
class Kz {
  static const brand50 = Color(0xFFF3F6F8);
  static const brand100 = Color(0xFFE6ECF0);
  static const brand200 = Color(0xFFD4DFE7);
  static const brand300 = Color(0xFFC5D0F0);
  static const brand400 = Color(0xFF5F7D92);
  static const brand500 = Color(0xFF1A2FB8);
  static const blue = Color(0xFF08024A); // brand-600
  static const blue700 = Color(0xFF06023A);
  static const blueDeep = Color(0xFF05012E); // brand-800 = ink
  static const brand900 = Color(0xFF0E1A22);
  static const blueNight = Color(0xFF081219); // brand-950
  static const sun100 = Color(0xFFE6F1FF);
  static const sun200 = Color(0xFF9CC8FF);
  static const yellow = Color(0xFF0A77F8); // sun-300
  static const sun400 = Color(0xFF0A5BC4);
  static const sun500 = Color(0xFF0B4A9E); // blue deep: text on blue light
  static const ink = Color(0xFF14212B);
  static const body = Color(0xFF4A5865);
  static const muted = Color(0xFF6B7A88);
  static const ok = Color(0xFF1F8A4C);
  static const okSoft = Color(0xFFE6F4EC);
  static const bad = Color(0xFFC0362C);
  static const badSoft = Color(0xFFFCEBEA);
  static const warn = Color(0xFFB7791F);
  static const warnSoft = Color(0xFFFFF4DC);
  static const paper = brand50;
  static const tint = brand100;
  static const line = brand200;
  static const haze = brand300;
  static const sunSoft = sun100;

  static const logo = 'assets/images/logo.png';

  /// Header gradient used by the backend's branded emails (150deg navy).
  static const headerGradient = LinearGradient(
    begin: Alignment(-.5, -1),
    end: Alignment(.5, 1),
    colors: [blueNight, blueDeep, blue],
    stops: [0, .45, 1],
  );

  /// The web `.kz-edge` bar along the top of feature cards.
  static const edgeGradient = LinearGradient(colors: [blueDeep, blue, yellow], stops: [0, .45, 1]);

  static const _font = 'Inter';

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      primary: blue,
      onPrimary: Colors.white,
      secondary: yellow,
      onSecondary: blueDeep,
      surface: Colors.white,
      onSurface: ink,
      error: bad,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: line),
    );
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    return ThemeData(
      useMaterial3: true,
      fontFamily: _font,
      colorScheme: scheme,
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: _font, fontWeight: FontWeight.w900, fontSize: 20, color: Colors.white),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w900, color: ink, fontSize: 26, height: 1.15),
        titleLarge: TextStyle(fontWeight: FontWeight.w900, color: ink, fontSize: 19),
        titleMedium: TextStyle(fontWeight: FontWeight.w800, color: ink),
        bodyLarge: TextStyle(color: body),
        bodyMedium: TextStyle(color: body, height: 1.4),
        bodySmall: TextStyle(color: muted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: blue, width: 2)),
        errorBorder: border.copyWith(borderSide: const BorderSide(color: bad)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: const TextStyle(color: brand300),
        labelStyle: const TextStyle(color: muted, fontWeight: FontWeight.w700),
        floatingLabelStyle: const TextStyle(color: blue, fontWeight: FontWeight.w800),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: blue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: blue.withValues(alpha: .45),
          disabledForegroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: rounded,
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: blue700,
          backgroundColor: Colors.white,
          minimumSize: const Size(64, 46),
          side: const BorderSide(color: line),
          shape: rounded,
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: blue,
          textStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w800),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shadowColor: blueDeep.withValues(alpha: .06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: line),
        ),
      ),
      chipTheme: const ChipThemeData(
        side: BorderSide.none,
        labelStyle: TextStyle(fontFamily: _font, fontWeight: FontWeight.w800),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: sun100,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: _font,
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w900 : FontWeight.w700,
            color: s.contains(WidgetState.selected) ? ink : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? blueDeep : muted)),
      ),
      dividerTheme: const DividerThemeData(color: line, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: blue),
      sliderTheme: const SliderThemeData(activeTrackColor: blue, thumbColor: blue, inactiveTrackColor: brand200),
      checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))),
    );
  }

  /// `.btn-sun`: bright-blue action button with white text.
  static ButtonStyle sunButton() => FilledButton.styleFrom(
    backgroundColor: yellow,
    foregroundColor: Colors.white,
    disabledBackgroundColor: yellow.withValues(alpha: .5),
    disabledForegroundColor: Colors.white.withValues(alpha: .7),
  );

  /// `.btn-ghost` with red text (sign out).
  static ButtonStyle dangerGhost() => OutlinedButton.styleFrom(foregroundColor: bad);
}
