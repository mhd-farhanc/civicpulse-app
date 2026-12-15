import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Exception thrown when device location services, permissions, or accuracy fail.
class LocationRequirementException implements Exception {
  const LocationRequirementException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Acquires verified high-accuracy GPS fixes required by CivicPulse endpoints.
class LocationService {
  static const double minimumAccuracyMetres = 50;

  /// Requests a live GPS reading and enforces [minimumAccuracyMetres].
  Future<Position> acquireVerifiedPosition({
    String deniedReason =
        'Location permission was denied. Allow location to attach coordinates.',
  }) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationRequirementException(
        'Location services are off. Turn on device location and retry GPS.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw LocationRequirementException(deniedReason);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationRequirementException(
        'Location permission is permanently denied. Enable it in Android app settings.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 25),
        ),
      );
      if (position.accuracy > minimumAccuracyMetres) {
        throw LocationRequirementException(
          'GPS accuracy is ${position.accuracy.toStringAsFixed(1)} m. '
          'Move outdoors and retry; CivicPulse requires accuracy of '
          '${minimumAccuracyMetres.toStringAsFixed(0)} m or better.',
        );
      }
      return position;
    } on TimeoutException {
      throw const LocationRequirementException(
        'GPS timed out. Check location services and retry.',
      );
    }
  }
}
