import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../data/models/report_receipt.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/widgets/feedback_banner.dart';
import 'report_view_model.dart';

/// Google Lens / Pixel Camera-inspired Citizen Pothole Reporting screen.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.viewModel,
    required this.onTrackReceipt,
    required this.onOpenSettings,
  });

  final ReportViewModel viewModel;
  final void Function(ReportReceipt receipt) onTrackReceipt;
  final VoidCallback onOpenSettings;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(widget.viewModel.handleLifecycleChange(true));
    } else if (state == AppLifecycleState.resumed) {
      unawaited(widget.viewModel.handleLifecycleChange(false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                children: [
                  _ReportStepGuide(vm: vm),
                  const SizedBox(height: 12),
                  _ViewfinderCard(vm: vm),
                  const SizedBox(height: 14),
                  _VerificationCard(vm: vm),
                  if (vm.actionError != null) ...[
                    const SizedBox(height: 12),
                    FeedbackBanner(
                      message: vm.actionError!,
                      tone: FeedbackTone.error,
                      actionLabel: vm.actionError!.contains('Server Settings')
                          ? 'Settings'
                          : vm.canUpload
                          ? 'Retry'
                          : null,
                      onAction: vm.actionError!.contains('Server Settings')
                          ? widget.onOpenSettings
                          : vm.canUpload
                          ? vm.uploadReport
                          : null,
                    ),
                  ],
                  if (vm.uploading) ...[
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  vm.uploadProgress > 0
                                      ? 'Uploading report (${(vm.uploadProgress * 100).round()}%)…'
                                      : 'Connecting securely…',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: vm.uploadProgress > 0
                                    ? vm.uploadProgress
                                    : null,
                                minHeight: 6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (vm.receipt != null) ...[
                    const SizedBox(height: 14),
                    _DigitalReceiptCard(
                      receipt: vm.receipt!,
                      onTrack: () => widget.onTrackReceipt(vm.receipt!),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _ActionRow(vm: vm),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Only photos taken right now with the camera are checked. Nothing is uploaded until a pothole and your location are confirmed.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ViewfinderCard extends StatelessWidget {
  const _ViewfinderCard({required this.vm});

  final ReportViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photo = vm.photo;
    final camera = vm.camera;

    Widget preview;
    if (photo != null) {
      preview = Image.file(photo, fit: BoxFit.cover);
    } else if (camera?.value.isInitialized == true) {
      preview = CameraPreview(camera!);
    } else {
      preview = Container(
        color: const Color(0xFF1A1C1E),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                vm.cameraError == null
                    ? Icons.photo_camera_outlined
                    : Icons.no_photography_outlined,
                size: 44,
                color: Colors.white70,
              ),
              const SizedBox(height: 10),
              Text(
                vm.cameraLoading
                    ? 'Starting camera…'
                    : vm.cameraError ?? 'Camera unavailable',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              if (!vm.cameraLoading && vm.cameraError != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: vm.initializeCamera,
                  child: const Text('Try camera again'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            preview,
            if (photo == null && camera?.value.isInitialized == true)
              IgnorePointer(
                child: CustomPaint(painter: _LensReticlePainter()),
              ),
            Positioned(
              left: 14,
              top: 14,
              right: 14,
              child: Row(
                children: [
                  _OverlayPill(
                    icon: photo == null
                        ? Icons.fiber_manual_record
                        : Icons.photo_outlined,
                    iconColor: photo == null
                        ? const Color(0xFF81C995)
                        : Colors.white,
                    label: photo == null ? 'Camera ready' : 'Photo taken',
                  ),
                  const SizedBox(width: 8),
                  _OverlayPill(
                    icon: vm.modelError != null
                        ? Icons.error_outline
                        : vm.modelLoading
                        ? Icons.hourglass_top_rounded
                        : Icons.verified_outlined,
                    iconColor: vm.modelError != null
                        ? const Color(0xFFF28B82)
                        : const Color(0xFF80CBC4),
                    label: vm.modelError != null
                        ? 'Check error'
                        : vm.modelLoading
                        ? 'Preparing…'
                        : 'Ready',
                  ),
                  const Spacer(),
                  if (photo == null && camera?.value.isInitialized == true)
                    Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Toggle flash',
                        onPressed: vm.cycleFlashMode,
                        icon: Icon(
                          switch (vm.flashMode) {
                            FlashMode.auto => Icons.flash_auto_rounded,
                            FlashMode.torch => Icons.flash_on_rounded,
                            _ => Icons.flash_off_rounded,
                          },
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (vm.processing)
              Container(
                color: Colors.black54,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          vm.detection == null
                              ? 'Checking your road photo…'
                              : 'Finding your exact location…',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OverlayPill extends StatelessWidget {
  const _OverlayPill({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _LensReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const margin = 28.0;
    const corner = 22.0;
    final left = margin;
    final top = margin + 22;
    final right = size.width - margin;
    final bottom = size.height - margin;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + corner)
        ..lineTo(left, top)
        ..lineTo(left + corner, top),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(right - corner, top)
        ..lineTo(right, top)
        ..lineTo(right, top + corner),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(left, bottom - corner)
        ..lineTo(left, bottom)
        ..lineTo(left + corner, bottom),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(right - corner, bottom)
        ..lineTo(right, bottom)
        ..lineTo(right, bottom - corner),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VerificationCard extends StatelessWidget {
  const _VerificationCard({required this.vm});

  final ReportViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;
    final detection = vm.detection;
    final position = vm.position;
    final accepted = detection?.accepted == true;

    final Color accentColor;
    final IconData icon;
    final String title;

    if (vm.modelError != null) {
      accentColor = scheme.error;
      icon = Icons.error_outline_rounded;
      title = 'Checker unavailable';
    } else if (vm.modelLoading) {
      accentColor = scheme.primary;
      icon = Icons.downloading_rounded;
      title = 'Getting ready…';
    } else if (detection == null) {
      accentColor = scheme.onSurface;
      icon = Icons.center_focus_strong_rounded;
      title = 'Point camera at the pothole';
    } else if (accepted) {
      accentColor = statusColors.resolved;
      icon = Icons.verified_rounded;
      title = 'Pothole confirmed — ready to send!';
    } else {
      accentColor = statusColors.submitted;
      icon = Icons.info_outline_rounded;
      title = 'Photo not clear enough';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accentColor, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (detection != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accepted
                          ? statusColors.resolvedContainer
                          : statusColors.submittedContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${(detection.confidence * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (detection != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: detection.confidence.clamp(0.0, 1.0),
                  minHeight: 7,
                  color: accentColor,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              vm.modelError ??
                  (detection == null
                      ? 'Tap "Take Road Photo" below. We check the photo on your phone before sending anything.'
                      : accepted
                      ? 'Match confidence: ${(detection.confidence * 100).toStringAsFixed(0)}% (minimum ${(detection.threshold * 100).toStringAsFixed(0)}% required).'
                      : 'Match confidence was ${(detection.confidence * 100).toStringAsFixed(0)}%. Tap "Retake Photo" and get a closer, clear shot of the road.'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (accepted && position != null) ...[
              const Divider(height: 22),
              Row(
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatCoordinates(position.latitude, position.longitude),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColors.resolvedContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '±${position.accuracy.toStringAsFixed(1)} m',
                      style: TextStyle(
                        color: statusColors.resolved,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DigitalReceiptCard extends StatelessWidget {
  const _DigitalReceiptCard({
    required this.receipt,
    required this.onTrack,
  });

  final ReportReceipt receipt;
  final VoidCallback onTrack;

  Future<void> _copy(BuildContext context, String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;

    return Card(
      color: statusColors.resolvedContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long_rounded, color: statusColors.resolved),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    receipt.uploadResult == 'already_uploaded'
                        ? 'Report already recorded'
                        : 'Report submitted successfully',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: statusColors.resolved,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _CopyField(
              label: 'Ticket number',
              value: receipt.reportId,
              onCopy: () => _copy(context, 'Ticket number', receipt.reportId),
            ),
            const SizedBox(height: 8),
            _CopyField(
              label: 'Private receipt code',
              value: receipt.citizenToken,
              onCopy: () =>
                  _copy(context, 'Private receipt code', receipt.citizenToken),
            ),
            const SizedBox(height: 10),
            Text(
              'Location: ${formatCoordinates(receipt.latitude, receipt.longitude)} (±${receipt.gpsAccuracy.toStringAsFixed(1)} m)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Keep this code private. Use it in the Track tab or at /check on the CivicPulse website to view status and the worker’s resolution photo.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: onTrack,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                icon: const Icon(Icons.fact_check_outlined, size: 22),
                label: const Text('Check Report Progress'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CopyField extends StatelessWidget {
  const _CopyField({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy $label',
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.vm});

  final ReportViewModel vm;

  @override
  Widget build(BuildContext context) {
    if (vm.photo == null) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: vm.canCapture ? vm.captureAndDetect : null,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 62)),
          icon: const Icon(Icons.camera_alt_rounded, size: 26),
          label: Text(
            vm.modelLoading
                ? 'Getting camera ready…'
                : 'Take Road Photo',
          ),
        ),
      );
    }

    if (vm.receipt != null) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: vm.retakePhoto,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 58)),
          icon: const Icon(Icons.add_a_photo_outlined, size: 24),
          label: const Text('Report Another Pothole'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.canUpload) ...[
          FilledButton.icon(
            onPressed: vm.uploadReport,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 62)),
            icon: const Icon(Icons.cloud_upload_rounded, size: 26),
            label: const Text('Send Report Now'),
          ),
          const SizedBox(height: 10),
        ],
        if (vm.detection?.accepted == true && vm.position == null) ...[
          FilledButton.tonalIcon(
            onPressed: vm.processing || vm.uploading ? null : vm.retryGps,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            icon: const Icon(Icons.my_location_rounded, size: 22),
            label: const Text('Retry Location'),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: vm.processing || vm.uploading ? null : vm.retakePhoto,
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
          icon: const Icon(Icons.refresh_rounded, size: 22),
          label: const Text('Retake Photo'),
        ),
      ],
    );
  }
}

class _ReportStepGuide extends StatelessWidget {
  const _ReportStepGuide({required this.vm});

  final ReportViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeStep = vm.receipt != null
        ? 3
        : vm.canUpload
        ? 2
        : vm.photo != null
        ? 1
        : 0;

    const labels = ['1. Photo', '2. Check', '3. Send'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final isDone = index < activeStep;
          final isCurrent = index == activeStep;
          final fg = isCurrent
              ? scheme.onPrimary
              : isDone
              ? scheme.primary
              : scheme.onSurfaceVariant;
          final bg = isCurrent
              ? scheme.primary
              : isDone
              ? scheme.primaryContainer.withValues(alpha: 0.65)
              : Colors.transparent;

          return Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                labels[index],
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: isCurrent || isDone
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
