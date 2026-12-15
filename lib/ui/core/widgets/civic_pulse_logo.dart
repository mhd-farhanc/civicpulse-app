import 'package:material_ui/material_ui.dart';

/// Theme-reactive circular CivicPulse emblem switching between light and dark logos.
class CivicPulseLogo extends StatelessWidget {
  const CivicPulseLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final asset = isDark
        ? 'assets/images/logo_dark.jpg'
        : 'assets/images/logo_light.jpg';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
      child: ClipOval(
        child: Transform.scale(
          scale: 1.24,
          child: Image.asset(
            asset,
            width: size,
            height: size,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
