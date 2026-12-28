import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import '../models/citizen_profile.dart';
import '../models/citizen_report_status.dart';
import '../models/dashboard_summary.dart';
import '../models/pothole_report.dart';
import '../models/report_receipt.dart';
import '../models/worker_models.dart';
import 'pothole_detector.dart';

/// Exception surfaced for CivicPulse backend validation or transport errors.
class CivicPulseApiException implements Exception {
  const CivicPulseApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isAuthError => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// Result of testing connectivity and optional mobile token against backend.
class ConnectionDiagnostics {
  const ConnectionDiagnostics({
    required this.serverHealthy,
    required this.latencyMs,
    this.mobileTokenValid,
    this.message = '',
  });

  final bool serverHealthy;
  final int latencyMs;
  final bool? mobileTokenValid;
  final String message;
}

/// HTTP client covering Mobile, Citizen, Worker, and Admin CivicPulse APIs.
class CivicPulseApiClient {
  CivicPulseApiClient({required String baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl: _normalizeBaseUrl(baseUrl),
          connectTimeout: const Duration(seconds: 45),
          sendTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 45),
        ),
      ),
      _cookieJar = CookieJar() {
    _dio.interceptors.add(CookieManager(_cookieJar));
  }

  final Dio _dio;
  CookieJar _cookieJar;
  bool _cookieJarInitialized = false;
  Future<String?> Function({bool forceRefresh})? _idTokenProvider;

