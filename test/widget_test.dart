import 'package:civicpulse_flutter/app.dart';
import 'package:civicpulse_flutter/data/models/app_settings.dart';
import 'package:civicpulse_flutter/data/models/citizen_report_status.dart';
import 'package:civicpulse_flutter/data/models/worker_models.dart';
import 'package:civicpulse_flutter/data/repositories/civicpulse_repository.dart';
import 'package:civicpulse_flutter/data/services/civicpulse_api_client.dart';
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
  Future<WorkerSession?> loadWorkerSession() async => null;

  @override
  Future<List<SavedReceipt>> loadSavedReceipts() async => const [];
}

class _FakeApiClient extends CivicPulseApiClient {
  _FakeApiClient() : super(baseUrl: defaultApiBaseUrl);

  @override
  Future<void> ensurePersistentCookies() async {}

  @override
  Future<String?> checkAdminSession() async => null;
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
}
