import 'package:material_ui/material_ui.dart';

import '../theme.dart';

enum FeedbackTone { error, success, info, warning }

/// Material 3 tonal status banner with theme-aware dark/light contrast.
class FeedbackBanner extends StatelessWidget {
  const FeedbackBanner({
    super.key,
    required this.message,
    this.tone = FeedbackTone.info,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final FeedbackTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;

    final (Color bg, Color fg, IconData icon) = switch (tone) {
      FeedbackTone.error => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.error_outline_rounded,
      ),
      FeedbackTone.success => (
        statusColors.resolvedContainer,
        statusColors.resolved,
        Icons.check_circle_outline_rounded,
      ),
      FeedbackTone.warning => (
        statusColors.submittedContainer,
        statusColors.submitted,
        Icons.warning_amber_rounded,
      ),
      FeedbackTone.info => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        Icons.info_outline_rounded,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
