import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models/dashboard_summary.dart';
import '../../../data/models/pothole_report.dart';
import '../../../data/models/worker_models.dart';
import '../../../data/repositories/civicpulse_repository.dart';
import '../../../data/services/civicpulse_api_client.dart';

/// Manages Admin Operations console state, filtering, map selection, and actions.
class AdminViewModel extends ChangeNotifier {
  AdminViewModel({required this._repository});

  final CivicPulseRepository _repository;

  String? _adminEmail;
  String? get adminEmail => _adminEmail;

  bool _authChecked = false;
  bool get authChecked => _authChecked;

  List<PotholeReport> _reports = const [];
  List<WorkerProfile> _workers = const [];
  List<WorkerProfile> get workers => _workers;

  DashboardSummary _summary = const DashboardSummary.empty();
  DashboardSummary get summary => _summary;

  String _statusFilter = 'All';
  String get statusFilter => _statusFilter;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  PotholeReport? _selectedReport;
  PotholeReport? get selectedReport => _selectedReport;

  bool _loading = false;
  bool get loading => _loading;

  bool _refreshing = false;
  bool get refreshing => _refreshing;

  bool _mutating = false;
  bool get mutating => _mutating;

  String? _error;
  String? get error => _error;

  Timer? _autoRefreshTimer;
  bool _disposed = false;

  List<PotholeReport> get filteredReports {
    final query = _searchQuery.trim().toLowerCase();
    return _reports.where((report) {
      final matchesStatus =
          _statusFilter == 'All' || report.status == _statusFilter;
      final matchesSearch =
          query.isEmpty ||
          report.reportId.toLowerCase().contains(query) ||
          report.deviceReportId.toLowerCase().contains(query) ||
          '${report.latitude}, ${report.longitude}'.contains(query);
      return matchesStatus && matchesSearch;
    }).toList();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    _adminEmail = await _repository.checkAdminSession();
    _authChecked = true;
    _notify();
    if (_adminEmail != null) {
      await loadData();
      _startAutoRefresh();
    }
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_adminEmail != null && !_loading && !_refreshing) {
        unawaited(loadData(background: true));
      }
    });
  }

  Future<void> login({required String email, required String password}) async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _adminEmail = await _repository.adminLogin(
        email: email,
        password: password,
      );
      _notify();
      await loadData();
      _startAutoRefresh();
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> logout() async {
    _autoRefreshTimer?.cancel();
    await _repository.adminLogout();
    _adminEmail = null;
    _reports = const [];
    _workers = const [];
    _summary = const DashboardSummary.empty();
    _selectedReport = null;
    _error = null;
    _notify();
  }

  Future<void> loadData({bool background = false}) async {
    if (_adminEmail == null) return;
    if (background) {
      _refreshing = true;
    } else {
      _loading = true;
    }
    _error = null;
    _notify();

    try {
      final results = await Future.wait<Object>([
        _repository.getAdminReports(),
        _repository.getAdminDashboard(),
        _repository.getAdminWorkers(),
      ]);
      final reports = results[0] as List<PotholeReport>;
      final summary = results[1] as DashboardSummary;
      final workers = results[2] as List<WorkerProfile>;

      _reports = reports;
      _summary = summary;
      _workers = workers;
      if (_selectedReport != null) {
        final match = reports.where(
          (item) => item.reportId == _selectedReport!.reportId,
        );
        _selectedReport = match.isNotEmpty ? match.first : null;
      }
    } catch (error) {
      final lower = error.toString().toLowerCase();
      final isAuth =
          (error is CivicPulseApiException && error.isAuthError) ||
          lower.contains('authentication') ||
          lower.contains('session');
      if (isAuth) {
        await logout();
        return;
      }
      _error = error.toString();
    } finally {
      _loading = false;
      _refreshing = false;
      _notify();
    }
  }

  void setStatusFilter(String filter) {
    _statusFilter = filter;
    _notify();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _notify();
  }

  void selectReport(PotholeReport? report) {
    _selectedReport = report;
    _notify();
  }

  Future<String?> assignWorker({
    required PotholeReport report,
    required String workerId,
  }) async {
    _mutating = true;
    _error = null;
    _notify();
    try {
      final updated = await _repository.assignReportToWorker(
        reportId: report.reportId,
        workerId: workerId,
      );
      _replaceReport(updated);
      _summary = await _repository.getAdminDashboard();
      final match = _workers.where((item) => item.workerId == workerId);
      final workerName = match.isNotEmpty ? match.first.name : 'worker';
      return 'Assigned to $workerName';
    } catch (error) {
      _error = error.toString();
      return null;
    } finally {
      _mutating = false;
      _notify();
    }
  }

  Future<String?> updateStatus({
    required PotholeReport report,
    required String nextStatus,
  }) async {
    _mutating = true;
    _error = null;
    _notify();
    try {
      final updated = await _repository.updateReportStatus(
        reportId: report.reportId,
        status: nextStatus,
      );
      _replaceReport(updated);
      _summary = await _repository.getAdminDashboard();
      return 'Updated status to $nextStatus';
    } catch (error) {
      _error = error.toString();
      return null;
    } finally {
      _mutating = false;
      _notify();
    }
  }

  void _replaceReport(PotholeReport updated) {
    _reports = _reports
        .map((item) => item.reportId == updated.reportId ? updated : item)
        .toList();
    if (_selectedReport?.reportId == updated.reportId) {
      _selectedReport = updated;
    }
  }

  Future<Uint8List> fetchImage(String url) => _repository.fetchAdminImage(url);

  @override
  void dispose() {
    _disposed = true;
    _autoRefreshTimer?.cancel();
    super.dispose();
  }
}
