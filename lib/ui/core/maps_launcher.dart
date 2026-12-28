import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const MethodChannel _mapsChannel = MethodChannel('civicpulse/maps');

/// Launches native Google Maps navigation for [latitude], [longitude],
/// falling back to copying coordinates to the clipboard if unavailable.
Future<void> openGoogleMapsDirections(
  BuildContext context, {
  required double latitude,
  required double longitude,
}) async {
  try {
    final launched = await _mapsChannel.invokeMethod<bool>('openDirections', {
      'lat': latitude,
      'lng': longitude,
    });
    if (launched == true) return;
  } catch (_) {
    // Fallback to clipboard copy below.
  }

  await Clipboard.setData(ClipboardData(text: '$latitude, $longitude'));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Coordinates copied for Google Maps navigation'),
      ),
    );
  }
}
