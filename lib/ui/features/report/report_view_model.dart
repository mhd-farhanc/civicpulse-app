import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../../../data/models/citizen_profile.dart';
import '../../../data/models/report_receipt.dart';
import '../../../data/repositories/civicpulse_repository.dart';
import '../../../data/services/camera_session_manager.dart';
import '../../../data/services/civic_score_firestore_service.dart';
import '../../../data/services/location_service.dart';
import '../../../data/services/pothole_detector.dart';

String _newCitizenToken() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Manages camera-only pothole capture, on-device AI verification, GPS, and upload.
class ReportViewModel extends ChangeNotifier {
  ReportViewModel({
    required this._repository,
    required this._cameraManager,
    PotholeDetector? detector,
    this.civicScoreService,
    this.sessionProvider,
    this.onReceiptCreated,
  }) : _detector = detector ?? PotholeDetector();

  final CivicPulseRepository _repository;
  final CameraSessionManager _cameraManager;
  final PotholeDetector _detector;
  final Uuid _uuid = const Uuid();
  final CivicScoreFirestoreService? civicScoreService;
  final AuthUserSession? Function()? sessionProvider;
  final void Function(ReportReceipt receipt)? onReceiptCreated;

  CameraController? _camera;
  CameraController? get camera => _camera;

  FlashMode _flashMode = FlashMode.off;
  FlashMode get flashMode => _flashMode;

  File? _photo;
  File? get photo => _photo;

  DateTime? _capturedAt;
  String? _deviceReportId;
  String? _citizenToken;

  PotholeDetection? _detection;
  PotholeDetection? get detection => _detection;

  Position? _position;
  Position? get position => _position;

  ReportReceipt? _receipt;
  ReportReceipt? get receipt => _receipt;

  final List<ExtraAnglePhoto> _extraAngles = <ExtraAnglePhoto>[];
  List<ExtraAnglePhoto> get extraAngles => List.unmodifiable(_extraAngles);

  String _description = '';
  String get description => _description;

  bool _capturingExtraAngle = false;
  bool get capturingExtraAngle => _capturingExtraAngle;

  String _pendingAngleLabel = 'Side angle';
  String get pendingAngleLabel => _pendingAngleLabel;

  CivicScoreAward? _lastAward;
  CivicScoreAward? get lastAward => _lastAward;

  String? _scoreSyncWarning;
  String? get scoreSyncWarning => _scoreSyncWarning;

  String? _cameraError;
  String? get cameraError => _cameraError;

  String? _modelError;
  String? get modelError => _modelError;

  String? _actionError;
  String? get actionError => _actionError;

  bool _modelLoading = true;
  bool get modelLoading => _modelLoading;

  bool _cameraLoading = true;
  bool get cameraLoading => _cameraLoading;

  bool _processing = false;
  bool get processing => _processing;

  bool _uploading = false;
  bool get uploading => _uploading;

  double _uploadProgress = 0;
  double get uploadProgress => _uploadProgress;

  bool _tabActive = true;
  bool _disposed = false;

  bool get canCapture =>
      _camera?.value.isInitialized == true &&
      !_cameraLoading &&
      !_modelLoading &&
      _modelError == null &&
      !_processing;

