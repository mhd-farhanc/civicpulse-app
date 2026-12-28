import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'data/models/app_settings.dart';
import 'data/models/citizen_profile.dart';
import 'data/models/report_receipt.dart';
import 'data/repositories/civicpulse_repository.dart';
import 'data/services/camera_session_manager.dart';
import 'data/services/civic_score_firestore_service.dart';
import 'data/services/firebase_auth_service.dart';
import 'ui/core/theme.dart';
import 'ui/core/widgets/civic_background.dart';
import 'ui/core/widgets/civic_pulse_logo.dart';
import 'ui/core/widgets/civic_score_sheet.dart';
import 'ui/core/widgets/settings_sheet.dart';
import 'ui/features/admin/admin_screen.dart';
import 'ui/features/admin/admin_view_model.dart';
import 'ui/features/auth/auth_screen.dart';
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
    this.authService,
    this.civicScoreService,
    this.skipHardwareInit = false,
    this.skipAuthGate = false,
  });

  final CivicPulseRepository repository;
  final AppSettings? initialSettings;
  final FirebaseAuthService? authService;
  final CivicScoreFirestoreService? civicScoreService;
  final bool skipHardwareInit;
  final bool skipAuthGate;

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
  AuthUserSession? _session;
  Stream<CitizenUserProfile?>? _profileStream;
  String? _profileStreamUid;
  StreamSubscription<AuthUserSession?>? _authSub;

  void _syncProfileStream(AuthUserSession? next) {
    final nextUid =
        (next == null ||
                next.isGuest ||
                next.isAuthorityAdmin ||
                next.isFieldWorker)
            ? null
            : next.uid;
    if (nextUid == _profileStreamUid) return;
    _profileStreamUid = nextUid;
    _profileStream = nextUid == null
        ? null
        : widget.civicScoreService?.watchUserProfile(next);
  }

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings ?? widget.repository.settings;
    _session = widget.authService?.currentSession;
    _syncProfileStream(_session);
    _trackViewModel = TrackViewModel(repository: widget.repository);
    _reportViewModel = ReportViewModel(
      repository: widget.repository,
      cameraManager: _cameraManager,
      civicScoreService: widget.civicScoreService,
      sessionProvider: () => _session,
      onReceiptCreated: (_) => unawaited(_trackViewModel.refreshSavedReceipts()),
    );
    _workerViewModel = WorkerViewModel(
      repository: widget.repository,
      cameraManager: _cameraManager,
      onLoggedOut: () {
        if (_session?.isFieldWorker == true) {
          _onSessionChanged(null);
        }
      },
    );
    _adminViewModel = AdminViewModel(repository: widget.repository);

    if (widget.authService != null && !widget.skipAuthGate) {
      _authSub = widget.authService!.sessionChanges.listen(_onSessionChanged);
    }

    unawaited(_bootstrap());
  }

  void _onSessionChanged(AuthUserSession? next) {
    final wasSignedIn = _session != null;
    final nowSignedIn = next != null;
    if (mounted) {
      setState(() {
        _session = next;
        _syncProfileStream(next);
        if (next != null && next.isFieldWorker) {
          if (_tabIndex > 1) _tabIndex = 0;
        } else if (next != null && !next.isAuthorityAdmin && _tabIndex > 1) {
          _tabIndex = 0;
        } else if (!wasSignedIn && nowSignedIn) {
          _tabIndex = 0;
        }
      });
    }
    if (next != null &&
        !next.isGuest &&
        !next.isAuthorityAdmin &&
        !next.isFieldWorker &&
        widget.civicScoreService != null) {
      unawaited(widget.civicScoreService!.ensureUserProfile(next));
    }
    if (next != null && next.isAuthorityAdmin) {
      unawaited(_adminViewModel.initialize());
    }
    if (!widget.skipHardwareInit && !wasSignedIn && nowSignedIn) {
      if (!next.isFieldWorker) {
        unawaited(_reportViewModel.initialize());
      }
      unawaited(_syncCameraTab(_tabIndex));
    } else if (wasSignedIn && !nowSignedIn) {
      unawaited(_reportViewModel.setTabActive(false));
      unawaited(_workerViewModel.setTabActive(false));
    }
  }

  Future<AuthUserSession> _handleWorkerLogin({
    required String email,
    required String password,
  }) async {
    try {
      final worker = await widget.repository.workerLogin(
        email: email,
        password: password,
      );
      await _workerViewModel.setAuthenticatedSession(worker);
      return AuthUserSession(
        uid: 'worker:${worker.workerId}',
        isGuest: true,
        isFieldWorker: true,
        authProvider: 'worker',
        displayName: worker.name,
        email: worker.email,
      );
    } catch (error) {
      throw AuthFailureException(error.toString());
    }
  }

  Future<AuthUserSession> _handleAuthorityLogin({
    required String email,
    required String password,
  }) async {
    try {
      final adminEmail = await widget.repository.adminLogin(
        email: email,
        password: password,
      );
      return AuthUserSession(
        uid: 'authority:$adminEmail',
        isGuest: true,
        isAuthorityAdmin: true,
        authProvider: 'authority',
        displayName: 'Authority Admin',
        email: adminEmail,
      );
    } catch (error) {
      throw AuthFailureException(error.toString());
    }
  }

  Future<void> _handleSignOut() async {
    final wasAuthority = _session?.isAuthorityAdmin == true;
    final wasWorker = _session?.isFieldWorker == true;
    if (wasAuthority) {
      await _adminViewModel.logout();
    }
    if (wasWorker) {
      await _workerViewModel.logout(notifyParent: false);
    }
    if (!wasAuthority && !wasWorker) {
      await widget.authService?.signOut();
    }
    _onSessionChanged(null);
  }

  Future<void> _bootstrap() async {
    final loaded = await widget.repository.initialize();
    if (mounted) {
      setState(() => _settings = loaded);
    }
    if (!widget.skipAuthGate && _session == null) {
      final savedAdminEmail = await widget.repository.checkAdminSession();
      if (savedAdminEmail != null && mounted) {
        _onSessionChanged(
          AuthUserSession(
            uid: 'authority:$savedAdminEmail',
            isGuest: true,
            isAuthorityAdmin: true,
            authProvider: 'authority',
            displayName: 'Authority Admin',
            email: savedAdminEmail,
          ),
        );
      } else {
        final savedWorker = await widget.repository.loadWorkerSession();
        if (savedWorker != null && mounted) {
          var verifiedWorker = savedWorker;
          var validWorkerSession = true;
          try {
            final checked = await widget.repository.checkWorkerSession(
              savedWorker.accessToken,
            );
            if (checked == null) {
              validWorkerSession = false;
              await widget.repository.workerLogout();
            } else {
              verifiedWorker = checked;
            }
          } catch (_) {
            // Keep persisted worker session when device boots offline.
          }
          if (validWorkerSession && mounted) {
            await _workerViewModel.setAuthenticatedSession(verifiedWorker);
            if (mounted) {
              _onSessionChanged(
                AuthUserSession(
                  uid: 'worker:${verifiedWorker.workerId}',
                  isGuest: true,
                  isFieldWorker: true,
                  authProvider: 'worker',
                  displayName: verifiedWorker.name,
                  email: verifiedWorker.email,
                ),
              );
            }
          }
        }
      }
    }
    final canRunCamera = widget.skipAuthGate || _session != null;
    if (!widget.skipHardwareInit &&
        canRunCamera &&
        _session?.isFieldWorker != true) {
      unawaited(_reportViewModel.initialize());
    }
    if (_session != null &&
        !_session!.isGuest &&
        !_session!.isAuthorityAdmin &&
        !_session!.isFieldWorker &&
        widget.civicScoreService != null) {
      unawaited(widget.civicScoreService!.ensureUserProfile(_session!));
    }
    if (_session?.isFieldWorker != true) {
      unawaited(_workerViewModel.initialize());
    }
    if (widget.skipAuthGate || _session?.isAuthorityAdmin == true) {
      unawaited(_adminViewModel.initialize());
    }
  }

  @override
  void dispose() {
    unawaited(_authSub?.cancel());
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
    final isWorkerOnly = !widget.skipAuthGate && (_session?.isFieldWorker == true);
    if (isWorkerOnly) {
      await _reportViewModel.setTabActive(false);
      if (index != 0) {
        await _workerViewModel.setTabActive(false);
      } else if (!widget.skipHardwareInit) {
        await _workerViewModel.setTabActive(true);
      }
      return;
    }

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
          home: (!widget.skipAuthGate &&
                  widget.authService != null &&
                  _session == null)
              ? AuthScreen(
                  authService: widget.authService!,
                  onSignedIn: _onSessionChanged,
                  onWorkerLogin: _handleWorkerLogin,
                  onAuthorityLogin: _handleAuthorityLogin,
                )
              : _MainShell(
                  tabIndex: _tabIndex,
                  onTabSelected: _selectTab,
                  settings: _settings,
                  repository: widget.repository,
                  onSettingsChanged: (next) =>
                      setState(() => _settings = next),
                  reportViewModel: _reportViewModel,
                  trackViewModel: _trackViewModel,
                  workerViewModel: _workerViewModel,
                  adminViewModel: _adminViewModel,
                  onTrackReceipt: _handleTrackReceipt,
                  session: _session,
                  profileStream: _profileStream,
                  authService: widget.authService,
                  civicScoreService: widget.civicScoreService,
                  isFieldWorkerMode:
                      !widget.skipAuthGate && (_session?.isFieldWorker == true),
                  showAllRoleTabs:
                      widget.skipAuthGate || (_session?.isAuthorityAdmin == true),
                  onSignOut: _handleSignOut,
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
    this.session,
    this.profileStream,
    this.authService,
    this.civicScoreService,
    this.isFieldWorkerMode = false,
    this.showAllRoleTabs = false,
    this.onSignOut,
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
  final AuthUserSession? session;
  final Stream<CitizenUserProfile?>? profileStream;
  final FirebaseAuthService? authService;
  final CivicScoreFirestoreService? civicScoreService;
  final bool isFieldWorkerMode;
  final bool showAllRoleTabs;
  final Future<void> Function()? onSignOut;

  void _openCivicScoreSheet(
    BuildContext context,
    AuthUserSession activeSession,
    CitizenUserProfile? profile,
  ) {
    final auth = authService;
    if (auth == null) return;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => CivicScoreSheet(
          session: activeSession,
          profile: profile,
          authService: auth,
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    unawaited(
      showSettingsSheet(
        context: context,
        repository: repository,
        onSettingsChanged: onSettingsChanged,
        session: session,
        onSignOut: onSignOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return CivicWallpaperBackground(
      child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            titleSpacing: 14,
            title: const Row(
              children: [
                CivicPulseLogo(size: 38),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'CivicPulse',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              if (session != null && authService != null)
                StreamBuilder<CitizenUserProfile?>(
                  stream: profileStream,
                  builder: (context, snapshot) {
                    final profile = snapshot.data;
                    final label = session!.isAuthorityAdmin
                        ? 'Admin'
                        : session!.isFieldWorker
                        ? 'Worker'
                        : session!.isGuest
                        ? 'Guest'
                        : '${profile?.civicScore ?? 0} pts';
                    return Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: FilledButton.tonalIcon(
                        onPressed: () => _openCivicScoreSheet(
                          context,
                          session!,
                          profile,
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: Icon(
                          session!.isAuthorityAdmin
                              ? Icons.admin_panel_settings_outlined
                              : session!.isFieldWorker
                              ? Icons.engineering_rounded
                              : session!.isGuest
                              ? Icons.person_outline_rounded
                              : Icons.stars_rounded,
                          size: 18,
                        ),
                        label: Text(label),
                      ),
                    );
                  },
                ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: session != null
                    ? IconButton.filledTonal(
                        tooltip: 'Settings',
                        onPressed: () => _openSettings(context),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                        ),
                        icon: const Icon(Icons.settings_outlined, size: 22),
                      )
                    : FilledButton.tonalIcon(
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
            index: isFieldWorkerMode
                ? tabIndex.clamp(0, 1)
                : showAllRoleTabs
                ? tabIndex.clamp(0, 3)
                : tabIndex.clamp(0, 1),
            children: isFieldWorkerMode
                ? [
                    WorkerScreen(viewModel: workerViewModel),
                    if (tabIndex == 1)
                      WorkerMapScreen(
                        viewModel: workerViewModel,
                        onSelectTicket: (ticket) {
                          unawaited(workerViewModel.selectTicket(ticket));
                          onTabSelected(0);
                        },
                      )
                    else
                      const SizedBox.shrink(),
                  ]
                : [
                    ReportScreen(
                      viewModel: reportViewModel,
                      onTrackReceipt: onTrackReceipt,
                      onOpenSettings: () => _openSettings(context),
                    ),
                    TrackScreen(viewModel: trackViewModel),
                    if (showAllRoleTabs) ...[
                      WorkerScreen(viewModel: workerViewModel),
                      AdminScreen(viewModel: adminViewModel),
                    ],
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
              selectedIndex: isFieldWorkerMode
                  ? tabIndex.clamp(0, 1)
                  : showAllRoleTabs
                  ? tabIndex.clamp(0, 3)
                  : tabIndex.clamp(0, 1),
              onDestinationSelected: onTabSelected,
              destinations: isFieldWorkerMode
                  ? const [
                      NavigationDestination(
                        icon: Icon(Icons.engineering_outlined),
                        selectedIcon: Icon(Icons.engineering_rounded),
                        label: 'My Jobs',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.map_outlined),
                        selectedIcon: Icon(Icons.map_rounded),
                        label: 'Job Map',
                      ),
                    ]
                  : [
                      const NavigationDestination(
                        icon: Icon(Icons.add_a_photo_outlined),
                        selectedIcon: Icon(Icons.add_a_photo_rounded),
                        label: 'Report',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.fact_check_outlined),
                        selectedIcon: Icon(Icons.fact_check_rounded),
                        label: 'Track',
                      ),
                      if (showAllRoleTabs) ...const [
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
                    ],
            ),
          ),
        ),
    );
  }
}
