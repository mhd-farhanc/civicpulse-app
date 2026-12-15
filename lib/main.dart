import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/models/app_settings.dart';
import 'data/repositories/civicpulse_repository.dart';
import 'data/services/civicpulse_api_client.dart';
import 'data/services/location_service.dart';
import 'data/services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService();
  final initialSettings = await storage.loadSettings();
  final apiClient = CivicPulseApiClient(
    baseUrl: initialSettings.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : initialSettings.apiBaseUrl,
  );
  final repository = CivicPulseRepository(
    apiClient: apiClient,
    storage: storage,
    locationService: LocationService(),
  );

  runApp(
    CivicPulseApp(
      repository: repository,
      initialSettings: initialSettings,
    ),
  );
}