  bool get canUpload =>
      _photo != null &&
      _detection?.accepted == true &&
      _position != null &&
      _receipt == null &&
      !_processing &&
      !_capturingExtraAngle &&
      !_uploading;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    await Future.wait([_initializeDetector(), initializeCamera()]);
  }

  Future<void> _initializeDetector() async {
    try {
      await _detector.initialize();
      _modelLoading = false;
      _modelError = null;
    } catch (error) {
      _modelLoading = false;
      _modelError = 'Could not load the bundled pothole model: $error';
    }
    _notify();
  }

  Future<void> initializeCamera() async {
    if (_disposed || !_tabActive || _photo != null) return;
    _cameraLoading = true;
    _cameraError = null;
    _notify();

    try {
      final controller = await _cameraManager.acquire(
        this,
        flashMode: _flashMode,
      );
      if (_disposed || !_tabActive || _photo != null) {
        if (_disposed || !_tabActive) {
          await _cameraManager.release(this);
        }
        _camera = null;
        _cameraLoading = false;
        _notify();
        return;
      }
      _camera = controller;
      _cameraLoading = false;
      _cameraError = null;
    } on CameraException catch (error) {
      _camera = null;
      _cameraLoading = false;
      _cameraError = _friendlyCameraError(error);
    } catch (error) {
      _camera = null;
      _cameraLoading = false;
      _cameraError = 'Could not start the camera: $error';
    }
    _notify();
  }

  String _friendlyCameraError(CameraException error) {
    if (error.code == 'CameraAccessDenied' ||
        error.code == 'CameraAccessDeniedWithoutPrompt') {
      return 'Camera permission is needed to capture a pothole. Enable camera access in Android settings.';
    }
    return error.description ?? 'Camera unavailable (${error.code}).';
  }

  Future<void> cycleFlashMode() async {
    final controller = _camera;
    if (controller == null || !controller.value.isInitialized) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    try {
      await _cameraManager.setFlashMode(this, next);
      _flashMode = next;
      _notify();
    } catch (_) {
      // Unsupported flash mode on this hardware.
    }
  }

  Future<void> setTabActive(bool active) async {
    if (_tabActive == active) return;
    _tabActive = active;
    if (!active) {
      _camera = null;
      _notify();
      await _cameraManager.release(this);
    } else if (_photo == null || _capturingExtraAngle) {
      await initializeCamera();
    }
  }

  Future<void> handleLifecycleChange(bool paused) async {
    if (paused) {
      _camera = null;
      _notify();
      await _cameraManager.release(this);
    } else if (_tabActive && (_photo == null || _capturingExtraAngle)) {
      await initializeCamera();
    }
  }

  void setDescription(String value) {
    _description = value;
    _notify();
  }

  Future<void> startExtraAngleCapture({String label = 'Side angle'}) async {
    if (_processing ||
        _uploading ||
        _receipt != null ||
        _detection?.accepted != true ||
        _extraAngles.length >= CivicScoreRules.maxExtraAngles) {
      return;
    }
    _pendingAngleLabel = label;
    _capturingExtraAngle = true;
    _actionError = null;
    _notify();
    if (_camera == null || _camera?.value.isInitialized != true) {
      await initializeCamera();
    }
  }

  void cancelExtraAngleCapture() {
    if (!_capturingExtraAngle) return;
    _capturingExtraAngle = false;
    _notify();
  }

  Future<void> captureExtraAnglePhoto() async {
    if (!_capturingExtraAngle ||
        _processing ||
        _extraAngles.length >= CivicScoreRules.maxExtraAngles) {
      return;
    }
    _processing = true;
    _actionError = null;
    _notify();
    try {
      final image = await _cameraManager.takePicture(
        this,
        flashMode: _flashMode,
      );
      _camera = _cameraManager.controllerFor(this);
      _extraAngles.add(
        ExtraAnglePhoto(
          label: _pendingAngleLabel,
          localPath: image.path,
          capturedAtUtc: DateTime.now().toUtc(),
        ),
      );
      _capturingExtraAngle = false;
    } catch (error) {
      _actionError = 'Could not take angle photo: $error';
    } finally {
      _processing = false;
      _notify();
    }
  }

  void removeExtraAngle(int index) {
    if (index < 0 || index >= _extraAngles.length || _uploading) return;
    _extraAngles.removeAt(index);
    _notify();
  }

  Future<void> captureAndDetect() async {
    if (!canCapture) return;

    _processing = true;
    _actionError = null;
    _photo = null;
    _position = null;
    _detection = null;
    _receipt = null;
    _notify();

    try {
      final image = await _cameraManager.takePicture(
        this,
        flashMode: _flashMode,
      );
      _camera = _cameraManager.controllerFor(this);
      final capturedAt = DateTime.now().toUtc();
      final photo = File(image.path);
      final reportId = _uuid.v4();

      _photo = photo;
      _capturedAt = capturedAt;
      _deviceReportId = reportId;
      _citizenToken = _newCitizenToken();
      _notify();

      final detection = await _detector.detect(photo);
      _detection = detection;
      if (!detection.accepted) {
        _actionError =
            'No pothole reached the 70% detection threshold. Retake a clear road photo to try again.';
        _notify();
        return;
      }
      _notify();

      final position = await _repository.acquireVerifiedPosition(
        deniedReason:
            'Location permission was denied. Allow location to attach coordinates to this report.',
      );
      _position = position;
      _actionError = null;
    } on LocationRequirementException catch (error) {
      _actionError = error.message;
    } catch (error) {
      _actionError = 'Capture or detection failed: $error';
    } finally {
      _processing = false;
      _notify();
    }
  }

  Future<void> retryGps() async {
    if (_processing || _detection?.accepted != true) return;
    _processing = true;
    _actionError = null;
    _notify();

    try {
      _position = await _repository.acquireVerifiedPosition(
        deniedReason:
            'Location permission was denied. Allow location to attach coordinates to this report.',
      );
      _actionError = null;
    } on LocationRequirementException catch (error) {
      _actionError = error.message;
    } catch (error) {
      _actionError = 'Could not obtain GPS: $error';
    } finally {
      _processing = false;
      _notify();
    }
  }

  Future<void> uploadReport() async {
    if (!canUpload) return;
    _uploading = true;
    _uploadProgress = 0;
    _actionError = null;
    _scoreSyncWarning = null;
    _notify();

    try {
      final session = sessionProvider?.call();
      final isCitizenScorable =
          session != null && !session.isGuest && !session.isAuthorityAdmin;
      final plannedAward = CivicScoreRules.calculateAward(
        isGuest: !isCitizenScorable,
        extraAngleCount: _extraAngles.length,
        hasDescription: _description.trim().isNotEmpty,
      );

      final receipt = await _repository.uploadCitizenReport(
        photo: _photo!,
        latitude: _position!.latitude,
        longitude: _position!.longitude,
        gpsAccuracy: _position!.accuracy,
        capturedAt: _capturedAt!,
        detectionConfidence: _detection!.confidence,
        deviceReportId: _deviceReportId!,
        receiptToken: _citizenToken!,
        onProgress: (progress) {
          _uploadProgress = progress;
          _notify();
        },
        description: _description,
        extraAngles: _extraAngles,
        session: session,
        civicScoreAwarded: plannedAward.totalPoints,
      );
      _receipt = receipt;
      if (civicScoreService != null &&
          session != null &&
          !session.isAuthorityAdmin) {
        try {
          _lastAward = await civicScoreService!.recordReportEnhancementsAndScore(
            session: session,
            reportId: receipt.reportId,
            latitude: receipt.latitude,
            longitude: receipt.longitude,
            gpsAccuracy: receipt.gpsAccuracy,
            detectionConfidence: _detection!.confidence,
            description: _description,
            extraAngles: _extraAngles,
          );
        } catch (error) {
          debugPrint('CivicScore sync failed cleanly: $error');
          _scoreSyncWarning = 'CivicScore sync unavailable: $error';
        }
      }
      onReceiptCreated?.call(receipt);
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _uploading = false;
      _notify();
    }
  }

  void retakePhoto() {
    if (_processing || _uploading) return;
    _photo = null;
    _capturedAt = null;
    _deviceReportId = null;
    _citizenToken = null;
    _detection = null;
    _position = null;
    _receipt = null;
    _extraAngles.clear();
    _description = '';
    _capturingExtraAngle = false;
    _lastAward = null;
    _scoreSyncWarning = null;
    _actionError = null;
    _uploadProgress = 0;
    _notify();
    if (_camera == null || _camera?.value.isInitialized != true) {
      unawaited(initializeCamera());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _camera = null;
    unawaited(_cameraManager.release(this));
    unawaited(_detector.close());
    super.dispose();
  }
}
