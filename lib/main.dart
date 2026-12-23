import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/models/app_settings.dart';
import 'data/repositories/civicpulse_repository.dart';
import 'data/services/civic_score_firestore_service.dart';
import 'data/services/civicpulse_api_client.dart';
import 'data/services/firebase_auth_service.dart';
import 'data/services/location_service.dart';
import 'data/services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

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
  final authService = FirebaseAuthService();
  final civicScoreService = CivicScoreFirestoreService();
  await repository.setIdTokenProvider(authService.getIdToken);

  runApp(
    CivicPulseApp(
      repository: repository,
      initialSettings: initialSettings,
      authService: authService,
      civicScoreService: civicScoreService,
    ),
  );
}
