import 'package:intl/intl.dart';

/// Formats a UTC or local [DateTime] into a concise readable local timestamp.
String formatDateTime(DateTime value) {
  final local = value.toLocal();
  return DateFormat('MMM d, y · h:mm a').format(local);
}

/// Formats relative elapsed time since [value].
String formatRelativeTime(DateTime value) {
  final seconds = DateTime.now()
      .toUtc()
      .difference(value.toUtc())
      .inSeconds
      .clamp(0, 1 << 31);
  if (seconds < 60) return 'Just now';
  if (seconds < 3600) return '${seconds ~/ 60} min ago';
  if (seconds < 86400) return '${seconds ~/ 3600} hr ago';
  return '${seconds ~/ 86400} d ago';
}

/// Formats coordinates with 6 decimal places.
String formatCoordinates(double latitude, double longitude) {
  return '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
}
