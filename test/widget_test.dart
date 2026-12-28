import 'package:civicpulse_flutter/app.dart';
import 'package:civicpulse_flutter/data/models/app_settings.dart';
import 'package:civicpulse_flutter/data/models/citizen_profile.dart';
import 'package:civicpulse_flutter/data/models/citizen_report_status.dart';
import 'package:civicpulse_flutter/data/models/dashboard_summary.dart';
import 'package:civicpulse_flutter/data/models/pothole_report.dart';
import 'package:civicpulse_flutter/data/models/worker_models.dart';
import 'package:civicpulse_flutter/data/repositories/civicpulse_repository.dart';
import 'package:civicpulse_flutter/data/services/civicpulse_api_client.dart';
import 'package:civicpulse_flutter/data/services/firebase_auth_service.dart';
import 'package:civicpulse_flutter/data/services/location_service.dart';
import 'package:civicpulse_flutter/data/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStorageService extends StorageService {
  AppSettings _settings = AppSettings.defaults();

  @override
  Future<AppSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<WorkerSession?> loadWorkerSession() async => _workerSession;

  WorkerSession? _workerSession;

  @override
  Future<void> saveWorkerSession(WorkerSession session) async {
    _workerSession = session;
  }

  @override
  Future<void> clearWorkerSession() async {
    _workerSession = null;
  }

  @override
  Future<List<SavedReceipt>> loadSavedReceipts() async => const [];
}

class _FakeApiClient extends CivicPulseApiClient {
  _FakeApiClient() : super(baseUrl: defaultApiBaseUrl);

  String? _loggedInAdmin;

  @override
  Future<void> ensurePersistentCookies() async {}

  @override
  Future<String?> checkAdminSession() async => _loggedInAdmin;

  @override
  Future<String> adminLogin({
    required String email,
    required String password,
  }) async {
    _loggedInAdmin = email;
    return email;
  }

  @override
  Future<void> adminLogout() async {
    _loggedInAdmin = null;
  }

  @override
  Future<DashboardSummary> getAdminDashboard() async =>
      const DashboardSummary.empty();

  @override
  Future<List<PotholeReport>> getAdminReports({
    String? status,
    String? search,
  }) async => const [];

  @override
  Future<List<WorkerProfile>> getAdminWorkers() async => const [];

  @override
  Future<WorkerSession> workerLogin({
    required String email,
    required String password,
  }) async {
    return WorkerSession(
      workerId: 'worker-1',
      email: email,
      name: 'Ramesh Crew',
      accessToken: 'worker-jwt-token',
    );
  }

  @override
  Future<List<WorkerTicket>> getWorkerTickets(
    String accessToken, {
    bool includeResolved = false,
  }) async => const [];
}

class _FakeAuthService extends FirebaseAuthService {
  _FakeAuthService({AuthUserSession? initialSession})
      : _currentSession = initialSession;

  AuthUserSession? _currentSession;

  @override
  AuthUserSession? get currentSession => _currentSession;

  @override
  Stream<AuthUserSession?> get sessionChanges => const Stream.empty();

  @override
  Future<AuthUserSession> signInAsGuest() async {
    const guest = AuthUserSession(
      uid: 'guest-1',
      isGuest: true,
      authProvider: 'anonymous',
      displayName: 'Guest Citizen',
      email: '',
    );
    _currentSession = guest;
    return guest;
  }

  @override
  Future<void> signOut() async {
    _currentSession = null;
  }
}

