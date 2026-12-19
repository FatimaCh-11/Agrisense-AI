import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class AppTheme {
  static const forest = Color(0xFF1E6548);
  static const darkForest = Color(0xFF164B36);
  static const wheat = Color(0xFFE9B95E);
  static const ink = Color(0xFF183129);
  static const mist = Color(0xFFF5F2E9);

  static ThemeData light({bool urdu = false}) {
    final scheme =
        ColorScheme.fromSeed(seedColor: forest, brightness: Brightness.light)
            .copyWith(
      primary: forest,
      secondary: wheat,
      surface: Colors.white,
      onSurface: ink,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: urdu
          ? GoogleFonts.notoNastaliqUrduTextTheme()
              .apply(bodyColor: ink, displayColor: ink)
          : GoogleFonts.interTextTheme()
              .apply(bodyColor: ink, displayColor: ink),
      scaffoldBackgroundColor: mist,
      appBarTheme: const AppBarTheme(
          backgroundColor: darkForest,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          centerTitle: false),
      cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF9EADA6), width: 1.2)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF9EADA6), width: 1.2)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: forest, width: 2)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.2)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFB3261E), width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: forest.withValues(alpha: .12),
        labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }

  static ThemeData dark() => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: forest, brightness: Brightness.dark),
      );
}
