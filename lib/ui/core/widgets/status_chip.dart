import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// High-contrast Material 3 tonal pill badge for report status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final palette =
        Theme.of(context).extension<CivicStatusColors>() ??
        CivicStatusColors.light;

    final (Color fg, Color bg, IconData icon) = switch (status) {
      'Resolved' => (
        palette.resolved,
        palette.resolvedContainer,
        Icons.check_circle_rounded,
      ),
      'In Progress' => (
        palette.inProgress,
        palette.inProgressContainer,
        Icons.engineering_rounded,
      ),
      _ => (
        palette.submitted,
        palette.submittedContainer,
        Icons.schedule_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            status,
            style: TextStyle(
              color: fg,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
