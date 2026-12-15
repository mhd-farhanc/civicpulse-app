import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../data/models/citizen_report_status.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../core/widgets/authenticated_image.dart';
import '../../core/widgets/feedback_banner.dart';
import '../../core/widgets/status_chip.dart';
import 'track_view_model.dart';

/// Citizen Report Tracking screen (`/check` parity in Material 3).
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key, required this.viewModel});

  final TrackViewModel viewModel;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final TextEditingController _reportIdController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();
  bool _obscureToken = true;

  @override
  void initState() {
    super.initState();
    unawaited(widget.viewModel.refreshSavedReceipts());
  }

  @override
  void dispose() {
    _reportIdController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _applyReceipt(SavedReceipt receipt) {
    _reportIdController.text = receipt.reportId;
    _tokenController.text = receipt.citizenToken;
    unawaited(
      widget.viewModel.checkReport(
        reportId: receipt.reportId,
        receiptToken: receipt.citizenToken,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        if (vm.activeReportId.isNotEmpty &&
            _reportIdController.text.isEmpty &&
            vm.activeReceiptToken.isNotEmpty) {
          _reportIdController.text = vm.activeReportId;
          _tokenController.text = vm.activeReceiptToken;
        }

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  if (vm.savedReceipts.isNotEmpty) ...[
                    Text(
                      'Tap a recent report to check it',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: vm.savedReceipts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final item = vm.savedReceipts[index];
                          final shortId = item.reportId.length > 8
                              ? '${item.reportId.substring(0, 8)}…'
                              : item.reportId;
                          return ActionChip(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            avatar: const Icon(
                              Icons.receipt_outlined,
                              size: 18,
                            ),
                            label: Text(
                              '$shortId · ${formatRelativeTime(item.createdAt)}',
                              style: const TextStyle(fontSize: 14),
                            ),
                            onPressed: () => _applyReceipt(item),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Check a report',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter the Ticket Number and Receipt Code you received after sending a report.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _reportIdController,
                            decoration: InputDecoration(
                              labelText: 'Ticket number',
                              hintText: 'Report UUID from your receipt',
                              prefixIcon: const Icon(
                                Icons.confirmation_number_outlined,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Paste',
                                icon: const Icon(Icons.paste_rounded, size: 18),
                                onPressed: () async {
                                  final clip = await Clipboard.getData(
                                    'text/plain',
                                  );
                                  if (clip?.text != null) {
                                    _reportIdController.text =
                                        clip!.text!.trim();
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _tokenController,
                            obscureText: _obscureToken,
                            decoration: InputDecoration(
                              labelText: 'Private receipt code',
                              hintText: '64-character private hex code',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscureToken ? 'Show' : 'Hide',
                                icon: Icon(
                                  _obscureToken
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _obscureToken = !_obscureToken,
                                ),
                              ),
                            ),
                          ),
                          if (vm.error != null) ...[
                            const SizedBox(height: 12),
                            FeedbackBanner(
                              message: vm.error!,
                              tone: FeedbackTone.error,
                            ),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: vm.loading
                                  ? null
                                  : () => vm.checkReport(
                                      reportId: _reportIdController.text,
                                      receiptToken: _tokenController.text,
                                    ),
                              icon: vm.loading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.search_rounded),
                              label: Text(
                                vm.loading
                                    ? 'Checking securely…'
                                    : 'Check report status',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (vm.status != null) ...[
                    const SizedBox(height: 16),
                    _CitizenStatusCard(
                      status: vm.status!,
                      imageLoader: vm.loadResolutionImage,
                      cacheKey:
                          '${vm.activeReportId}_${vm.activeReceiptToken}',
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your receipt code only provides status and proof-photo access for this ticket. It does not grant worker or admin access.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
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

class _CitizenStatusCard extends StatelessWidget {
  const _CitizenStatusCard({
    required this.status,
    required this.imageLoader,
    required this.cacheKey,
  });

  final CitizenReportStatus status;
  final Future<Uint8List> Function() imageLoader;
  final String cacheKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;

    final currentStep = switch (status.status) {
      'Resolved' => 2,
      'In Progress' => 1,
      _ => 0,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'REPORT STATUS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        status.status,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(status: status.status),
              ],
            ),
            const SizedBox(height: 18),
            _ProgressStepper(currentStep: currentStep),
            const Divider(height: 26),
            _TimelineMetaRow(
              icon: Icons.upload_rounded,
              label: 'Submitted',
              value: formatDateTime(status.submittedAt),
            ),
            if (status.resolvedAt != null) ...[
              const SizedBox(height: 8),
              _TimelineMetaRow(
                icon: Icons.verified_rounded,
                label: 'Resolved',
                value: formatDateTime(status.resolvedAt!),
                color: statusColors.resolved,
              ),
            ],
            if (status.status != 'Resolved') ...[
              const SizedBox(height: 14),
              const FeedbackBanner(
                message:
                    'This report is being processed. Check back later for updates and the resolution proof photo.',
                tone: FeedbackTone.info,
              ),
            ],
            if (status.resolutionImageAvailable) ...[
              const SizedBox(height: 16),
              Text(
                'Worker resolution proof',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              AuthenticatedImage(
                cacheKey: cacheKey,
                loader: imageLoader,
                height: 220,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProgressStepper extends StatelessWidget {
  const _ProgressStepper({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const steps = ['Submitted', 'In Progress', 'Resolved'];

    return Row(
      children: List.generate(steps.length * 2 - 1, (index) {
        if (index.isOdd) {
          final completed = index ~/ 2 < currentStep;
          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.only(bottom: 20),
              color: completed
                  ? scheme.primary
                  : scheme.surfaceContainerHighest,
            ),
          );
        }
        final stepIndex = index ~/ 2;
        final done = stepIndex <= currentStep;
        return Column(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: done
                  ? scheme.primary
                  : scheme.surfaceContainerHighest,
              child: Icon(
                done ? Icons.check_rounded : Icons.circle_outlined,
                size: 20,
                color: done ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              steps[stepIndex],
              style: TextStyle(
                fontSize: 13,
                fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                color: done ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _TimelineMetaRow extends StatelessWidget {
  const _TimelineMetaRow({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 15,
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
