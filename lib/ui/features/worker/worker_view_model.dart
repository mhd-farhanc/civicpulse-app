import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../../data/models/worker_models.dart';
import '../../../data/repositories/civicpulse_repository.dart';
import '../../../data/services/civicpulse_api_client.dart';
import '../../../data/services/location_service.dart';

/// Manages field worker authentication, assigned open tickets, and proof capture.
class WorkerViewModel extends ChangeNotifier {
  WorkerViewModel({required this._repository});

  final CivicPulseRepository _repository;

  WorkerSession? _session;
  WorkerSession? get session => _session;

  List<WorkerTicket> _tickets = const [];
  List<WorkerTicket> get tickets => _tickets;

  WorkerTicket? _selected;
  WorkerTicket? get selected => _selected;

  CameraController? _camera;
  CameraController? get camera => _camera;

  FlashMode _flashMode = FlashMode.off;
  FlashMode get flashMode => _flashMode;

  bool _loading = false;
  bool get loading => _loading;

  bool _capturing = false;
  bool get capturing => _capturing;

  String? _error;
  String? get error => _error;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    _session = await _repository.loadWorkerSession();
    _notify();
    if (_session != null) {
      await refreshTickets();
    }
  }

  Future<void> login({required String email, required String password}) async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _session = await _repository.workerLogin(
        email: email,
        password: password,
      );
      _notify();
      await refreshTickets();
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> logout() async {
    await _repository.workerLogout();
    final camera = _camera;
    _camera = null;
    _session = null;
    _tickets = const [];
    _selected = null;
    _error = null;
    _notify();
    if (camera != null) await camera.dispose();
  }

  Future<void> refreshTickets() async {
    final session = _session;
    if (session == null) return;
    _loading = true;
    _error = null;
    _notify();

    try {
      _tickets = await _repository.getWorkerTickets(session.accessToken);
    } catch (error) {
      final lower = error.toString().toLowerCase();
      final isAuthFailure =
          (error is CivicPulseApiException && error.isAuthError) ||
          lower.contains('expired') ||
          lower.contains('authentication') ||
          lower.contains('session') ||
          lower.contains('unavailable');
      if (isAuthFailure) {
        await logout();
        return;
      }
      _error = error.toString();
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> selectTicket(WorkerTicket ticket) async {
    _selected = ticket;
    _error = null;
    _notify();
    await _ensureCamera();
  }

  void deselectTicket() {
    if (_capturing) return;
    _selected = null;
    _error = null;
    _notify();
  }

  Future<void> _ensureCamera() async {
    if (_camera?.value.isInitialized == true) return;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('No camera is available.');
      final back = cameras.where(
        (item) => item.lensDirection == CameraLensDirection.back,
      );
      final controller = CameraController(
        back.isNotEmpty ? back.first : cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {}
      if (_disposed) {
        await controller.dispose();
        return;
      }
      _camera = controller;
    } catch (_) {
      _error =
          'Camera is not ready. Enable camera permission in Android settings, then open the ticket again.';
    }
    _notify();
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
      await controller.setFlashMode(next);
      _flashMode = next;
      _notify();
    } catch (_) {}
  }

  Future<bool> completeSelectedTicket() async {
    final session = _session;
    final selected = _selected;
    final camera = _camera;
    if (session == null ||
        selected == null ||
        camera == null ||
        !camera.value.isInitialized ||
        _capturing) {
      return false;
    }

    _capturing = true;
    _error = null;
    _notify();

    try {
      final position = await _repository.acquireVerifiedPosition(
        deniedReason:
            'Allow location permission to verify the ticket coordinate.',
      );
      final image = await camera.takePicture();
      await _repository.resolveWorkerTicket(
        accessToken: session.accessToken,
        reportId: selected.reportId,
        photo: File(image.path),
        latitude: position.latitude,
        longitude: position.longitude,
        gpsAccuracy: position.accuracy,
        capturedAt: DateTime.now().toUtc(),
      );
      _selected = null;
      _notify();
      await refreshTickets();
      return true;
    } on LocationRequirementException catch (error) {
      _error = error.message;
      return false;
    } catch (error) {
      _error = error.toString();
      return false;
    } finally {
      _capturing = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final camera = _camera;
    if (camera != null) unawaited(camera.dispose());
    super.dispose();
  }
}
