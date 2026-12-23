import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../data/models/citizen_profile.dart';
import '../../../data/models/report_receipt.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/widgets/camera_viewfinder.dart';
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
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _descriptionCtrl = TextEditingController();
  final FocusNode _descriptionFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _descriptionCtrl.text = widget.viewModel.description;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Only release on `paused` (backgrounded), not `inactive` (permission dialogs).
    if (state == AppLifecycleState.paused) {
      unawaited(widget.viewModel.handleLifecycleChange(true));
    } else if (state == AppLifecycleState.resumed) {
      unawaited(widget.viewModel.handleLifecycleChange(false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _descriptionCtrl.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  void _startAngleCapture(String label) {
    FocusScope.of(context).unfocus();
    unawaited(widget.viewModel.startExtraAngleCapture(label: label));
    if (_scrollController.hasClients) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  void _appendSuggestion(String snippet) {
    final current = _descriptionCtrl.text.trim();
    final updated = current.isEmpty ? snippet : '$current, $snippet';
    final capped = updated.length > 500 ? updated.substring(0, 500) : updated;
    _descriptionCtrl.value = TextEditingValue(
      text: capped,
      selection: TextSelection.collapsed(offset: capped.length),
    );
    widget.viewModel.setDescription(capped);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        if (vm.description.isEmpty &&
            _descriptionCtrl.text.isNotEmpty &&
            !_descriptionFocus.hasFocus) {
          _descriptionCtrl.clear();
        }

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                children: [
                  _ReportStepGuide(vm: vm),
                  const SizedBox(height: 12),
                  _ViewfinderCard(vm: vm),
                  if (vm.photo == null || vm.capturingExtraAngle) ...[
                    const SizedBox(height: 14),
                    _ActionRow(vm: vm),
                  ],
                  const SizedBox(height: 14),
                  _VerificationCard(vm: vm),
                  if (vm.detection?.accepted == true &&
                      vm.position != null &&
                      vm.receipt == null &&
                      !vm.capturingExtraAngle) ...[
                    const SizedBox(height: 14),
                    _OptionalDetailsCard(
                      vm: vm,
                      descriptionController: _descriptionCtrl,
                      descriptionFocus: _descriptionFocus,
                      onStartAngleCapture: _startAngleCapture,
                      onTapSuggestion: _appendSuggestion,
                    ),
                  ],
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
                      award: vm.lastAward,
                      scoreSyncWarning: vm.scoreSyncWarning,
                      onTrack: () => widget.onTrackReceipt(vm.receipt!),
                    ),
                  ],
                  if (vm.photo != null && !vm.capturingExtraAngle) ...[
                    const SizedBox(height: 16),
                    _ActionRow(vm: vm),
                  ],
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
    final photo = vm.capturingExtraAngle ? null : vm.photo;

    return CameraViewfinderFrame(
      controller: vm.camera,
      capturedPhoto: photo,
      cameraLoading: vm.cameraLoading,
      cameraError: vm.cameraError,
      onRetryCamera: vm.initializeCamera,
      flashMode: vm.flashMode,
      onToggleFlash: vm.cycleFlashMode,
      showReticle: true,
      topBadges: [
        _OverlayPill(
          icon: photo == null
              ? Icons.fiber_manual_record
              : Icons.photo_outlined,
          iconColor: photo == null
              ? const Color(0xFF4ADE80)
              : Colors.white,
          label: vm.capturingExtraAngle
              ? 'Angle: ${vm.pendingAngleLabel}'
              : (photo == null ? 'Camera ready' : 'Photo taken'),
        ),
        _OverlayPill(
          icon: vm.modelError != null
              ? Icons.error_outline
              : vm.modelLoading
              ? Icons.hourglass_top_rounded
              : Icons.verified_outlined,
          iconColor: vm.modelError != null
              ? const Color(0xFFFCA5A5)
              : const Color(0xFF5EEAD4),
          label: vm.modelError != null
              ? 'Check error'
              : vm.modelLoading
              ? 'Preparing…'
              : 'Ready',
        ),
      ],
      processingOverlay: vm.processing
          ? Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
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
                        vm.capturingExtraAngle
                            ? 'Saving extra angle photo…'
                            : vm.detection == null
                            ? 'Checking your road photo…'
                            : 'Finding your exact location…',
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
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
    this.award,
    this.scoreSyncWarning,
  });

  final ReportReceipt receipt;
  final VoidCallback onTrack;
  final CivicScoreAward? award;
  final String? scoreSyncWarning;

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
            if (award != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      award!.isGuest
                          ? Icons.info_outline_rounded
                          : Icons.stars_rounded,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        award!.isGuest
                            ? 'Guest report saved. Sign in next time to collect CivicScore points.'
                            : '+${award!.totalPoints} CivicScore earned! (Report +${award!.basePoints}, Angles +${award!.angleBonus}, Details +${award!.descriptionBonus})',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ] else if (scoreSyncWarning != null) ...[
              FeedbackBanner(
                message: scoreSyncWarning!,
                tone: FeedbackTone.warning,
              ),
              const SizedBox(height: 12),
            ],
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

    if (vm.capturingExtraAngle) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: vm.processing ? null : vm.captureExtraAnglePhoto,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 62)),
            icon: const Icon(Icons.add_a_photo_rounded, size: 26),
            label: Text('Capture ${vm.pendingAngleLabel}'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: vm.processing ? null : vm.cancelExtraAngleCapture,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
            icon: const Icon(Icons.arrow_back_rounded, size: 22),
            label: const Text('Back to Report'),
          ),
        ],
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          children: List.generate(labels.length, (index) {
            final isDone = index < activeStep;
            final isCurrent = index == activeStep;
            final fg = isCurrent
                ? scheme.onPrimary
                : isDone
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant;
            final bg = isCurrent
                ? scheme.primary
                : isDone
                ? scheme.primaryContainer
                : Colors.transparent;

            return Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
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
      ),
    );
  }
}

