import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/models/pothole_report.dart';
import '../../core/formatters.dart';
import '../../core/maps_launcher.dart';
import '../../core/theme.dart';
import '../../core/widgets/authenticated_image.dart';
import '../../core/widgets/civic_pulse_logo.dart';
import '../../core/widgets/feedback_banner.dart';
import '../../core/widgets/status_chip.dart';
import 'admin_view_model.dart';

enum _AdminSubView { reports, map }

/// Google Material 3 Admin Operations console with KPIs, report inbox, and OpenStreetMap.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.viewModel});

  final AdminViewModel viewModel;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final MapController _mapController = MapController();

  bool _obscurePassword = true;
  _AdminSubView _subView = _AdminSubView.reports;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _openReportDetails(PotholeReport report) {
    widget.viewModel.selectReport(report);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => _ReportDetailSheet(
          viewModel: widget.viewModel,
          initialReportId: report.reportId,
          onLocateOnMap: (target) {
            Navigator.of(context).pop();
            setState(() => _subView = _AdminSubView.map);
            widget.viewModel.selectReport(target);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _mapController.move(
                LatLng(target.latitude, target.longitude),
                16,
              );
            });
          },
        ),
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

        if (!vm.authChecked) {
          return const Center(child: CircularProgressIndicator());
        }

        if (vm.adminEmail == null) {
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
                              'Admin console sign in',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Review verified road reports, assign field workers, inspect proof photos, and monitor live map coordinates.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Admin email',
                                hintText: 'admin@localbody.gov.in',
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
                                  vm.loading
                                      ? 'Signing in…'
                                      : 'Sign in securely',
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

        final filtered = vm.filteredReports;
        final statusColors =
            theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;

        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: RefreshIndicator(
                onRefresh: () => vm.loadData(background: true),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: scheme.primaryContainer,
                              child: Text(
                                vm.adminEmail!.substring(0, 1).toUpperCase(),
                                style: TextStyle(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    vm.adminEmail!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Administrator · Auto-refresh 15s',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh reports',
                              onPressed: vm.refreshing
                                  ? null
                                  : () => vm.loadData(background: true),
                              icon: vm.refreshing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded),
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
                    const SizedBox(height: 12),
                    if (vm.error != null) ...[
                      FeedbackBanner(
                        message: vm.error!,
                        tone: FeedbackTone.error,
                      ),
                      const SizedBox(height: 12),
                    ],
                    // 2x2 KPI Grid
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 2.15,
                      children: [
                        _MetricTile(
                          label: 'Total reports',
                          value: vm.summary.total,
                          icon: Icons.assignment_outlined,
                          color: scheme.primary,
                          container: scheme.primaryContainer,
                        ),
                        _MetricTile(
                          label: 'Submitted',
                          value: vm.summary.submitted,
                          icon: Icons.schedule_rounded,
                          color: statusColors.submitted,
                          container: statusColors.submittedContainer,
                        ),
                        _MetricTile(
                          label: 'In progress',
                          value: vm.summary.inProgress,
                          icon: Icons.engineering_rounded,
                          color: statusColors.inProgress,
                          container: statusColors.inProgressContainer,
                        ),
                        _MetricTile(
                          label: 'Resolved',
                          value: vm.summary.resolved,
                          icon: Icons.verified_rounded,
                          color: statusColors.resolved,
                          container: statusColors.resolvedContainer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<_AdminSubView>(
                      segments: const [
                        ButtonSegment(
                          value: _AdminSubView.reports,
                          icon: Icon(Icons.view_list_rounded),
                          label: Text('Reports'),
                        ),
                        ButtonSegment(
                          value: _AdminSubView.map,
                          icon: Icon(Icons.map_outlined),
                          label: Text('Map'),
                        ),
                      ],
                      selected: {_subView},
                      onSelectionChanged: (selection) =>
                          setState(() => _subView = selection.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: vm.setSearchQuery,
                      decoration: InputDecoration(
                        hintText: 'Search report ID, device ID, or coordinates',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: vm.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  vm.setSearchQuery('');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final filter in const [
                            'All',
                            'Submitted',
                            'In Progress',
                            'Resolved',
                          ]) ...[
                            FilterChip(
                              label: Text(filter),
                              selected: vm.statusFilter == filter,
                              onSelected: (_) => vm.setStatusFilter(filter),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_subView == _AdminSubView.map)
                      _AdminMapCard(
                        reports: filtered,
                        selected: vm.selectedReport,
                        mapController: _mapController,
                        onSelect: _openReportDetails,
                      )
                    else if (vm.loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 42),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (filtered.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 40,
                            horizontal: 20,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.inbox_outlined,
                                size: 40,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No matching reports',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Adjust your filter or wait for new mobile submissions.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (final report in filtered) ...[
                        _AdminReportCard(
                          report: report,
                          viewModel: vm,
                          onTap: () => _openReportDetails(report),
                        ),
                        const SizedBox(height: 10),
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

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.container,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final Color container;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: container,
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$value',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  const _AdminReportCard({
    required this.report,
    required this.viewModel,
    required this.onTap,
  });

  final PotholeReport report;
  final AdminViewModel viewModel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: AuthenticatedImage(
                  cacheKey: report.imageUrl,
                  loader: () => viewModel.fetchImage(report.imageUrl),
                  height: 68,
                  borderRadius: 14,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            report.reportId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        StatusChip(status: report.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatCoordinates(report.latitude, report.longitude),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'AI ${(report.detectionConfidence * 100).toStringAsFixed(0)}% · ±${report.gpsAccuracy.toStringAsFixed(1)} m · ${formatRelativeTime(report.uploadedAt)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminMapCard extends StatelessWidget {
  const _AdminMapCard({
    required this.reports,
    required this.selected,
    required this.mapController,
    required this.onSelect,
  });

  final List<PotholeReport> reports;
  final PotholeReport? selected;
  final MapController mapController;
  final void Function(PotholeReport report) onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors =
        theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;
    final initialCenter = selected != null
        ? LatLng(selected!.latitude, selected!.longitude)
        : reports.isNotEmpty
        ? LatLng(reports.first.latitude, reports.first.longitude)
        : const LatLng(20.5937, 78.9629);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 400,
            child: FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: initialCenter,
                initialZoom: reports.isNotEmpty ? 13 : 3,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.civicpulse.civicpulse_flutter',
                ),
                MarkerLayer(
                  markers: reports.map((report) {
                    final color = switch (report.status) {
                      'Resolved' => statusColors.resolved,
                      'In Progress' => statusColors.inProgress,
                      _ => statusColors.submitted,
                    };
                    final isSelected = selected?.reportId == report.reportId;
                    return Marker(
                      point: LatLng(report.latitude, report.longitude),
                      width: isSelected ? 40 : 32,
                      height: isSelected ? 40 : 32,
                      child: GestureDetector(
                        onTap: () => onSelect(report),
                        child: Container(
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: isSelected ? 3 : 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Text(
                  '${reports.length} saved coordinates · Tap a pin for details',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportDetailSheet extends StatelessWidget {
  const _ReportDetailSheet({
    required this.viewModel,
    required this.initialReportId,
    required this.onLocateOnMap,
  });

  final AdminViewModel viewModel;
  final String initialReportId;
  final void Function(PotholeReport report) onLocateOnMap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final report =
            viewModel.selectedReport ??
            viewModel.filteredReports.firstWhere(
              (item) => item.reportId == initialReportId,
            );
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final statusColors =
            theme.extension<CivicStatusColors>() ?? CivicStatusColors.light;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pothole report',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    StatusChip(status: report.status),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  report.reportId,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                AuthenticatedImage(
                  cacheKey: report.imageUrl,
                  loader: () => viewModel.fetchImage(report.imageUrl),
                  height: 210,
                ),
                if (report.extraImages.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Additional angle photos (${report.extraImages.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 132,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: report.extraImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final angle = report.extraImages[index];
                        return SizedBox(
                          width: 150,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: AuthenticatedImage(
                                  cacheKey: angle.imageUrl,
                                  loader: () =>
                                      viewModel.fetchImage(angle.imageUrl),
                                  height: 104,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                angle.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (report.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Citizen description',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            report.description,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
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
                                '${report.latitude.toStringAsFixed(7)}, ${report.longitude.toStringAsFixed(7)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => unawaited(
                                openGoogleMapsDirections(
                                  context,
                                  latitude: report.latitude,
                                  longitude: report.longitude,
                                ),
                              ),
                              icon: const Icon(
                                Icons.directions_rounded,
                                size: 16,
                              ),
                              label: const Text('Maps'),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        '${report.latitude}, ${report.longitude}',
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
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text('Copy'),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        _MetaGrid(
                          items: [
                            (
                              'Submitted by',
                              report.reporterIsGuest
                                  ? 'Guest citizen'
                                  : (report.reporterName.isNotEmpty
                                        ? report.reporterName
                                        : (report.reporterEmail.isNotEmpty
                                              ? report.reporterEmail
                                              : 'Citizen')),
                            ),
                            (
                              'CivicScore',
                              report.reporterIsGuest
                                  ? '0 pts (Guest)'
                                  : '+${report.civicScoreAwarded} pts',
                            ),
                            (
                              'GPS accuracy',
                              '${report.gpsAccuracy.toStringAsFixed(1)} m',
                            ),
                            (
                              'AI confidence',
                              '${(report.detectionConfidence * 100).toStringAsFixed(1)}%',
                            ),
                            ('Model', report.detectionModel),
                            ('Device ID', report.deviceReportId),
                            ('Captured', formatDateTime(report.capturedAt)),
                            ('Uploaded', formatDateTime(report.uploadedAt)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Worker resolution evidence',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                if (report.hasResolutionProof) ...[
                  AuthenticatedImage(
                    cacheKey: report.resolutionImageUrl,
                    loader: () =>
                        viewModel.fetchImage(report.resolutionImageUrl),
                    height: 200,
                  ),
                  const SizedBox(height: 10),
                  FeedbackBanner(
                    message: report.isGpsMatchVerified
                        ? 'GPS match verified (${report.resolutionDistanceMetres?.toStringAsFixed(1)} m within ${report.resolutionAllowedRadiusMetres?.toStringAsFixed(1)} m radius)'
                        : 'GPS match outside allowed radius',
                    tone: report.isGpsMatchVerified
                        ? FeedbackTone.success
                        : FeedbackTone.error,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _MetaGrid(
                        items: [
                          (
                            'Resolution GPS',
                            report.resolutionLatitude != null
                                ? '${report.resolutionLatitude!.toStringAsFixed(6)}, ${report.resolutionLongitude!.toStringAsFixed(6)}'
                                : 'N/A',
                          ),
                          (
                            'GPS accuracy',
                            report.resolutionGpsAccuracy != null
                                ? '${report.resolutionGpsAccuracy!.toStringAsFixed(1)} m'
                                : 'N/A',
                          ),
                          (
                            'Resolved at',
                            report.resolvedAt != null
                                ? formatDateTime(report.resolvedAt!)
                                : 'N/A',
                          ),
                          (
                            'Distance / Radius',
                            '${report.resolutionDistanceMetres?.toStringAsFixed(1) ?? '-'} m / ${report.resolutionAllowedRadiusMetres?.toStringAsFixed(1) ?? '-'} m',
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else
                  FeedbackBanner(
                    message:
                        'No worker proof photo submitted yet. Reports cannot be marked Resolved until location-verified proof is received.',
                    tone: FeedbackTone.info,
                  ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue:
                      viewModel.workers.any(
                        (w) => w.workerId == report.assignedWorkerId,
                      )
                      ? report.assignedWorkerId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Assign field worker',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  items: [
                    for (final worker in viewModel.workers)
                      DropdownMenuItem(
                        value: worker.workerId,
                        child: Text('${worker.name} · ${worker.email}'),
                      ),
                  ],
                  onChanged: viewModel.mutating || report.status == 'Resolved'
                      ? null
                      : (workerId) async {
                          if (workerId == null) return;
                          final msg = await viewModel.assignWorker(
                            report: report,
                            workerId: workerId,
                          );
                          if (msg != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          }
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: report.status,
                  decoration: const InputDecoration(
                    labelText: 'Report status',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'Submitted',
                      child: Text('Submitted'),
                    ),
                    const DropdownMenuItem(
                      value: 'In Progress',
                      child: Text('In Progress'),
                    ),
                    DropdownMenuItem(
                      value: 'Resolved',
                      enabled: report.hasResolutionProof,
                      child: Text(
                        report.hasResolutionProof
                            ? 'Resolved'
                            : 'Resolved (requires worker proof)',
                        style: TextStyle(
                          color: report.hasResolutionProof
                              ? statusColors.resolved
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  onChanged: viewModel.mutating
                      ? null
                      : (nextStatus) async {
                          if (nextStatus == null ||
                              nextStatus == report.status) {
                            return;
                          }
                          final msg = await viewModel.updateStatus(
                            report: report,
                            nextStatus: nextStatus,
                          );
                          if (msg != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          }
                        },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => onLocateOnMap(report),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Locate on map'),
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

class _MetaGrid extends StatelessWidget {
  const _MetaGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 16,
      runSpacing: 10,
      children: items
          .map(
            (entry) => SizedBox(
              width: 150,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.$1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.$2,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
