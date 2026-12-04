import 'package:flutter/material.dart';

/// Semantic status and brand colors shared across AbidDesk light and dark themes.
@immutable
class AbidThemeColors extends ThemeExtension<AbidThemeColors> {
  const AbidThemeColors({
    required this.navyBrand,
    required this.electricBlue,
    required this.tealAccent,
    required this.statusAlive,
    required this.statusBroken,
    required this.statusWarning,
    required this.statusNeutral,
    required this.cardBorder,
    required this.subtleSurface,
  });

  final Color navyBrand;
  final Color electricBlue;
  final Color tealAccent;
  final Color statusAlive;
  final Color statusBroken;
  final Color statusWarning;
  final Color statusNeutral;
  final Color cardBorder;
  final Color subtleSurface;

  static const AbidThemeColors light = AbidThemeColors(
    navyBrand: Color(0xFF0F2744),
    electricBlue: Color(0xFF2B6CB0),
    tealAccent: Color(0xFF0D9488),
    statusAlive: Color(0xFF15803D),
    statusBroken: Color(0xFFDC2626),
    statusWarning: Color(0xFFD97706),
    statusNeutral: Color(0xFF64748B),
    cardBorder: Color(0xFFD8E1EC),
    subtleSurface: Color(0xFFEEF2F7),
  );

  static const AbidThemeColors dark = AbidThemeColors(
    navyBrand: Color(0xFF163256),
    electricBlue: Color(0xFF5B9BFF),
    tealAccent: Color(0xFF2DD4BF),
    statusAlive: Color(0xFF22C55E),
    statusBroken: Color(0xFFF87171),
    statusWarning: Color(0xFFFBBF24),
    statusNeutral: Color(0xFF94A3B8),
    cardBorder: Color(0xFF273244),
    subtleSurface: Color(0xFF1E2633),
  );

  @override
  AbidThemeColors copyWith({
    Color? navyBrand,
    Color? electricBlue,
    Color? tealAccent,
    Color? statusAlive,
    Color? statusBroken,
    Color? statusWarning,
    Color? statusNeutral,
    Color? cardBorder,
    Color? subtleSurface,
  }) {
    return AbidThemeColors(
      navyBrand: navyBrand ?? this.navyBrand,
      electricBlue: electricBlue ?? this.electricBlue,
      tealAccent: tealAccent ?? this.tealAccent,
      statusAlive: statusAlive ?? this.statusAlive,
      statusBroken: statusBroken ?? this.statusBroken,
      statusWarning: statusWarning ?? this.statusWarning,
      statusNeutral: statusNeutral ?? this.statusNeutral,
      cardBorder: cardBorder ?? this.cardBorder,
      subtleSurface: subtleSurface ?? this.subtleSurface,
    );
  }

  @override
  AbidThemeColors lerp(ThemeExtension<AbidThemeColors>? other, double t) {
    if (other is! AbidThemeColors) return this;
    return AbidThemeColors(
      navyBrand: Color.lerp(navyBrand, other.navyBrand, t) ?? navyBrand,
      electricBlue: Color.lerp(electricBlue, other.electricBlue, t) ?? electricBlue,
      tealAccent: Color.lerp(tealAccent, other.tealAccent, t) ?? tealAccent,
      statusAlive: Color.lerp(statusAlive, other.statusAlive, t) ?? statusAlive,
      statusBroken: Color.lerp(statusBroken, other.statusBroken, t) ?? statusBroken,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t) ?? statusWarning,
      statusNeutral: Color.lerp(statusNeutral, other.statusNeutral, t) ?? statusNeutral,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t) ?? subtleSurface,
    );
  }
}

/// Convenience accessor for [AbidThemeColors] on [BuildContext].
extension AbidThemeColorsX on BuildContext {
  AbidThemeColors get abidColors =>
      Theme.of(this).extension<AbidThemeColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AbidThemeColors.dark
          : AbidThemeColors.light);
}

/// Material 3 light and dark theme definitions for AbidDesk.
abstract final class AppTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF0F2744),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFDCE7F7),
      onPrimaryContainer: Color(0xFF0B1E36),
      secondary: Color(0xFF2B6CB0),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFE0ECFC),
      onSecondaryContainer: Color(0xFF102A4E),
      tertiary: Color(0xFF0D9488),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFCCFBF1),
      onTertiaryContainer: Color(0xFF042F2E),
      error: Color(0xFFDC2626),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF7F1D1D),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF0F172A),
      onSurfaceVariant: Color(0xFF475569),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF8FAFC),
      surfaceContainer: Color(0xFFF1F5F9),
      surfaceContainerHigh: Color(0xFFE7EDF5),
      surfaceContainerHighest: Color(0xFFDCE4EE),
      outline: Color(0xFFCBD5E1),
      outlineVariant: Color(0xFFD8E1EC),
      shadow: Color(0x140F172A),
      scrim: Color(0x660F172A),
      inverseSurface: Color(0xFF1E293B),
      onInverseSurface: Color(0xFFF8FAFC),
      inversePrimary: Color(0xFF60A5FA),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: const Color(0xFFF4F6FA),
      extensions: const [AbidThemeColors.light],
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF5B9BFF),
      onPrimary: Color(0xFF071A33),
      primaryContainer: Color(0xFF153054),
      onPrimaryContainer: Color(0xFFD8E8FF),
      secondary: Color(0xFF7FAEF7),
      onSecondary: Color(0xFF091D3A),
      secondaryContainer: Color(0xFF1C3559),
      onSecondaryContainer: Color(0xFFD7E6FD),
      tertiary: Color(0xFF2DD4BF),
      onTertiary: Color(0xFF042F2E),
      tertiaryContainer: Color(0xFF0E3E3A),
      onTertiaryContainer: Color(0xFFCCFBF1),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      errorContainer: Color(0xFF5C1919),
      onErrorContainer: Color(0xFFFEE2E2),
      surface: Color(0xFF171E28),
      onSurface: Color(0xFFF1F5F9),
      onSurfaceVariant: Color(0xFF94A3B8),
      surfaceContainerLowest: Color(0xFF11161E),
      surfaceContainerLow: Color(0xFF151C25),
      surfaceContainer: Color(0xFF1B2330),
      surfaceContainerHigh: Color(0xFF222B3B),
      surfaceContainerHighest: Color(0xFF293446),
      outline: Color(0xFF334155),
      outlineVariant: Color(0xFF273244),
      shadow: Color(0x40000000),
      scrim: Color(0x88000000),
      inverseSurface: Color(0xFFE2E8F0),
      onInverseSurface: Color(0xFF0F172A),
      inversePrimary: Color(0xFF1E40AF),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: const Color(0xFF11161E),
      extensions: const [AbidThemeColors.dark],
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required List<ThemeExtension<dynamic>> extensions,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final borderColor = colorScheme.outlineVariant;
    final baseTextTheme = isDark
        ? Typography.material2021().white
        : Typography.material2021().black;

    final textTheme = baseTextTheme.copyWith(
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: colorScheme.onSurface,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colorScheme.onSurface,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurface,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      extensions: extensions,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: isDark ? const Color(0xFF141B24) : Colors.white,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 19),
        shape: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF141B24) : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: colorScheme.onPrimaryContainer, size: 22);
          }
          return IconThemeData(color: colorScheme.onSurfaceVariant, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            );
          }
          return TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: colorScheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colorScheme.error, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

