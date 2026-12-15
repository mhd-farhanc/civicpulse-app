import 'package:material_ui/material_ui.dart';

/// Semantic status colors aligned with the CivicPulse website and Material 3.
@immutable
class CivicStatusColors extends ThemeExtension<CivicStatusColors> {
  const CivicStatusColors({
    required this.submitted,
    required this.submittedContainer,
    required this.inProgress,
    required this.inProgressContainer,
    required this.resolved,
    required this.resolvedContainer,
  });

  final Color submitted;
  final Color submittedContainer;
  final Color inProgress;
  final Color inProgressContainer;
  final Color resolved;
  final Color resolvedContainer;

  static const light = CivicStatusColors(
    submitted: Color(0xFF9A6518),
    submittedContainer: Color(0xFFFFF4E0),
    inProgress: Color(0xFF17766B),
    inProgressContainer: Color(0xFFE3F4F1),
    resolved: Color(0xFF146C40),
    resolvedContainer: Color(0xFFE6F5EC),
  );

  static const dark = CivicStatusColors(
    submitted: Color(0xFFF6C270),
    submittedContainer: Color(0xFF442E07),
    inProgress: Color(0xFF66D1C3),
    inProgressContainer: Color(0xFF0E3D38),
    resolved: Color(0xFF7AD3A1),
    resolvedContainer: Color(0xFF0E3922),
  );

  @override
  CivicStatusColors copyWith({
    Color? submitted,
    Color? submittedContainer,
    Color? inProgress,
    Color? inProgressContainer,
    Color? resolved,
    Color? resolvedContainer,
  }) {
    return CivicStatusColors(
      submitted: submitted ?? this.submitted,
      submittedContainer: submittedContainer ?? this.submittedContainer,
      inProgress: inProgress ?? this.inProgress,
      inProgressContainer: inProgressContainer ?? this.inProgressContainer,
      resolved: resolved ?? this.resolved,
      resolvedContainer: resolvedContainer ?? this.resolvedContainer,
    );
  }

  @override
  CivicStatusColors lerp(ThemeExtension<CivicStatusColors>? other, double t) {
    if (other is! CivicStatusColors) return this;
    return CivicStatusColors(
      submitted: Color.lerp(submitted, other.submitted, t)!,
      submittedContainer:
          Color.lerp(submittedContainer, other.submittedContainer, t)!,
      inProgress: Color.lerp(inProgress, other.inProgress, t)!,
      inProgressContainer:
          Color.lerp(inProgressContainer, other.inProgressContainer, t)!,
      resolved: Color.lerp(resolved, other.resolved, t)!,
      resolvedContainer:
          Color.lerp(resolvedContainer, other.resolvedContainer, t)!,
    );
  }
}

/// CivicPulse Material 3 theme tuned for high contrast and senior-friendly legibility.
class CivicPulseTheme {
  static const Color websiteTeal = Color(0xFF1E877B);
  static const Color websiteNavy = Color(0xFF152C3E);
  static const Color websiteCanvas = Color(0xFFF4F7F7);
  static const Color websiteBorder = Color(0xFFD5E0DF);

  static ThemeData buildLight(ColorScheme? dynamicScheme) {
    final scheme =
        dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: websiteTeal,
          primary: websiteTeal,
          secondary: websiteNavy,
          brightness: Brightness.light,
        );
    return _baseTheme(scheme, CivicStatusColors.light);
  }

  static ThemeData buildDark(ColorScheme? dynamicScheme) {
    final scheme =
        dynamicScheme ??
        ColorScheme.fromSeed(
          seedColor: websiteTeal,
          brightness: Brightness.dark,
        );
    return _baseTheme(scheme, CivicStatusColors.dark);
  }

  static ThemeData _baseTheme(
    ColorScheme scheme,
    CivicStatusColors statusColors,
  ) {
    final isDark = scheme.brightness == Brightness.dark;
    final baseText = isDark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final textTheme = baseText.copyWith(
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: isDark ? scheme.onSurface : websiteNavy,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: isDark ? scheme.onSurface : websiteNavy,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(fontSize: 17, height: 1.5),
      bodyMedium: baseText.bodyMedium?.copyWith(fontSize: 15.5, height: 1.5),
      bodySmall: baseText.bodySmall?.copyWith(fontSize: 14, height: 1.45),
      labelLarge: baseText.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: baseText.labelMedium?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: isDark ? scheme.surface : websiteCanvas,
      extensions: [statusColors],
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? scheme.surface : websiteCanvas,
        foregroundColor: isDark ? scheme.onSurface : websiteNavy,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? scheme.onSurface : websiteNavy,
          fontSize: 23,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? scheme.surfaceContainerLow : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isDark
                ? scheme.outlineVariant.withValues(alpha: 0.45)
                : websiteBorder,
            width: 1.2,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: isDark ? scheme.surfaceContainer : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: scheme.onPrimaryContainer, size: 26);
          }
          return IconThemeData(color: scheme.onSurfaceVariant, size: 26);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            );
          }
          return TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: const StadiumBorder(),
          side: BorderSide(
            color: isDark
                ? scheme.outline
                : websiteNavy.withValues(alpha: 0.35),
            width: 1.4,
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? scheme.surfaceContainerHigh
            : const Color(0xFFEEF3F3),
        labelStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500),
        hintStyle: const TextStyle(fontSize: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: isDark
                ? scheme.outlineVariant.withValues(alpha: 0.5)
                : websiteBorder,
            width: 1.3,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 2.2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: isDark ? scheme.surfaceContainerLow : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
