import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Shared CivicPulse light/dark doodle wallpaper backdrop for auth and main shell.
class CivicWallpaperBackground extends StatelessWidget {
  const CivicWallpaperBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgAsset =
        isDark ? 'assets/images/bg_dark.jpg' : 'assets/images/bg_light.jpg';
    final baseColor = isDark
        ? CivicPulseTheme.darkWallpaperBase
        : CivicPulseTheme.lightWallpaperBase;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: baseColor),
        Opacity(
          opacity: isDark ? 0.92 : 0.9,
          child: Image.asset(
            bgAsset,
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        child,
      ],
    );
  }
}
