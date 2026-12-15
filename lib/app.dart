import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'data/models/app_settings.dart';
import 'data/models/report_receipt.dart';
import 'data/repositories/civicpulse_repository.dart';
import 'data/services/camera_session_manager.dart';
import 'ui/core/theme.dart';
import 'ui/core/widgets/civic_pulse_logo.dart';
import 'ui/core/widgets/settings_sheet.dart';
import 'ui/features/admin/admin_screen.dart';
import 'ui/features/admin/admin_view_model.dart';
import 'ui/features/report/report_screen.dart';
import 'ui/features/report/report_view_model.dart';
import 'ui/features/track/track_screen.dart';
import 'ui/features/track/track_view_model.dart';
import 'ui/features/worker/worker_screen.dart';
import 'ui/features/worker/worker_view_model.dart';

/// Root Material 3 application shell for CivicPulse.
class CivicPulseApp extends StatefulWidget {
  const CivicPulseApp({
    super.key,
    required this.repository,
    this.initialSettings,
    this.skipHardwareInit = false,
  });

  final CivicPulseRepository repository;
  final AppSettings? initialSettings;
  final bool skipHardwareInit;

  @override
  State<CivicPulseApp> createState() => _CivicPulseAppState();
}

class _CivicPulseAppState extends State<CivicPulseApp> {
  late AppSettings _settings;
  final CameraSessionManager _cameraManager = CameraSessionManager();
  late final ReportViewModel _reportViewModel;
  late final TrackViewModel _trackViewModel;
  late final WorkerViewModel _workerViewModel;
  late final AdminViewModel _adminViewModel;

  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings ?? widget.repository.settings;
    _trackViewModel = TrackViewModel(repository: widget.repository);
    _reportViewModel = ReportViewModel(
      repository: widget.repository,
      cameraManager: _cameraManager,
      onReceiptCreated: (_) => unawaited(_trackViewModel.refreshSavedReceipts()),
    );
    _workerViewModel = WorkerViewModel(
      repository: widget.repository,
      cameraManager: _cameraManager,
    );
    _adminViewModel = AdminViewModel(repository: widget.repository);

    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final loaded = await widget.repository.initialize();
    if (mounted) {
      setState(() => _settings = loaded);
    }
    if (!widget.skipHardwareInit) {
      unawaited(_reportViewModel.initialize());
    }
    unawaited(_workerViewModel.initialize());
    unawaited(_adminViewModel.initialize());
  }

  @override
  void dispose() {
    _reportViewModel.dispose();
    _trackViewModel.dispose();
    _workerViewModel.dispose();
    _adminViewModel.dispose();
    unawaited(_cameraManager.releaseAll());
    super.dispose();
  }

  void _selectTab(int index) {
    if (_tabIndex == index) return;
    setState(() => _tabIndex = index);
    unawaited(_syncCameraTab(index));
  }

  Future<void> _syncCameraTab(int index) async {
    if (index != 0) {
      await _reportViewModel.setTabActive(false);
    }
    if (index != 2) {
      await _workerViewModel.setTabActive(false);
    }
    if (widget.skipHardwareInit) return;
    if (index == 0) {
      await _reportViewModel.setTabActive(true);
    } else if (index == 2) {
      await _workerViewModel.setTabActive(true);
    }
  }

  void _handleTrackReceipt(ReportReceipt receipt) {
    _selectTab(1);
    unawaited(_trackViewModel.checkFromReceipt(receipt));
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final lightScheme = _settings.useDynamicColor ? lightDynamic : null;
        final darkScheme = _settings.useDynamicColor ? darkDynamic : null;

        return MaterialApp(
          title: 'CivicPulse',
          debugShowCheckedModeBanner: false,
          themeMode: _settings.themeMode,
          theme: CivicPulseTheme.buildLight(lightScheme),
          darkTheme: CivicPulseTheme.buildDark(darkScheme),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            final currentScale = media.textScaler.scale(1.0);
            final combinedScale =
                (currentScale * _settings.textScale).clamp(0.9, 1.8);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(combinedScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _MainShell(
            tabIndex: _tabIndex,
            onTabSelected: _selectTab,
            settings: _settings,
            repository: widget.repository,
            onSettingsChanged: (next) => setState(() => _settings = next),
            reportViewModel: _reportViewModel,
            trackViewModel: _trackViewModel,
            workerViewModel: _workerViewModel,
            adminViewModel: _adminViewModel,
            onTrackReceipt: _handleTrackReceipt,
          ),
        );
      },
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    required this.tabIndex,
    required this.onTabSelected,
    required this.settings,
    required this.repository,
    required this.onSettingsChanged,
    required this.reportViewModel,
    required this.trackViewModel,
    required this.workerViewModel,
    required this.adminViewModel,
    required this.onTrackReceipt,
  });

  final int tabIndex;
  final ValueChanged<int> onTabSelected;
  final AppSettings settings;
  final CivicPulseRepository repository;
  final ValueChanged<AppSettings> onSettingsChanged;
  final ReportViewModel reportViewModel;
  final TrackViewModel trackViewModel;
  final WorkerViewModel workerViewModel;
  final AdminViewModel adminViewModel;
  final void Function(ReportReceipt receipt) onTrackReceipt;

  void _openSettings(BuildContext context) {
    unawaited(
      showSettingsSheet(
        context: context,
        repository: repository,
        onSettingsChanged: onSettingsChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final wallpaperAsset = isDark
        ? 'assets/images/bg_dark.jpg'
        : 'assets/images/bg_light.jpg';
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
            wallpaperAsset,
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(
              children: [
                CivicPulseLogo(size: 40),
                SizedBox(width: 10),
                Text('CivicPulse'),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.tonalIcon(
                  onPressed: () => _openSettings(context),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 20),
                  label: const Text('Settings'),
                ),
              ),
            ],
          ),
          body: IndexedStack(
            index: tabIndex,
            children: [
              ReportScreen(
                viewModel: reportViewModel,
                onTrackReceipt: onTrackReceipt,
                onOpenSettings: () => _openSettings(context),
              ),
              TrackScreen(viewModel: trackViewModel),
              WorkerScreen(viewModel: workerViewModel),
              AdminScreen(viewModel: adminViewModel),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  width: 1,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: tabIndex,
              onDestinationSelected: onTabSelected,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.add_a_photo_outlined),
                  selectedIcon: Icon(Icons.add_a_photo_rounded),
                  label: 'Report',
                ),
                NavigationDestination(
                  icon: Icon(Icons.fact_check_outlined),
                  selectedIcon: Icon(Icons.fact_check_rounded),
                  label: 'Track',
                ),
                NavigationDestination(
                  icon: Icon(Icons.engineering_outlined),
                  selectedIcon: Icon(Icons.engineering_rounded),
                  label: 'Worker',
                ),
                NavigationDestination(
                  icon: Icon(Icons.admin_panel_settings_outlined),
                  selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                  label: 'Admin',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
