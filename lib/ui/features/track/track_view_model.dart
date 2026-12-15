import 'package:flutter/foundation.dart';

import '../../../data/models/citizen_report_status.dart';
import '../../../data/models/report_receipt.dart';
import '../../../data/repositories/civicpulse_repository.dart';

/// Manages citizen report status lookup and saved local receipt history.
class TrackViewModel extends ChangeNotifier {
  TrackViewModel({required this._repository});

  final CivicPulseRepository _repository;

  List<SavedReceipt> _savedReceipts = const [];
  List<SavedReceipt> get savedReceipts => _savedReceipts;

  CitizenReportStatus? _status;
  CitizenReportStatus? get status => _status;

  String _activeReportId = '';
  String _activeReceiptToken = '';
  String get activeReportId => _activeReportId;
  String get activeReceiptToken => _activeReceiptToken;

  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refreshSavedReceipts() async {
    _savedReceipts = await _repository.loadSavedReceipts();
    _notify();
  }

  Future<void> checkReport({
    required String reportId,
    required String receiptToken,
  }) async {
    final trimmedId = reportId.trim();
    final trimmedToken = receiptToken.trim();
    if (trimmedId.isEmpty || trimmedToken.isEmpty) {
      _error = 'Enter both the ticket number and private receipt code.';
      _notify();
      return;
    }

    _loading = true;
    _error = null;
    _status = null;
    _activeReportId = trimmedId;
    _activeReceiptToken = trimmedToken;
    _notify();

    try {
      _status = await _repository.checkCitizenReport(
        reportId: trimmedId,
        receiptToken: trimmedToken,
      );
    } catch (_) {
      _error =
          "We couldn't verify that report and private receipt code. Check both values and try again.";
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> checkFromReceipt(ReportReceipt receipt) async {
    await refreshSavedReceipts();
    await checkReport(
      reportId: receipt.reportId,
      receiptToken: receipt.citizenToken,
    );
  }

  Future<Uint8List> loadResolutionImage() {
    return _repository.fetchCitizenResolutionImage(
      reportId: _activeReportId,
      receiptToken: _activeReceiptToken,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
