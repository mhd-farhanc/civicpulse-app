/// Citizen-facing report status returned by `/api/citizen/reports/{report_id}`.
class CitizenReportStatus {
  const CitizenReportStatus({
    required this.reportId,
    required this.status,
    required this.submittedAt,
    required this.resolvedAt,
    required this.resolutionImageAvailable,
  });

  final String reportId;
  final String status;
  final DateTime submittedAt;
  final DateTime? resolvedAt;
  final bool resolutionImageAvailable;

  factory CitizenReportStatus.fromJson(Map<String, dynamic> json) {
    return CitizenReportStatus(
      reportId: json['report_id'] as String,
      status: json['status'] as String,
      submittedAt: DateTime.parse(json['submitted_at'] as String),
      resolvedAt: json['resolved_at'] != null
          ? DateTime.parse(json['resolved_at'] as String)
          : null,
      resolutionImageAvailable:
          (json['resolution_image_available'] as bool?) ?? false,
    );
  }
}

/// Locally cached citizen submission receipt for quick status tracking.
class SavedReceipt {
  const SavedReceipt({
    required this.reportId,
    required this.citizenToken,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  final String reportId;
  final String citizenToken;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'report_id': reportId,
    'citizen_token': citizenToken,
    'latitude': latitude,
    'longitude': longitude,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory SavedReceipt.fromJson(Map<String, dynamic> json) {
    return SavedReceipt(
      reportId: json['report_id'] as String,
      citizenToken: json['citizen_token'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
