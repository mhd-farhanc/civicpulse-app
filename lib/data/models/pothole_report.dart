/// Extra angle image attached by citizen to a verified pothole report.
class ExtraReportAngle {
  const ExtraReportAngle({
    required this.label,
    required this.imageUrl,
  });

  final String label;
  final String imageUrl;

  factory ExtraReportAngle.fromJson(Map<String, dynamic> json) {
    return ExtraReportAngle(
      label: (json['label'] as String?) ?? 'Extra angle',
      imageUrl: (json['image_url'] as String?) ?? '',
    );
  }
}

/// Full pothole report record used in Admin Operations and Worker views.
class PotholeReport {
  const PotholeReport({
    required this.reportId,
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracy,
    required this.capturedAt,
    required this.uploadedAt,
    required this.detectionConfidence,
    required this.detectionModel,
    required this.deviceReportId,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.imageUrl,
    this.assignedWorkerId,
    this.resolutionLatitude,
    this.resolutionLongitude,
    this.resolutionGpsAccuracy,
    this.resolvedAt,
    this.resolutionDistanceMetres,
    this.resolutionAllowedRadiusMetres,
    this.resolutionImageUrl = '',
    this.description = '',
    this.extraImages = const [],
    this.reporterName = '',
    this.reporterEmail = '',
    this.reporterProvider = '',
    this.reporterIsGuest = true,
    this.civicScoreAwarded = 0,
  });

  final String reportId;
  final double latitude;
  final double longitude;
  final double gpsAccuracy;
  final DateTime capturedAt;
  final DateTime uploadedAt;
  final double detectionConfidence;
  final String detectionModel;
  final String deviceReportId;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? assignedWorkerId;
  final double? resolutionLatitude;
  final double? resolutionLongitude;
  final double? resolutionGpsAccuracy;
  final DateTime? resolvedAt;
  final double? resolutionDistanceMetres;
  final double? resolutionAllowedRadiusMetres;
  final String resolutionImageUrl;
  final String imageUrl;
  final String description;
  final List<ExtraReportAngle> extraImages;
  final String reporterName;
  final String reporterEmail;
  final String reporterProvider;
  final bool reporterIsGuest;
  final int civicScoreAwarded;

  bool get hasResolutionProof => resolutionImageUrl.isNotEmpty;

  bool get isGpsMatchVerified =>
      resolutionDistanceMetres != null &&
      resolutionAllowedRadiusMetres != null &&
      resolutionDistanceMetres! <= resolutionAllowedRadiusMetres!;

  factory PotholeReport.fromJson(Map<String, dynamic> json) {
    final rawExtras = json['extra_images'];
    final extras = rawExtras is List
        ? rawExtras
            .whereType<Map<String, dynamic>>()
            .map(ExtraReportAngle.fromJson)
            .where((item) => item.imageUrl.isNotEmpty)
            .toList()
        : const <ExtraReportAngle>[];

    return PotholeReport(
      reportId: json['report_id'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num).toDouble(),
      capturedAt: DateTime.parse(json['captured_at'] as String),
      uploadedAt: DateTime.parse(json['uploaded_at'] as String),
      detectionConfidence: (json['detection_confidence'] as num).toDouble(),
      detectionModel: json['detection_model'] as String,
      deviceReportId: json['device_report_id'] as String,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      assignedWorkerId: json['assigned_worker_id'] as String?,
      resolutionLatitude: (json['resolution_latitude'] as num?)?.toDouble(),
      resolutionLongitude: (json['resolution_longitude'] as num?)?.toDouble(),
      resolutionGpsAccuracy:
          (json['resolution_gps_accuracy'] as num?)?.toDouble(),
      resolvedAt: json['resolved_at'] != null
          ? DateTime.parse(json['resolved_at'] as String)
          : null,
      resolutionDistanceMetres:
          (json['resolution_distance_m'] as num?)?.toDouble(),
      resolutionAllowedRadiusMetres:
          (json['resolution_allowed_radius_m'] as num?)?.toDouble(),
      resolutionImageUrl: (json['resolution_image_url'] as String?) ?? '',
      imageUrl: (json['image_url'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      extraImages: extras,
      reporterName: (json['reporter_name'] as String?) ?? '',
      reporterEmail: (json['reporter_email'] as String?) ?? '',
      reporterProvider: (json['reporter_provider'] as String?) ?? '',
      reporterIsGuest: (json['reporter_is_guest'] as bool?) ?? true,
      civicScoreAwarded: (json['civic_score_awarded'] as num?)?.toInt() ?? 0,
    );
  }
}
