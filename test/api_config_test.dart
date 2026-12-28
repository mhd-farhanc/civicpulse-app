import 'package:civicpulse_flutter/data/models/app_settings.dart';
import 'package:civicpulse_flutter/data/models/report_receipt.dart';
import 'package:civicpulse_flutter/data/models/worker_models.dart';
import 'package:civicpulse_flutter/data/repositories/civicpulse_repository.dart';
import 'package:civicpulse_flutter/data/services/civicpulse_api_client.dart';
import 'package:civicpulse_flutter/data/services/location_service.dart';
import 'package:civicpulse_flutter/data/services/storage_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Production API URL validation', () {
    test('accepts Render HTTPS deployment URLs', () {
      expect(
        validateApiBaseUrl(
          'https://civicpulse-service.onrender.com',
          requireProductionHttps: true,
        ),
        isNull,
      );
    });

    test('rejects localhost, 10.0.2.2, and LAN IPs in production mode', () {
      for (final badUrl in const [
        'http://localhost:8000',
        'https://localhost:8000',
        'http://10.0.2.2:8000',
        'https://10.0.2.2:8000',
        'http://192.168.1.20:8000',
        'https://192.168.1.20:8000',
        'https://10.0.0.5:8000',
        'https://172.16.0.10:8000',
        'http://civicpulse-service.onrender.com',
      ]) {
        expect(
          validateApiBaseUrl(badUrl, requireProductionHttps: true),
          isNotNull,
          reason: 'Expected $badUrl to be rejected in production mode',
        );
      }
    });
  });

  group('FastAPI response models', () {
    test('parses mobile report receipt', () {
      final receipt = ReportReceipt.fromJson({
        'report_id': 'a1b2c3d4-0000-0000-0000-000000000001',
        'latitude': 10.0159,
        'longitude': 76.3419,
        'gps_accuracy': 5.5,
        'status': 'Submitted',
        'upload_result': 'uploaded',
        'citizen_token': 'f' * 64,
      });
      expect(receipt.reportId, 'a1b2c3d4-0000-0000-0000-000000000001');
      expect(receipt.status, 'Submitted');
      expect(receipt.citizenToken, 'f' * 64);
    });

    test('parses worker ticket payload', () {
      final ticket = WorkerTicket.fromJson({
        'report_id': 'a1b2c3d4-0000-0000-0000-000000000001',
        'latitude': 10.0159,
        'longitude': 76.3419,
        'gps_accuracy': 6.0,
        'detection_confidence': 0.91,
        'status': 'In Progress',
        'uploaded_at': '2026-12-08T12:00:00Z',
        'image_url': '/api/reports/a1b2c3d4-0000-0000-0000-000000000001/image',
      });
      expect(ticket.status, 'In Progress');
      expect(ticket.uploadedAt.isUtc, isTrue);
    });
  });

  group('Settings persistence', () {
    test('persists API URL and display settings across app restarts', () async {
      SharedPreferences.setMockInitialValues({
        'settings_mobile_api_token': 'old-static-token-should-be-scrubbed',
      });
      final storageA = StorageService();
      final repoA = CivicPulseRepository(
        apiClient: CivicPulseApiClient(baseUrl: defaultApiBaseUrl),
        storage: storageA,
        locationService: LocationService(),
      );
      await repoA.initialize();
      await repoA.updateSettings(
        const AppSettings(
          apiBaseUrl: 'https://civicpulse-server.tail75987e.ts.net',
          themeMode: ThemeMode.dark,
          useDynamicColor: false,
          textScale: 1.3,
        ),
      );

      // Simulate cold restart with fresh StorageService & Repository instances.
      final storageB = StorageService();
      final repoB = CivicPulseRepository(
        apiClient: CivicPulseApiClient(baseUrl: defaultApiBaseUrl),
        storage: storageB,
        locationService: LocationService(),
      );
      final restored = await repoB.initialize();

      expect(restored.apiBaseUrl, 'https://civicpulse-server.tail75987e.ts.net');
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.textScale, 1.3);
    });

    test('migrates retired Render URL default and uses Tailscale server URL', () async {
      final defaults = AppSettings.defaults();
      expect(defaults.apiBaseUrl, 'https://civicpulse-server.tail75987e.ts.net');

      SharedPreferences.setMockInitialValues({
        'settings_api_base_url': 'https://civicpulse-website.onrender.com',
      });
      final migrated = await StorageService().loadSettings();
      expect(migrated.apiBaseUrl, 'https://civicpulse-server.tail75987e.ts.net');
    });
  });
}