void main() {
  testWidgets('CivicPulse shell renders all four roles and opens settings', (
    WidgetTester tester,
  ) async {
    final repository = CivicPulseRepository(
      apiClient: _FakeApiClient(),
      storage: _FakeStorageService(),
      locationService: LocationService(),
    );

    await tester.pumpWidget(
      CivicPulseApp(
        repository: repository,
        initialSettings: AppSettings.defaults(),
        skipHardwareInit: true,
        skipAuthGate: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CivicPulse'), findsOneWidget);
    expect(find.text('1. Photo'), findsOneWidget);
    expect(find.text('2. Check'), findsOneWidget);
    expect(find.text('3. Send'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Worker'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Getting camera ready…'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Getting camera ready…'), findsOneWidget);

    await tester.tap(find.text('Track'));
    await tester.pumpAndSettle();
    expect(find.text('Check a report'), findsOneWidget);

    await tester.tap(find.text('Worker'));
    await tester.pumpAndSettle();
    expect(find.text('Field worker sign in'), findsOneWidget);

    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Admin console sign in'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Connection & Settings'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Text Size'), findsOneWidget);
  });

  testWidgets('Auth screen offers Google, Email/Password, and Guest login', (
    WidgetTester tester,
  ) async {
    final repository = CivicPulseRepository(
      apiClient: _FakeApiClient(),
      storage: _FakeStorageService(),
      locationService: LocationService(),
    );
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      CivicPulseApp(
        repository: repository,
        initialSettings: AppSettings.defaults(),
        authService: authService,
        skipHardwareInit: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google (Gmail)'), findsOneWidget);
    expect(find.text('Sign In with Email'), findsOneWidget);
    expect(find.text('Continue as Guest'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Continue as Guest'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue as Guest'));
    await tester.pumpAndSettle();

    expect(find.text('1. Photo'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Worker'), findsNothing);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('Authority Admin login unlocks Worker and Admin tabs', (
    WidgetTester tester,
  ) async {
    final repository = CivicPulseRepository(
      apiClient: _FakeApiClient(),
      storage: _FakeStorageService(),
      locationService: LocationService(),
    );
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      CivicPulseApp(
        repository: repository,
        initialSettings: AppSettings.defaults(),
        authService: authService,
        skipHardwareInit: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Staff'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();

    expect(
      find.text('Authority Admin sign-in unlocks Operations, Worker & Admin tabs.'),
      findsOneWidget,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'authority@localbody.gov.in');
    await tester.enterText(fields.at(1), 'secret-admin-pass');
    await tester.tap(find.text('Sign In as Authority Admin'));
    await tester.pumpAndSettle();

    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Worker'), findsOneWidget);
    expect(find.text('Admin'), findsNWidgets(2));
  });

  testWidgets('Field Worker login opens dedicated Worker workspace window', (
    WidgetTester tester,
  ) async {
    final repository = CivicPulseRepository(
      apiClient: _FakeApiClient(),
      storage: _FakeStorageService(),
      locationService: LocationService(),
    );
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      CivicPulseApp(
        repository: repository,
        initialSettings: AppSettings.defaults(),
        authService: authService,
        skipHardwareInit: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Staff'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Field Worker sign-in opens your dedicated repair queue & proof camera.',
      ),
      findsOneWidget,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'ramesh@localbody.gov.in');
    await tester.enterText(fields.at(1), 'worker-pass-123');
    await tester.scrollUntilVisible(
      find.text('Open Worker Workspace'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Open Worker Workspace'));
    await tester.pumpAndSettle();

    expect(find.text('My Jobs'), findsOneWidget);
    expect(find.text('Job Map'), findsOneWidget);
    expect(find.text('Ramesh Crew'), findsOneWidget);
    expect(find.text('Report'), findsNothing);
    expect(find.text('Track'), findsNothing);
    expect(find.text('Admin'), findsNothing);

    // Role sheet should not contain Sign Out anymore.
    await tester.tap(find.text('Worker'));
    await tester.pumpAndSettle();
    expect(find.text('Field Crew Workspace'), findsOneWidget);
    expect(find.text('Sign Out'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Settings sheet owns Account & Sign Out and returns to AuthScreen cleanly.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Sign Out'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Account'), findsOneWidget);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google (Gmail)'), findsOneWidget);
  });
}
