import 'dart:io';
import 'dart:typed_data';

import 'package:geolocator/geolocator.dart';

import '../models/app_settings.dart';
import '../models/citizen_profile.dart';
import '../models/citizen_report_status.dart';
import '../models/dashboard_summary.dart';
import '../models/pothole_report.dart';
import '../models/report_receipt.dart';
import '../models/worker_models.dart';
import '../services/civicpulse_api_client.dart';
import '../services/location_service.dart';
import '../services/storage_service.dart';

/// Single source of truth coordinating CivicPulse API, storage, and location.
class CivicPulseRepository {
  CivicPulseRepository({
    required CivicPulseApiClient apiClient,
    required this._storage,
    required LocationService locationService,
  }) : _api = apiClient,
       _location = locationService;

  final CivicPulseApiClient _api;
  final StorageService _storage;
  final LocationService _location;

  AppSettings _settings = AppSettings.defaults();
  AppSettings get settings => _settings;

  Future<AppSettings> initialize() async {
    _settings = await _storage.loadSettings();
    _api.updateBaseUrl(_settings.apiBaseUrl);
    await _api.ensurePersistentCookies();
    return _settings;
  }

  Future<AppSettings> updateSettings(AppSettings next) async {
    _settings = next;
    _api.updateBaseUrl(next.apiBaseUrl);
    await _storage.saveSettings(next);
    return _settings;
  }

  Future<void> setIdTokenProvider(
    Future<String?> Function({bool forceRefresh})? provider,
  ) async {
    _api.setIdTokenProvider(provider);
  }

  Future<ConnectionDiagnostics> testConnection({String? overrideUrl}) {
    if (overrideUrl != null && overrideUrl.trim().isNotEmpty) {
      _api.updateBaseUrl(overrideUrl);
    }
    return _api.testConnection();
  }

  Future<Position> acquireVerifiedPosition({String? deniedReason}) {
    return _location.acquireVerifiedPosition(
      deniedReason:
          deniedReason ??
          'Location permission was denied. Allow location to attach coordinates.',
    );
  }

  Future<ReportReceipt> uploadCitizenReport({
    required File photo,
    required double latitude,
    required double longitude,
    required double gpsAccuracy,
    required DateTime capturedAt,
    required double detectionConfidence,
    required String deviceReportId,
    required String receiptToken,
    required void Function(double progress) onProgress,
    String description = '',
    List<ExtraAnglePhoto> extraAngles = const [],
    AuthUserSession? session,
    int civicScoreAwarded = 0,
  }) async {
    final receipt = await _api.uploadReport(
      photo: photo,
      latitude: latitude,
      longitude: longitude,
      gpsAccuracy: gpsAccuracy,
      capturedAt: capturedAt,
      detectionConfidence: detectionConfidence,
      deviceReportId: deviceReportId,
      receiptToken: receiptToken,
      onProgress: onProgress,
      description: description,
      extraAngles: extraAngles,
      session: session,
      civicScoreAwarded: civicScoreAwarded,
    );
    await _storage.addSavedReceipt(
      SavedReceipt(
        reportId: receipt.reportId,
        citizenToken: receipt.citizenToken,
        latitude: receipt.latitude,
        longitude: receipt.longitude,
        createdAt: capturedAt,
      ),
    );
    return receipt;
  }

  Future<List<SavedReceipt>> loadSavedReceipts() =>
      _storage.loadSavedReceipts();

  Future<CitizenReportStatus> checkCitizenReport({
    required String reportId,
    required String receiptToken,
  }) {
    return _api.checkCitizenReport(
      reportId: reportId,
      receiptToken: receiptToken,
    );
  }

  Future<Uint8List> fetchCitizenResolutionImage({
    required String reportId,
    required String receiptToken,
  }) {
    return _api.fetchCitizenResolutionImage(
      reportId: reportId,
      receiptToken: receiptToken,
    );
  }

  // Worker
  Future<WorkerSession?> loadWorkerSession() => _storage.loadWorkerSession();

  Future<WorkerSession> workerLogin({
    required String email,
    required String password,
  }) async {
    final session = await _api.workerLogin(email: email, password: password);
    await _storage.saveWorkerSession(session);
    return session;
  }

  Future<void> workerLogout() => _storage.clearWorkerSession();

  Future<WorkerSession?> checkWorkerSession(String accessToken) =>
      _api.checkWorkerSession(accessToken);

  Future<List<WorkerTicket>> getWorkerTickets(
    String accessToken, {
    bool includeResolved = false,
  }) => _api.getWorkerTickets(accessToken, includeResolved: includeResolved);

  Future<Uint8List> fetchWorkerImage(
    String accessToken,
    String relativeOrFullPath,
  ) => _api.fetchWorkerImage(accessToken, relativeOrFullPath);

  Future<void> resolveWorkerTicket({
    required String accessToken,
    required String reportId,
    required File photo,
    required double latitude,
    required double longitude,
    required double gpsAccuracy,
    required DateTime capturedAt,
  }) {
    return _api.resolveTicket(
      accessToken: accessToken,
      reportId: reportId,
      photo: photo,
      latitude: latitude,
      longitude: longitude,
      gpsAccuracy: gpsAccuracy,
      capturedAt: capturedAt,
    );
  }

  // Admin
  Future<String?> checkAdminSession() => _api.checkAdminSession();

  Future<String> adminLogin({
    required String email,
    required String password,
  }) => _api.adminLogin(email: email, password: password);

  Future<void> adminLogout() => _api.adminLogout();

  Future<DashboardSummary> getAdminDashboard() => _api.getAdminDashboard();

  Future<List<PotholeReport>> getAdminReports({
    String? status,
    String? search,
  }) => _api.getAdminReports(status: status, search: search);

  Future<List<WorkerProfile>> getAdminWorkers() => _api.getAdminWorkers();

  Future<PotholeReport> assignReportToWorker({
    required String reportId,
    required String workerId,
  }) => _api.assignReportToWorker(reportId: reportId, workerId: workerId);

  Future<PotholeReport> updateReportStatus({
    required String reportId,
    required String status,
  }) => _api.updateReportStatus(reportId: reportId, status: status);

  Future<Uint8List> fetchAdminImage(String url) => _api.fetchAdminImage(url);
}
