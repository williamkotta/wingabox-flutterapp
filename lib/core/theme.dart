import 'package:material_ui/material_ui.dart';

/// Kuza Capital brand (kuzacapital.co.tz) — same tokens as the web frontend.
class Kz {
  static const blue = Color(0xFF1E3488);
  static const blueDeep = Color(0xFF14235F);
  static const blueNight = Color(0xFF0C1436);
  static const haze = Color(0xFFA0ABD2);
  static const sunSoft = Color(0xFFFFF8D1);

  static const logo = 'assets/images/logo.png';

  /// Header gradient used by the backend's branded emails (150deg navy).
  static const headerGradient = LinearGradient(
    begin: Alignment(-.5, -1),
    end: Alignment(.5, 1),
    colors: [blueNight, blueDeep, blue],
    stops: [0, .45, 1],
  );
  static const yellow = Color(0xFFFFE03A);
  static const paper = Color(0xFFF4F6FD);
  static const tint = Color(0xFFE6EBFA);
  static const line = Color(0xFFD5DCF1);
  static const body = Color(0xFF3A456F);
  static const muted = Color(0xFF5D688F);
  static const ok = Color(0xFF0B7A55);
  static const bad = Color(0xFFC53A22);

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      primary: blue,
      onPrimary: Colors.white,
      secondary: yellow,
      onSecondary: blueDeep,
      surface: Colors.white,
      error: bad,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: line),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Nunito',
      colorScheme: scheme,
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 20, color: Colors.white),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w900, color: blueDeep),
        titleLarge: TextStyle(fontWeight: FontWeight.w900, color: blueDeep),
        titleMedium: TextStyle(fontWeight: FontWeight.w800, color: blueDeep),
        bodyMedium: TextStyle(color: body),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: blue, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: const TextStyle(color: muted, fontWeight: FontWeight.w700),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: blue,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: blue,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
      ),
    );
  }

  static ButtonStyle sunButton() => FilledButton.styleFrom(backgroundColor: yellow, foregroundColor: blueDeep);
}
