import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/citizen_report_status.dart';
import '../models/worker_models.dart';

/// Persists settings, worker credentials, and recent citizen receipts locally.
class StorageService {
  static const String _keyApiUrl = 'settings_api_base_url';
  static const String _keyLegacyMobileToken = 'settings_mobile_api_token';
  static const String _legacyRenderUrl = 'https://civicpulse-website.onrender.com';
  static const String _keyThemeMode = 'settings_theme_mode';
  static const String _keyDynamicColor = 'settings_dynamic_color';
  static const String _keyTextScale = 'settings_text_scale';

  static const String _keyWorkerAccessToken = 'worker_access_token';
  static const String _keyWorkerId = 'worker_id';
  static const String _keyWorkerEmail = 'worker_email';
  static const String _keyWorkerName = 'worker_name';

  static const String _keySavedReceipts = 'citizen_saved_receipts';

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_keyLegacyMobileToken)) {
      await prefs.remove(_keyLegacyMobileToken);
    }
    final defaults = AppSettings.defaults();
    final savedUrl = prefs.getString(_keyApiUrl)?.trim();
    final isRetiredRenderUrl =
        savedUrl != null &&
        savedUrl.replaceFirst(RegExp(r'/+$'), '') == _legacyRenderUrl;
    final resolvedApiUrl =
        (savedUrl != null && savedUrl.isNotEmpty && !isRetiredRenderUrl)
        ? savedUrl
        : defaults.apiBaseUrl;
    if (isRetiredRenderUrl) {
      await prefs.setString(_keyApiUrl, resolvedApiUrl);
    }
    final themeIndex = prefs.getInt(_keyThemeMode);
    final dynamicColor = prefs.getBool(_keyDynamicColor);
    final savedTextScale = prefs.getDouble(_keyTextScale);

    final themeMode = themeIndex != null &&
            themeIndex >= 0 &&
            themeIndex < ThemeMode.values.length
        ? ThemeMode.values[themeIndex]
        : defaults.themeMode;

    return AppSettings(
      apiBaseUrl: resolvedApiUrl,
      themeMode: themeMode,
      useDynamicColor: dynamicColor ?? defaults.useDynamicColor,
      textScale: savedTextScale ?? defaults.textScale,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiUrl, settings.apiBaseUrl.trim());
    await prefs.remove(_keyLegacyMobileToken);
    await prefs.setInt(_keyThemeMode, settings.themeMode.index);
    await prefs.setBool(_keyDynamicColor, settings.useDynamicColor);
    await prefs.setDouble(_keyTextScale, settings.textScale);
  }

  Future<WorkerSession?> loadWorkerSession() async {
    final prefs = await SharedPreferences.getInstance();
    final accessToken = prefs.getString(_keyWorkerAccessToken);
    final workerId = prefs.getString(_keyWorkerId);
    final email = prefs.getString(_keyWorkerEmail);
    final name = prefs.getString(_keyWorkerName);
    if (accessToken == null ||
        workerId == null ||
        email == null ||
        name == null) {
      return null;
    }
    return WorkerSession(
      workerId: workerId,
      email: email,
      name: name,
      accessToken: accessToken,
    );
  }

  Future<void> saveWorkerSession(WorkerSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyWorkerAccessToken, session.accessToken);
    await prefs.setString(_keyWorkerId, session.workerId);
    await prefs.setString(_keyWorkerEmail, session.email);
    await prefs.setString(_keyWorkerName, session.name);
  }

  Future<void> clearWorkerSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyWorkerAccessToken);
    await prefs.remove(_keyWorkerId);
    await prefs.remove(_keyWorkerEmail);
    await prefs.remove(_keyWorkerName);
  }

  Future<List<SavedReceipt>> loadSavedReceipts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySavedReceipts);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => SavedReceipt.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> addSavedReceipt(SavedReceipt receipt) async {
    final existing = await loadSavedReceipts();
    final updated = [
      receipt,
      ...existing.where((item) => item.reportId != receipt.reportId),
    ].take(20).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keySavedReceipts,
      jsonEncode(updated.map((item) => item.toJson()).toList()),
    );
  }
}
