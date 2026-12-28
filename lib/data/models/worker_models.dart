/// Authenticated field worker session persisted locally.
class WorkerSession {
  const WorkerSession({
    required this.workerId,
    required this.email,
    required this.name,
    required this.accessToken,
  });

  final String workerId;
  final String email;
  final String name;
  final String accessToken;
}

/// Active worker descriptor listed for admin assignment.
class WorkerProfile {
  const WorkerProfile({
    required this.workerId,
    required this.email,
    required this.name,
  });

  final String workerId;
  final String email;
  final String name;

  factory WorkerProfile.fromJson(Map<String, dynamic> json) {
    return WorkerProfile(
      workerId: json['worker_id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
    );
  }
}

/// Extra angle photo descriptor attached to an assigned worker ticket.
class WorkerExtraAngle {
  const WorkerExtraAngle({
    required this.label,
    required this.imageUrl,
  });

  final String label;
  final String imageUrl;

  factory WorkerExtraAngle.fromJson(Map<String, dynamic> json) {
    return WorkerExtraAngle(
      label: (json['label'] as String?) ?? 'Additional angle',
      imageUrl: (json['image_url'] as String?) ?? '',
    );
  }
}

/// Assigned ticket returned by `/api/worker/reports`.
class WorkerTicket {
  const WorkerTicket({
    required this.reportId,
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracy,
    required this.detectionConfidence,
    required this.status,
    required this.uploadedAt,
    required this.imageUrl,
    this.description = '',
    this.reporterName = '',
    this.extraImages = const [],
    this.resolutionImageUrl = '',
    this.resolvedAt,
  });

  final String reportId;
  final double latitude;
  final double longitude;
  final double gpsAccuracy;
  final double detectionConfidence;
  final String status;
  final DateTime uploadedAt;
  final String imageUrl;
  final String description;
  final String reporterName;
  final List<WorkerExtraAngle> extraImages;
  final String resolutionImageUrl;
  final DateTime? resolvedAt;

  factory WorkerTicket.fromJson(Map<String, dynamic> json) {
    final rawExtras = (json['extra_images'] as List<dynamic>?) ?? const [];
    return WorkerTicket(
      reportId: json['report_id'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num?)?.toDouble() ?? 0,
      detectionConfidence:
          (json['detection_confidence'] as num?)?.toDouble() ?? 0,
      status: json['status'] as String,
      uploadedAt: json['uploaded_at'] != null
          ? DateTime.parse(json['uploaded_at'] as String)
          : DateTime.now().toUtc(),
      imageUrl: (json['image_url'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      reporterName: (json['reporter_name'] as String?) ?? '',
      extraImages: rawExtras
          .whereType<Map<String, dynamic>>()
          .map(WorkerExtraAngle.fromJson)
          .where((item) => item.imageUrl.isNotEmpty)
          .toList(),
      resolutionImageUrl: (json['resolution_image_url'] as String?) ?? '',
      resolvedAt: json['resolved_at'] != null
          ? DateTime.tryParse(json['resolved_at'] as String)
          : null,
    );
  }
}
