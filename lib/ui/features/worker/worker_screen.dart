import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/models/worker_models.dart';
import '../../core/formatters.dart';
import '../../core/maps_launcher.dart';
import '../../core/theme.dart';
import '../../core/widgets/authenticated_image.dart';
import '../../core/widgets/camera_viewfinder.dart';
import '../../core/widgets/civic_pulse_logo.dart';
import '../../core/widgets/feedback_banner.dart';
import '../../core/widgets/status_chip.dart';
import 'worker_view_model.dart';

/// Google Material 3 Field Worker screen for assigned pothole resolution.
class WorkerScreen extends StatefulWidget {
  const WorkerScreen({super.key, required this.viewModel});

  final WorkerViewModel viewModel;

  @override
  State<WorkerScreen> createState() => _WorkerScreenState();
}

class _WorkerScreenState extends State<WorkerScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitResolve() async {
    final ok = await widget.viewModel.completeSelectedTicket();
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket closed with verified proof.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final session = vm.session;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        if (session == null) {
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CivicPulseLogo(size: 56),
                            const SizedBox(height: 16),
                            Text(
                              'Field worker sign in',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Sign in to view open tickets assigned to you and upload repair proof photos.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Worker email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              onSubmitted: (_) => vm.login(
                                email: _emailController.text,
                                password: _passwordController.text,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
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
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: vm.loading
                                    ? null
                                    : () => vm.login(
                                        email: _emailController.text,
                                        password: _passwordController.text,
                                      ),
                                child: Text(
                                  vm.loading ? 'Signing in…' : 'Sign in',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final selected = vm.selected;
        if (selected != null) {
          return _ResolveTicketView(
            vm: vm,
            ticket: selected,
            onCaptureAndResolve: _submitResolve,
          );
        }

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: RefreshIndicator(
                onRefresh: vm.refreshTickets,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: scheme.primaryContainer,
                              child: Text(
                                session.name.isNotEmpty
                                    ? session.name[0].toUpperCase()
                                    : 'W',
                                style: TextStyle(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    session.name,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    session.email,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: vm.includeResolved
                                  ? 'Hide resolved jobs'
                                  : 'Show resolved history',
                              onPressed: vm.loading
                                  ? null
                                  : vm.toggleIncludeResolved,
                              icon: Icon(
                                vm.includeResolved
                                    ? Icons.history_toggle_off_rounded
                                    : Icons.history_rounded,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh tickets',
                              onPressed: vm.loading ? null : vm.refreshTickets,
                              icon: const Icon(Icons.refresh_rounded),
                            ),
                            IconButton(
                              tooltip: 'Sign out',
                              onPressed: vm.logout,
                              icon: const Icon(Icons.logout_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (vm.error != null) ...[
                      FeedbackBanner(
                        message: vm.error!,
                        tone: FeedbackTone.error,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (vm.loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (vm.tickets.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 24,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.task_alt_rounded,
                                size: 42,
                                color: scheme.primary,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No open tickets assigned',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Assigned potholes from the Admin console will appear here.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                vm.includeResolved
                                    ? 'All assigned tickets (${vm.tickets.length})'
                                    : 'Assigned open tickets (${vm.tickets.length})',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            FilterChip(
                              selected: vm.includeResolved,
                              onSelected: (_) =>
                                  unawaited(vm.toggleIncludeResolved()),
                              label: const Text('Include resolved'),
                            ),
                          ],
                        ),
                      ),
                      for (final ticket in vm.tickets) ...[
                        _WorkerTicketCard(
                          vm: vm,
                          ticket: ticket,
                          onSelect: () => unawaited(vm.selectTicket(ticket)),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WorkerTicketCard extends StatelessWidget {
  const _WorkerTicketCard({
    required this.vm,
    required this.ticket,
    required this.onSelect,
  });

  final WorkerViewModel vm;
  final WorkerTicket ticket;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isResolved = ticket.status == 'Resolved';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: ticket.imageUrl.isNotEmpty
                    ? AuthenticatedImage(
                        cacheKey: 'worker:${ticket.reportId}:${ticket.imageUrl}',
                        loader: () => vm.fetchTicketImage(ticket.imageUrl),
                        height: 68,
                        borderRadius: 16,
                      )
                    : CircleAvatar(
                        backgroundColor: scheme.secondaryContainer,
                        child: Icon(
                          Icons.construction_rounded,
                          color: scheme.onSecondaryContainer,
                          size: 22,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ticket.reportId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(status: ticket.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatCoordinates(
                              ticket.latitude,
                              ticket.longitude,
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => unawaited(
                            openGoogleMapsDirections(
                              context,
                              latitude: ticket.latitude,
                              longitude: ticket.longitude,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.directions_rounded, size: 17),
                          label: const Text('Maps'),
                        ),
                      ],
                    ),
                    if (ticket.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        ticket.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      isResolved
                          ? 'Resolved ${formatRelativeTime(ticket.resolvedAt ?? ticket.uploadedAt)} · Tap to inspect proof'
                          : 'Uploaded ${formatRelativeTime(ticket.uploadedAt)}${ticket.extraImages.isNotEmpty ? ' · +${ticket.extraImages.length} angles' : ''} · Tap to resolve',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isResolved
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResolveTicketView extends StatelessWidget {
  const _ResolveTicketView({
    required this.vm,
    required this.ticket,
    required this.onCaptureAndResolve,
  });

  final WorkerViewModel vm;
  final WorkerTicket ticket;
  final Future<void> Function() onCaptureAndResolve;

  Future<void> _openMaps(BuildContext context) => openGoogleMapsDirections(
    context,
    latitude: ticket.latitude,
    longitude: ticket.longitude,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final camera = vm.camera;
    final isResolved = ticket.status == 'Resolved';

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: vm.capturing ? null : vm.deselectTicket,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isResolved ? 'Completed repair' : 'Complete ticket',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          ticket.reportId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusChip(status: ticket.status),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Target coordinate',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  formatCoordinates(
                                    ticket.latitude,
                                    ticket.longitude,
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy coordinates',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text:
                                      '${ticket.latitude}, ${ticket.longitude}',
                                ),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Coordinates copied'),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => unawaited(_openMaps(context)),
                          icon: const Icon(Icons.directions_rounded),
                          label: const Text('Navigate in Google Maps'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (ticket.imageUrl.isNotEmpty ||
                  ticket.description.isNotEmpty ||
                  ticket.extraImages.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reported pothole reference',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (ticket.description.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            ticket.description,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                        if (ticket.imageUrl.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          AuthenticatedImage(
                            cacheKey:
                                'worker:detail:${ticket.reportId}:${ticket.imageUrl}',
                            loader: () => vm.fetchTicketImage(ticket.imageUrl),
                            height: 180,
                            borderRadius: 16,
                          ),
                        ],
                        if (ticket.extraImages.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Additional angles (${ticket.extraImages.length})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 112,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: ticket.extraImages.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final extra = ticket.extraImages[index];
                                return SizedBox(
                                  width: 118,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: AuthenticatedImage(
                                          cacheKey:
                                              'worker:extra:${ticket.reportId}:$index',
                                          loader: () => vm.fetchTicketImage(
                                            extra.imageUrl,
                                          ),
                                          height: 88,
                                          borderRadius: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        extra.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (isResolved) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Submitted repair proof',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (ticket.resolutionImageUrl.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          AuthenticatedImage(
                            cacheKey:
                                'worker:resolved:${ticket.reportId}:${ticket.resolutionImageUrl}',
                            loader: () =>
                                vm.fetchTicketImage(ticket.resolutionImageUrl),
                            height: 220,
                            borderRadius: 16,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ] else ...[
                CameraViewfinderFrame(
                  controller: camera,
                  flashMode: vm.flashMode,
                  onToggleFlash: vm.cycleFlashMode,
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
                    onPressed: vm.capturing ? null : onCaptureAndResolve,
                    icon: vm.capturing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_outlined),
                    label: Text(
                      vm.capturing
                          ? 'Verifying GPS & uploading proof…'
                          : 'Capture proof and close ticket',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Stand within the allowed match radius (25 m–50 m) with GPS accuracy ≤ 50 m before capturing proof.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Interactive map tab showing all assigned tickets for the signed-in field worker.
class WorkerMapScreen extends StatelessWidget {
  const WorkerMapScreen({
    super.key,
    required this.viewModel,
    required this.onSelectTicket,
  });

  final WorkerViewModel viewModel;
  final ValueChanged<WorkerTicket> onSelectTicket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final tickets = viewModel.tickets;
        final center = tickets.isNotEmpty
            ? LatLng(tickets.first.latitude, tickets.first.longitude)
            : const LatLng(10.0159, 76.3419);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.map_outlined, color: scheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Assigned Repair Map',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${tickets.length} ticket location${tickets.length == 1 ? '' : 's'} · Tap a pin to open',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh map pins',
                          onPressed: viewModel.loading
                              ? null
                              : viewModel.refreshTickets,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: center,
                            initialZoom: tickets.isNotEmpty ? 14 : 3,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName:
                                  'com.civicpulse.civicpulse_flutter',
                            ),
                            MarkerLayer(
                              markers: [
                                for (final ticket in tickets)
                                  Marker(
                                    point: LatLng(
                                      ticket.latitude,
                                      ticket.longitude,
                                    ),
                                    width: 44,
                                    height: 44,
                                    child: GestureDetector(
                                      onTap: () => onSelectTicket(ticket),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: switch (ticket.status) {
                                            'Resolved' =>
                                              theme
                                                      .extension<
                                                        CivicStatusColors
                                                      >()
                                                      ?.resolved ??
                                                  scheme.tertiary,
                                            'In Progress' =>
                                              theme
                                                      .extension<
                                                        CivicStatusColors
                                                      >()
                                                      ?.inProgress ??
                                                  scheme.primary,
                                            _ =>
                                              theme
                                                      .extension<
                                                        CivicStatusColors
                                                      >()
                                                      ?.submitted ??
                                                  scheme.error,
                                          },
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2.5,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              blurRadius: 6,
                                              color: Colors.black26,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.construction_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        if (tickets.isEmpty)
                          Center(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  viewModel.loading
                                      ? 'Loading assigned locations…'
                                      : 'No assigned locations right now.',
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
