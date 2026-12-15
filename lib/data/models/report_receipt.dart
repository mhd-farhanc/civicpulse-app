/// Receipt returned after uploading a verified citizen pothole capture.
class ReportReceipt {
  const ReportReceipt({
    required this.reportId,
    required this.latitude,
    required this.longitude,
    required this.gpsAccuracy,
    required this.status,
    required this.uploadResult,
    required this.citizenToken,
  });

  final String reportId;
  final double latitude;
  final double longitude;
  final double gpsAccuracy;
  final String status;
  final String uploadResult;
  final String citizenToken;

  factory ReportReceipt.fromJson(Map<String, dynamic> json) {
    return ReportReceipt(
      reportId: json['report_id'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      gpsAccuracy: (json['gps_accuracy'] as num).toDouble(),
      status: json['status'] as String,
      uploadResult: (json['upload_result'] as String?) ?? 'uploaded',
      citizenToken: json['citizen_token'] as String,
    );
  }
}