  void setIdTokenProvider(
    Future<String?> Function({bool forceRefresh})? provider,
  ) {
    _idTokenProvider = provider;
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  /// Initializes persistent cookie storage for Admin sessions.
  Future<void> ensurePersistentCookies() async {
    if (_cookieJarInitialized) return;
    _cookieJarInitialized = true;
    try {
      final dir = await getApplicationSupportDirectory();
      final cookieDir = Directory('${dir.path}${Platform.pathSeparator}cookies');
      await cookieDir.create(recursive: true);
      final persistent = PersistCookieJar(
        storage: FileStorage(cookieDir.path),
      );
      _dio.interceptors.removeWhere((item) => item is CookieManager);
      _cookieJar = persistent;
      _dio.interceptors.add(CookieManager(persistent));
    } catch (_) {
      // Fallback gracefully to in-memory CookieJar (e.g. in widget tests).
    }
  }

  void updateBaseUrl(String baseUrl) {
    _dio.options.baseUrl = _normalizeBaseUrl(baseUrl);
  }

  void _validateConfiguredUrl() {
    final issue = validateApiBaseUrl(
      _dio.options.baseUrl,
      requireProductionHttps: kReleaseMode,
    );
    if (issue != null) {
      throw CivicPulseApiException(issue);
    }
  }

  Never _rethrowDio(DioException error, String fallback) {
    final serverDetail = error.response?.data;
    final code = error.response?.statusCode;
    if (serverDetail is Map && serverDetail['detail'] is String) {
      throw CivicPulseApiException(
        serverDetail['detail'] as String,
        statusCode: code,
      );
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.error is SocketException) {
      throw CivicPulseApiException(
        'Offline or unable to reach CivicPulse at ${_dio.options.baseUrl}. Check your internet connection and retry.',
        statusCode: code,
      );
    }
    throw CivicPulseApiException(error.message ?? fallback, statusCode: code);
  }

  Future<Uint8List> _prepareJpegBytes(File photo) async {
    final decoded = img.decodeImage(await photo.readAsBytes());
    if (decoded == null) {
      throw const CivicPulseApiException(
        'The captured photo could not be prepared for upload. Retake it and try again.',
      );
    }
    final oriented = img.bakeOrientation(decoded);
    final maxDimension = oriented.width > oriented.height
        ? oriented.width
        : oriented.height;
    final uploadImage = maxDimension > 2048
        ? img.copyResize(
            oriented,
            width: oriented.width >= oriented.height ? 2048 : null,
            height: oriented.height > oriented.width ? 2048 : null,
          )
        : oriented;
    return Uint8List.fromList(img.encodeJpg(uploadImage, quality: 85));
  }

  // ---------------------------------------------------------------------------
  // Health & Diagnostics
  // ---------------------------------------------------------------------------

  Future<ConnectionDiagnostics> testConnection() async {
    _validateConfiguredUrl();
    final stopwatch = Stopwatch()..start();
    try {
      await _dio.get<Map<String, dynamic>>('/api/health');
      stopwatch.stop();
      bool? sessionValid;
      var note = 'Server is reachable (${stopwatch.elapsedMilliseconds} ms).';
      final idToken = await _idTokenProvider?.call();
      await ensurePersistentCookies();
      try {
        await _dio.post<Map<String, dynamic>>(
          '/api/mobile/auth/check',
          options: idToken != null && idToken.trim().isNotEmpty
              ? Options(
                  headers: {'Authorization': 'Bearer ${idToken.trim()}'},
                )
              : null,
        );
        sessionValid = true;
        note = 'Server healthy & active sign-in session verified.';
      } on DioException catch (err) {
        sessionValid = false;
        final code = err.response?.statusCode;
        note = code == 401
            ? 'Server reachable. Sign in to enable report uploads.'
            : 'Server reachable, session check failed.';
      }
      return ConnectionDiagnostics(
        serverHealthy: true,
        latencyMs: stopwatch.elapsedMilliseconds,
        mobileTokenValid: sessionValid,
        message: note,
      );
    } on DioException catch (error) {
      stopwatch.stop();
      _rethrowDio(error, 'Health check failed.');
    }
  }

  // ---------------------------------------------------------------------------
  // Citizen Report Upload & Status Tracking
  // ---------------------------------------------------------------------------

  Future<ReportReceipt> uploadReport({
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
    _validateConfiguredUrl();
    await ensurePersistentCookies();

    Future<FormData> buildFormData(Uint8List uploadBytes) async {
      final isGuest = session?.isGuest ?? true;
      final formData = FormData.fromMap({
        'image': MultipartFile.fromBytes(
          uploadBytes,
          filename: 'pothole_$deviceReportId.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'gps_accuracy': gpsAccuracy.toString(),
        'captured_at': capturedAt.toUtc().toIso8601String(),
        'detection_confidence': detectionConfidence.toStringAsFixed(6),
        'detection_model': PotholeDetector.modelId,
        'device_report_id': deviceReportId,
        'receipt_token': receiptToken,
        'description': description.trim(),
        'reporter_uid': session?.uid ?? '',
        'reporter_name': session?.displayName ?? '',
        'reporter_email': session?.email ?? '',
        'reporter_provider': session?.authProvider ?? '',
        'reporter_is_guest': isGuest.toString(),
        'civic_score_awarded':
            (isGuest ? 0 : civicScoreAwarded.clamp(0, 25)).toString(),
      });

      final limitedExtras = extraAngles.take(CivicScoreRules.maxExtraAngles);
      var extraIndex = 0;
      for (final angle in limitedExtras) {
        final file = File(angle.localPath);
        if (!file.existsSync()) continue;
        final extraBytes = await _prepareJpegBytes(file);
        formData.files.add(
          MapEntry(
            'extra_images',
            MultipartFile.fromBytes(
              extraBytes,
              filename: 'extra_${deviceReportId}_$extraIndex.jpg',
              contentType: DioMediaType('image', 'jpeg'),
            ),
          ),
        );
        formData.fields.add(MapEntry('extra_image_labels', angle.label));
        extraIndex++;
      }
      return formData;
    }

    try {
      final uploadBytes = await _prepareJpegBytes(photo);
      var idToken = await _idTokenProvider?.call();
      Response<Map<String, dynamic>> response;
      try {
        response = await _dio.post<Map<String, dynamic>>(
          '/api/mobile/reports',
          data: await buildFormData(uploadBytes),
          options: idToken != null && idToken.trim().isNotEmpty
              ? Options(
                  headers: {'Authorization': 'Bearer ${idToken.trim()}'},
                )
              : null,
          onSendProgress: (sent, total) {
            if (total > 0) onProgress(sent / total);
          },
        );
      } on DioException catch (error) {
        if (error.response?.statusCode == 401 && _idTokenProvider != null) {
          idToken = await _idTokenProvider!.call(forceRefresh: true);
          if (idToken != null && idToken.trim().isNotEmpty) {
            response = await _dio.post<Map<String, dynamic>>(
              '/api/mobile/reports',
              data: await buildFormData(uploadBytes),
              options: Options(
                headers: {'Authorization': 'Bearer ${idToken.trim()}'},
              ),
              onSendProgress: (sent, total) {
                if (total > 0) onProgress(sent / total);
              },
            );
          } else {
            rethrow;
          }
        } else {
          rethrow;
        }
      }
      final data = response.data;
      if (data == null) {
        throw const CivicPulseApiException(
          'The server returned an empty upload response.',
        );
      }
      return ReportReceipt.fromJson(data);
    } on DioException catch (error) {
      _rethrowDio(error, 'Report upload failed. Please retry.');
    } on FormatException catch (error) {
      throw CivicPulseApiException(error.message);
    } on TypeError {
      throw const CivicPulseApiException(
        'The server response did not match the report API contract.',
      );
    }
  }

  Future<CitizenReportStatus> checkCitizenReport({
    required String reportId,
    required String receiptToken,
  }) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/citizen/reports/${Uri.encodeComponent(reportId.trim())}',
        options: Options(
          headers: {'Authorization': 'Bearer ${receiptToken.trim()}'},
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const CivicPulseApiException('Empty status response.');
      }
      return CitizenReportStatus.fromJson(data);
    } on DioException catch (error) {
      _rethrowDio(error, 'Unable to check this receipt.');
    }
  }

  Future<Uint8List> fetchCitizenResolutionImage({
    required String reportId,
    required String receiptToken,
  }) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.get<List<int>>(
        '/api/citizen/reports/${Uri.encodeComponent(reportId.trim())}/resolution-image',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Authorization': 'Bearer ${receiptToken.trim()}'},
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const CivicPulseApiException('Resolution photo unavailable.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      _rethrowDio(error, 'Resolution photo unavailable.');
    }
  }

  // ---------------------------------------------------------------------------
  // Field Worker Endpoints
  // ---------------------------------------------------------------------------

  Future<WorkerSession> workerLogin({
    required String email,
    required String password,
  }) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/worker/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = response.data;
      if (data == null) {
        throw const CivicPulseApiException(
          'The server returned an empty login response.',
        );
      }
      return WorkerSession(
        workerId: data['worker_id'] as String,
        email: data['email'] as String,
        name: data['name'] as String,
        accessToken: data['access_token'] as String,
      );
    } on DioException catch (error) {
      _rethrowDio(error, 'Worker login failed. Please retry.');
    }
  }

  Future<WorkerSession?> checkWorkerSession(String accessToken) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/worker/auth/me',
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );
      final data = response.data;
      if (data == null || data['worker_id'] == null) {
        return null;
      }
      return WorkerSession(
        workerId: data['worker_id'] as String,
        email: data['email'] as String,
        name: data['name'] as String,
        accessToken: accessToken,
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        return null;
      }
      rethrow;
    }
  }

  Future<List<WorkerTicket>> getWorkerTickets(
    String accessToken, {
    bool includeResolved = false,
  }) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/worker/reports',
        queryParameters: includeResolved ? {'include_resolved': 'true'} : null,
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );
      return (response.data ?? const [])
          .map((item) => WorkerTicket.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (error) {
      _rethrowDio(error, 'Could not load assigned tickets.');
    }
  }

  Future<Uint8List> fetchWorkerImage(
    String accessToken,
    String relativeOrFullPath,
  ) async {
    _validateConfiguredUrl();
    try {
      final response = await _dio.get<List<int>>(
        relativeOrFullPath,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const CivicPulseApiException('Image unavailable.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      _rethrowDio(error, 'Image unavailable.');
    }
  }

  Future<void> resolveTicket({
    required String accessToken,
    required String reportId,
    required File photo,
    required double latitude,
    required double longitude,
    required double gpsAccuracy,
    required DateTime capturedAt,
  }) async {
    _validateConfiguredUrl();
    try {
      final uploadBytes = await _prepareJpegBytes(photo);
      await _dio.post<Map<String, dynamic>>(
        '/api/worker/reports/$reportId/resolve',
        data: FormData.fromMap({
          'image': MultipartFile.fromBytes(
            uploadBytes,
            filename: 'resolution_$reportId.jpg',
            contentType: DioMediaType('image', 'jpeg'),
          ),
          'latitude': latitude.toString(),
          'longitude': longitude.toString(),
          'gps_accuracy': gpsAccuracy.toString(),
          'captured_at': capturedAt.toUtc().toIso8601String(),
        }),
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );
    } on DioException catch (error) {
      _rethrowDio(error, 'Completion upload failed. Please retry.');
    }
  }

  // ---------------------------------------------------------------------------
  // Admin Operations Endpoints (HttpOnly JWT cookie via CookieManager)
  // ---------------------------------------------------------------------------

  Future<String> adminLogin({
    required String email,
    required String password,
  }) async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/admin/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      final data = response.data;
      if (data == null || data['email'] == null) {
        throw const CivicPulseApiException('Invalid admin login response.');
      }
      return data['email'] as String;
    } on DioException catch (error) {
      _rethrowDio(error, 'Admin sign-in failed.');
    }
  }

  Future<String?> checkAdminSession() async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/admin/auth/me',
      );
      return response.data?['email'] as String?;
    } on DioException {
      return null;
    }
  }

  Future<void> adminLogout() async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      await _dio.post<void>('/api/admin/auth/logout');
    } catch (_) {
      // Clear local cookies regardless of network reachability.
    } finally {
      await _cookieJar.deleteAll();
    }
  }

  Future<DashboardSummary> getAdminDashboard() async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/admin/dashboard',
      );
      return DashboardSummary.fromJson(response.data ?? const {});
    } on DioException catch (error) {
      _rethrowDio(error, 'Could not load dashboard summary.');
    }
  }

  Future<List<PotholeReport>> getAdminReports({
    String? status,
    String? search,
  }) async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      final response = await _dio.get<List<dynamic>>(
        '/api/reports',
        queryParameters: queryParams.isEmpty ? null : queryParams,
      );
      return (response.data ?? const [])
          .map((item) => PotholeReport.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (error) {
      _rethrowDio(error, 'Could not load reports.');
    }
  }

  Future<List<WorkerProfile>> getAdminWorkers() async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.get<List<dynamic>>('/api/admin/workers');
      return (response.data ?? const [])
          .map((item) => WorkerProfile.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (error) {
      _rethrowDio(error, 'Could not load workers.');
    }
  }

  Future<PotholeReport> assignReportToWorker({
    required String reportId,
    required String workerId,
  }) async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/admin/reports/$reportId/assignment',
        data: {'worker_id': workerId},
      );
      return PotholeReport.fromJson(response.data!);
    } on DioException catch (error) {
      _rethrowDio(error, 'Worker assignment failed.');
    }
  }

  Future<PotholeReport> updateReportStatus({
    required String reportId,
    required String status,
  }) async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/admin/reports/$reportId/status',
        data: {'status': status},
      );
      return PotholeReport.fromJson(response.data!);
    } on DioException catch (error) {
      _rethrowDio(error, 'Status update failed.');
    }
  }

  Future<Uint8List> fetchAdminImage(String relativeOrFullPath) async {
    _validateConfiguredUrl();
    await ensurePersistentCookies();
    try {
      final response = await _dio.get<List<int>>(
        relativeOrFullPath,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const CivicPulseApiException('Image unavailable.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      _rethrowDio(error, 'Image unavailable.');
    }
  }
}
