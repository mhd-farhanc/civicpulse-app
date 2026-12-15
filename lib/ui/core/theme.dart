import 'package:material_ui/material_ui.dart';

/// Semantic status colors aligned with CivicPulse light & dark wallpapers.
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
    submitted: Color(0xFF9A5B13),
    submittedContainer: Color(0xFFFDF0DA),
    inProgress: Color(0xFF0F766E),
    inProgressContainer: Color(0xFFDDF3F0),
    resolved: Color(0xFF156E3F),
    resolvedContainer: Color(0xFFE0F3E7),
  );

  static const dark = CivicStatusColors(
    submitted: Color(0xFFFBBF24),
    submittedContainer: Color(0xFF3A2B0D),
    inProgress: Color(0xFF2DD4BF),
    inProgressContainer: Color(0xFF123836),
    resolved: Color(0xFF4ADE80),
    resolvedContainer: Color(0xFF103421),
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

/// CivicPulse Material 3 theme harmonized with the light cream and dark slate backgrounds.
class CivicPulseTheme {
  static const Color lightWallpaperBase = Color(0xFFF1EBDF);
  static const Color lightSurface = Color(0xFFFAF7F1);
  static const Color lightCard = Color(0xF0FCF9F3);
  static const Color lightBorder = Color(0xFFDDD5C5);
  static const Color lightTeal = Color(0xFF0F766E);
  static const Color lightNavy = Color(0xFF1B2B34);

  static const Color darkWallpaperBase = Color(0xFF13171A);
  static const Color darkSurface = Color(0xFF181D21);
  static const Color darkCard = Color(0xED1B2126);
  static const Color darkBorder = Color(0xFF2D363D);
  static const Color darkTeal = Color(0xFF2DD4BF);

  static ColorScheme _lightScheme() {
    return ColorScheme.fromSeed(
      seedColor: lightTeal,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      brightness: Brightness.light,
      primary: lightTeal,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFCBEBE6),
      onPrimaryContainer: const Color(0xFF08423D),
      secondary: lightNavy,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE6DFD1),
      onSecondaryContainer: const Color(0xFF212A2E),
      surface: lightSurface,
      onSurface: const Color(0xFF1C2428),
      surfaceContainerLowest: const Color(0xFFFDFBF7),
      surfaceContainerLow: const Color(0xFFF7F2E8),
      surfaceContainer: const Color(0xFFEFE9DC),
      surfaceContainerHigh: const Color(0xFFE7E0D1),
      surfaceContainerHighest: const Color(0xFFDFD7C6),
      onSurfaceVariant: const Color(0xFF535C60),
      outline: const Color(0xFF8C8577),
      outlineVariant: lightBorder,
    );
  }

  static ColorScheme _darkScheme() {
    return ColorScheme.fromSeed(
      seedColor: darkTeal,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      brightness: Brightness.dark,
      primary: darkTeal,
      onPrimary: const Color(0xFF042F2E),
      primaryContainer: const Color(0xFF134E4A),
      onPrimaryContainer: const Color(0xFFCCFBF1),
      secondary: const Color(0xFF94A3B8),
      onSecondary: const Color(0xFF0F172A),
      secondaryContainer: const Color(0xFF232B31),
      onSecondaryContainer: const Color(0xFFE2E8EC),
      surface: darkSurface,
      onSurface: const Color(0xFFF1F5F7),
      surfaceContainerLowest: const Color(0xFF0F1316),
      surfaceContainerLow: const Color(0xFF1B2126),
      surfaceContainer: const Color(0xFF21282D),
      surfaceContainerHigh: const Color(0xFF273036),
      surfaceContainerHighest: const Color(0xFF303A42),
      onSurfaceVariant: const Color(0xFFA9B4BC),
      outline: const Color(0xFF69757D),
      outlineVariant: darkBorder,
    );
  }

  static ThemeData buildLight(ColorScheme? dynamicScheme) {
    final scheme = dynamicScheme ?? _lightScheme();
    return _baseTheme(scheme, CivicStatusColors.light);
  }

  static ThemeData buildDark(ColorScheme? dynamicScheme) {
    final scheme = dynamicScheme ?? _darkScheme();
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
    final headingColor = isDark ? scheme.onSurface : lightNavy;
    final textTheme = baseText.copyWith(
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: headingColor,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: headingColor,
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
      scaffoldBackgroundColor: Colors.transparent,
      extensions: [statusColors],
      appBarTheme: AppBarTheme(
        backgroundColor: (isDark ? darkWallpaperBase : lightWallpaperBase)
            .withValues(alpha: 0.88),
        foregroundColor: headingColor,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: headingColor,
          fontSize: 23,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? darkCard : lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isDark ? darkBorder : lightBorder,
            width: 1.2,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: (isDark ? const Color(0xFF181E22) : const Color(0xFFFAF6EE))
            .withValues(alpha: 0.96),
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
              color: isDark ? scheme.primary : scheme.onPrimaryContainer,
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
          backgroundColor: (isDark ? darkCard : lightCard).withValues(
            alpha: 0.85,
          ),
          side: BorderSide(
            color: isDark
                ? scheme.outline
                : lightNavy.withValues(alpha: 0.35),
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
            ? const Color(0xFF22292E)
            : const Color(0xFFF3EEE3),
        labelStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500),
        hintStyle: const TextStyle(fontSize: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: isDark ? darkBorder : lightBorder,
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
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? const Color(0xFF22292E) : const Color(0xFFECE6D8),
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: isDark ? darkBorder : lightBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: isDark ? const Color(0xFF1A2024) : const Color(0xFFFAF7F1),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
