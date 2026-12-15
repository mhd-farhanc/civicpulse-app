/// Aggregated report counts returned by `/api/admin/dashboard`.
class DashboardSummary {
  const DashboardSummary({
    required this.total,
    required this.submitted,
    required this.inProgress,
    required this.resolved,
  });

  const DashboardSummary.empty()
    : total = 0,
      submitted = 0,
      inProgress = 0,
      resolved = 0;

  final int total;
  final int submitted;
  final int inProgress;
  final int resolved;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      total: (json['total'] as num).toInt(),
      submitted: (json['submitted'] as num).toInt(),
      inProgress: (json['in_progress'] as num).toInt(),
      resolved: (json['resolved'] as num).toInt(),
    );
  }
}
