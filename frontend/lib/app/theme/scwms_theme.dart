import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Exact design tokens from `DESIGN.md` — SCWMS Enterprise Design System.
class ScwmsColors {
  const ScwmsColors._();

  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color primaryTint = Color(0xFFDBEAFE);

  static const Color sidebar = Color(0xFF0F172A);
  static const Color sidebarActive = Color(0xFF1E293B);
  static const Color sidebarText = Color(0xFFCBD5E1);
  static const Color sidebarMuted = Color(0xFF64748B);
  static const Color sidebarSection = Color(0xFF64748B);

  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color tableHeader = Color(0xFFF8FAFC);
  static const Color rowHover = Color(0xFFF8FAFC);

  // Semantic accents
  static const Color success = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successFg = Color(0xFF166534);

  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningFg = Color(0xFF92400E);

  static const Color error = Color(0xFFDC2626);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color errorFg = Color(0xFF991B1B);

  static const Color info = Color(0xFF0284C7);
  static const Color infoBg = Color(0xFFE0F2FE);
  static const Color infoFg = Color(0xFF075985);

  static const Color purpleBg = Color(0xFFF3E8FF);
  static const Color purpleFg = Color(0xFF6B21A8);

  static const Color indigoBg = Color(0xFFE0E7FF);
  static const Color indigoFg = Color(0xFF3730A3);

  static const Color neutralBg = Color(0xFFF1F5F9);
  static const Color neutralFg = Color(0xFF334155);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E293B) : surface;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF334155) : border;

  static Color textPrimaryOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFF8FAFC) : textPrimary;

  static Color textSecondaryOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF94A3B8) : textSecondary;

  static Color tableHeaderOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F172A) : tableHeader;

  static Color backgroundOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F172A) : background;

  /// Theme-aware semantic error text token ensuring WCAG AA/AAA contrast
  /// on both light surfaces (`#FFFFFF`) and dark surfaces (`#1E293B`).
  static Color errorTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFFCA5A5) : errorFg;
}

class ScwmsTheme {
  const ScwmsTheme._();

  static ThemeData light() {
    final baseTextTheme = GoogleFonts.interTextTheme();
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: ScwmsColors.background,
      colorScheme: const ColorScheme.light(
        primary: ScwmsColors.primary,
        onPrimary: Colors.white,
        surface: ScwmsColors.surface,
        onSurface: ScwmsColors.textPrimary,
        error: ScwmsColors.error,
        onError: Colors.white,
        outline: ScwmsColors.border,
      ),
      textTheme: baseTextTheme.copyWith(
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: ScwmsColors.textPrimary,
          letterSpacing: -0.4,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: ScwmsColors.textPrimary,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ScwmsColors.textPrimary,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: ScwmsColors.textPrimary,
        ),
        bodySmall: baseTextTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: ScwmsColors.textSecondary,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: ScwmsColors.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardTheme(
        color: ScwmsColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ScwmsColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ScwmsColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: const TextStyle(
          color: ScwmsColors.textSecondary,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ScwmsColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ScwmsColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ScwmsColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: ScwmsColors.error),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ScwmsColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ScwmsColors.textPrimary,
          side: const BorderSide(color: ScwmsColors.border),
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final baseTextTheme = GoogleFonts.interTextTheme(
      ThemeData.dark().textTheme,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0B1120),
      colorScheme: const ColorScheme.dark(
        primary: ScwmsColors.primary,
        onPrimary: Colors.white,
        surface: Color(0xFF1E293B),
        onSurface: Color(0xFFF8FAFC),
        error: ScwmsColors.error,
        onError: Colors.white,
        outline: Color(0xFF334155),
      ),
      textTheme: baseTextTheme,
      dividerTheme: const DividerThemeData(
        color: Color(0xFF334155),
        thickness: 1,
        space: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ScwmsColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}
