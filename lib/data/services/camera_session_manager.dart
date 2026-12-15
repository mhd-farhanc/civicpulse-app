import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

/// Serializes CameraX lifecycle across screens to prevent concurrent surface binding.
class CameraSessionManager {
  Future<void> _queue = Future<void>.value();
  CameraController? _controller;
  Object? _owner;
  ResolutionPreset _preferredPreset = ResolutionPreset.high;

  CameraController? controllerFor(Object owner) =>
      identical(_owner, owner) ? _controller : null;

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  /// Acquires an initialized back-camera controller for [owner].
  Future<CameraController> acquire(
    Object owner, {
    FlashMode flashMode = FlashMode.off,
  }) {
    return _serialized(() async {
      final existing = _controller;
      if (identical(_owner, owner) &&
          existing != null &&
          existing.value.isInitialized) {
        return existing;
      }
      return _openCameraLocked(owner, flashMode: flashMode);
    });
  }

  /// Releases the active camera if held by [owner].
  Future<void> release(Object owner) {
    return _serialized(() async {
      if (!identical(_owner, owner)) return;
      await _disposeLocked();
    });
  }

  /// Releases any active camera regardless of owner (used on full disposal).
  Future<void> releaseAll() {
    return _serialized(_disposeLocked);
  }

  /// Cycles flash mode safely on the active controller owned by [owner].
  Future<void> setFlashMode(Object owner, FlashMode mode) {
    return _serialized(() async {
      final controller = controllerFor(owner);
      if (controller == null || !controller.value.isInitialized) return;
      await controller.setFlashMode(mode);
    });
  }

  /// Captures a still image, automatically recovering if CameraX hits a surface error.
  Future<XFile> takePicture(
    Object owner, {
    FlashMode flashMode = FlashMode.off,
  }) {
    return _serialized(() async {
      var controller = controllerFor(owner);
      if (controller == null || !controller.value.isInitialized) {
        controller = await _openCameraLocked(owner, flashMode: flashMode);
      }
      try {
        return await controller.takePicture();
      } catch (error) {
        if (!_isSurfaceOrBindingError(error)) rethrow;
        // Downgrade to medium preset and rebind cleanly once if HAL rejects high + 3 surfaces.
        _preferredPreset = ResolutionPreset.medium;
        await _disposeLocked();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        final recovered = await _openCameraLocked(
          owner,
          flashMode: flashMode,
        );
        return recovered.takePicture();
      }
    });
  }

  Future<CameraController> _openCameraLocked(
    Object owner, {
    required FlashMode flashMode,
  }) async {
    await _disposeLocked();
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw CameraException('NoCamera', 'No camera is available.');
    }
    final back = cameras.where(
      (item) => item.lensDirection == CameraLensDirection.back,
    );
    final selected = back.isNotEmpty ? back.first : cameras.first;

    try {
      return await _initializeWithPreset(
        owner,
        selected,
        _preferredPreset,
        flashMode,
      );
    } catch (error) {
      if (_preferredPreset != ResolutionPreset.medium &&
          _isSurfaceOrBindingError(error)) {
        _preferredPreset = ResolutionPreset.medium;
        await _disposeLocked();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        return _initializeWithPreset(
          owner,
          selected,
          ResolutionPreset.medium,
          flashMode,
        );
      }
      rethrow;
    }
  }

  Future<CameraController> _initializeWithPreset(
    Object owner,
    CameraDescription description,
    ResolutionPreset preset,
    FlashMode flashMode,
  ) async {
    final controller = CameraController(
      description,
      preset,
      enableAudio: false,
    );
    try {
      await controller.initialize();
      try {
        await controller.setFlashMode(flashMode);
      } catch (_) {
        // Ignore on devices/emulators that do not expose flash modes.
      }
      _controller = controller;
      _owner = owner;
      return controller;
    } catch (_) {
      await controller.dispose();
      rethrow;
    }
  }

  Future<void> _disposeLocked() async {
    final controller = _controller;
    _controller = null;
    _owner = null;
    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {
        // Ignore disposal errors on already-released native handles.
      }
    }
  }

  bool _isSurfaceOrBindingError(Object error) {
    final text = error is CameraException
        ? '${error.code} ${error.description ?? ''}'
        : error is PlatformException
        ? '${error.code} ${error.message ?? ''} ${error.details ?? ''}'
        : error.toString();
    final lower = text.toLowerCase();
    return lower.contains('illegalargumentexception') ||
        lower.contains('supported surface combination') ||
        lower.contains('use case') ||
        lower.contains('camerax') ||
        lower.contains('disposed') ||
        lower.contains('not initialized');
  }
}