class _OptionalDetailsCard extends StatelessWidget {
  const _OptionalDetailsCard({
    required this.vm,
    required this.descriptionController,
    required this.descriptionFocus,
    required this.onStartAngleCapture,
    required this.onTapSuggestion,
  });

  final ReportViewModel vm;
  final TextEditingController descriptionController;
  final FocusNode descriptionFocus;
  final ValueChanged<String> onStartAngleCapture;
  final ValueChanged<String> onTapSuggestion;

  static const _quickNotes = <String>[
    'Deep hole',
    'Filled with water',
    'Sharp edges',
    'Center of lane',
    'Near crossing',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canAddMore = vm.extraAngles.length < CivicScoreRules.maxExtraAngles;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.add_photo_alternate_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Add more angles & note (Optional)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '+CivicScore',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Help repair crews see the pothole clearly by snapping up to 3 extra angles (+3 pts each) and adding a short note (+3 pts).',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),

            if (vm.extraAngles.isNotEmpty) ...[
              SizedBox(
                height: 98,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: vm.extraAngles.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final angle = vm.extraAngles[index];
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.file(
                            File(angle.localPath),
                            width: 112,
                            height: 98,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              angle.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: Colors.black.withValues(alpha: 0.72),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              iconSize: 16,
                              tooltip: 'Remove photo',
                              color: Colors.white,
                              onPressed: vm.uploading
                                  ? null
                                  : () => vm.removeExtraAngle(index),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (canAddMore) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: vm.uploading
                        ? null
                        : () => onStartAngleCapture('Close-up'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    icon: const Icon(Icons.zoom_in_rounded, size: 20),
                    label: const Text('Add Close-up'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: vm.uploading
                        ? null
                        : () => onStartAngleCapture('Side angle'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    icon: const Icon(Icons.cameraswitch_outlined, size: 20),
                    label: const Text('Add Side View'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: vm.uploading
                        ? null
                        : () => onStartAngleCapture('Wide street'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    icon: const Icon(Icons.landscape_outlined, size: 20),
                    label: const Text('Add Wide View'),
                  ),
                ],
              ),
            ] else
              Text(
                'All 3 extra angle photos attached.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),

            const SizedBox(height: 16),
            Text(
              'Describe the pothole (Optional)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _quickNotes.map((note) {
                return ActionChip(
                  label: Text(note),
                  onPressed: vm.uploading ? null : () => onTapSuggestion(note),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descriptionController,
              focusNode: descriptionFocus,
              enabled: !vm.uploading,
              maxLines: 3,
              maxLength: 500,
              onChanged: vm.setDescription,
              style: const TextStyle(fontSize: 16),
              decoration: InputDecoration(
                hintText:
                    'Add depth, water hazard, or landmark to help crews locate it...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
