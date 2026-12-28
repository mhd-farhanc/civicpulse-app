import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../data/models/worker_models.dart';
import '../../../data/repositories/civicpulse_repository.dart';
import '../../../data/services/camera_session_manager.dart';
import '../../../data/services/civicpulse_api_client.dart';
import '../../../data/services/location_service.dart';

/// Manages field worker authentication, assigned tickets, map view, and proof capture.
class WorkerViewModel extends ChangeNotifier {
  WorkerViewModel({
    required this._repository,
    required this._cameraManager,
    this.onLoggedOut,
  });

  static const MethodChannel _mapsChannel = MethodChannel('civicpulse/maps');

  final CivicPulseRepository _repository;
  final CameraSessionManager _cameraManager;
  final VoidCallback? onLoggedOut;

  WorkerSession? _session;
  WorkerSession? get session => _session;

  bool _includeResolved = false;
  bool get includeResolved => _includeResolved;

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

  bool _tabActive = false;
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

  Future<void> setAuthenticatedSession(WorkerSession session) async {
    _session = session;
    _error = null;
    _notify();
    await refreshTickets();
  }

  Future<void> toggleIncludeResolved() async {
    _includeResolved = !_includeResolved;
    _notify();
    await refreshTickets();
  }

  Future<Uint8List> fetchTicketImage(String imageUrl) {
    final session = _session;
    if (session == null) {
      return Future.error(const CivicPulseApiException('Not signed in.'));
    }
    return _repository.fetchWorkerImage(session.accessToken, imageUrl);
  }

  Future<bool> openDirections(WorkerTicket ticket) async {
    try {
      await _mapsChannel.invokeMethod<bool>('openDirections', {
        'lat': ticket.latitude,
        'lng': ticket.longitude,
      });
      return true;
    } catch (_) {
      return false;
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

  Future<void> logout({bool notifyParent = true}) async {
    await _repository.workerLogout();
    _camera = null;
    _session = null;
    _tickets = const [];
    _selected = null;
    _error = null;
    _notify();
    await _cameraManager.release(this);
    if (notifyParent) {
      onLoggedOut?.call();
    }
  }

  Future<void> refreshTickets() async {
    final session = _session;
    if (session == null) return;
    _loading = true;
    _error = null;
    _notify();

    try {
      _tickets = await _repository.getWorkerTickets(
        session.accessToken,
        includeResolved: _includeResolved,
      );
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

  Future<void> setTabActive(bool active) async {
    if (_tabActive == active) return;
    _tabActive = active;
    if (!active) {
      _camera = null;
      _notify();
      await _cameraManager.release(this);
    } else if (_selected != null) {
      await _ensureCamera();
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
    _camera = null;
    _error = null;
    _notify();
    unawaited(_cameraManager.release(this));
  }

  Future<void> _ensureCamera() async {
    final selected = _selected;
    if (_disposed ||
        !_tabActive ||
        selected == null ||
        selected.status == 'Resolved') {
      return;
    }
    try {
      final controller = await _cameraManager.acquire(
        this,
        flashMode: _flashMode,
      );
      if (_disposed || !_tabActive || _selected == null) {
        await _cameraManager.release(this);
        _camera = null;
        _notify();
        return;
      }
      _camera = controller;
    } catch (_) {
      _camera = null;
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
      await _cameraManager.setFlashMode(this, next);
      _flashMode = next;
      _notify();
    } catch (_) {}
  }

  Future<bool> completeSelectedTicket() async {
    final session = _session;
    final selected = _selected;
    if (session == null || selected == null || _capturing) {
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
      final image = await _cameraManager.takePicture(
        this,
        flashMode: _flashMode,
      );
      _camera = _cameraManager.controllerFor(this);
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
      _camera = null;
      _notify();
      await _cameraManager.release(this);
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
    _camera = null;
    unawaited(_cameraManager.release(this));
    super.dispose();
  }
}
