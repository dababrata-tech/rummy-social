import 'package:flutter/material.dart';

class AppTheme {
  // Joker Red & Crisp White palette
  static const Color crimson = Color(0xFFC8102E);
  static const Color crimsonDark = Color(0xFF8B0A1F);
  static const Color crimsonDeep = Color(0xFF560513);
  static const Color ivory = Color(0xFFFFF8F6);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color blush = Color(0xFFFFECEA);
  static const Color ink = Color(0xFF1F1618);
  static const Color inkMuted = Color(0xFF6B5357);

  // Kept as semantic accents (gold for trophies/highlights, velvet table surface)
  static const Color gold = Color(0xFFD9A441);
  static const Color goldSoft = Color(0xFFF6DFA0);
  static const Color feltDark = crimsonDeep;
  static const Color feltGreen = crimsonDark;
  static const Color feltLight = crimson;
  static const Color cardSurface = pureWhite;
  static const Color danger = Color(0xFFD62828);
  static const Color success = Color(0xFF16A34A);
  static const Color textPrimary = ink;
  static const Color textMuted = inkMuted;

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: ivory,
      colorScheme: ColorScheme.fromSeed(
        seedColor: crimson,
        brightness: Brightness.light,
        primary: crimson,
        onPrimary: pureWhite,
        secondary: gold,
        surface: pureWhite,
        onSurface: ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: crimson,
        elevation: 0,
        centerTitle: true,
        foregroundColor: pureWhite,
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        elevation: 2,
        shadowColor: crimson.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: crimson.withValues(alpha: 0.18), width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        labelStyle: const TextStyle(color: inkMuted),
        hintStyle: TextStyle(color: inkMuted.withValues(alpha: 0.7)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: crimson.withValues(alpha: 0.25)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: crimson.withValues(alpha: 0.25)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: crimson, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: crimson,
          foregroundColor: pureWhite,
          elevation: 2,
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: crimson,
          side: const BorderSide(color: crimson, width: 1.4),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return crimson;
            return blush;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return pureWhite;
            return crimsonDark;
          }),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: pureWhite,
        elevation: 8,
        indicatorColor: crimson.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            color: sel ? crimson : inkMuted,
          );
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: crimsonDark,
        contentTextStyle: TextStyle(color: pureWhite, fontWeight: FontWeight.w600),
      ),
    );
  }

  static ThemeData get darkTheme => lightTheme;
}
