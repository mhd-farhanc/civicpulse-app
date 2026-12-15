import 'package:material_ui/material_ui.dart';

/// Compile-time API base URL passed via `--dart-define=CIVICPULSE_API_BASE_URL=...`.
const String defaultApiBaseUrl = String.fromEnvironment(
  'CIVICPULSE_API_BASE_URL',
  defaultValue: 'https://civicpulse-website.onrender.com',
);

/// Compile-time mobile bearer token passed via `--dart-define=CIVICPULSE_MOBILE_TOKEN=...`.
const String defaultMobileApiToken = String.fromEnvironment(
  'CIVICPULSE_MOBILE_TOKEN',
  defaultValue: '432814621640dce4b50f28713f482c09',
);

/// Validates an API base URL and blocks local/LAN addresses in production mode.
String? validateApiBaseUrl(
  String rawUrl, {
  bool requireProductionHttps = false,
}) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    return 'Enter a valid CivicPulse API URL (e.g. https://civicpulse-website.onrender.com).';
  }

  if (requireProductionHttps) {
    if (uri.scheme != 'https') {
      return 'Production builds require an HTTPS API URL (https://...).';
    }
    if (isLocalOrPrivateHost(uri.host)) {
      return 'Production builds cannot use localhost, 10.0.2.2, or a LAN IP address.';
    }
  }
  return null;
}

/// Returns true for loopback, emulator host aliases, `.local`, or private IPv4 hosts.
bool isLocalOrPrivateHost(String host) {
  final lower = host.trim().toLowerCase();
  if (lower == 'localhost' ||
      lower == '10.0.2.2' ||
      lower == '127.0.0.1' ||
      lower == '0.0.0.0' ||
      lower == '::1' ||
      lower.endsWith('.local')) {
    return true;
  }
  final parts = lower.split('.');
  if (parts.length == 4) {
    final octets = parts.map(int.tryParse).toList();
    if (octets.every((value) => value != null && value >= 0 && value <= 255)) {
      final a = octets[0]!;
      final b = octets[1]!;
      if (a == 10 ||
          a == 127 ||
          (a == 192 && b == 168) ||
          (a == 172 && b >= 16 && b <= 31) ||
          (a == 169 && b == 254)) {
        return true;
      }
    }
  }
  return false;
}

/// Persistent user configuration for server connectivity and accessibility.
class AppSettings {
  const AppSettings({
    required this.apiBaseUrl,
    required this.mobileApiToken,
    required this.themeMode,
    required this.useDynamicColor,
    this.textScale = 1.0,
  });

  factory AppSettings.defaults() => const AppSettings(
    apiBaseUrl: defaultApiBaseUrl,
    mobileApiToken: defaultMobileApiToken,
    themeMode: ThemeMode.system,
    useDynamicColor: false,
    textScale: 1.0,
  );

  final String apiBaseUrl;
  final String mobileApiToken;
  final ThemeMode themeMode;
  final bool useDynamicColor;
  final double textScale;

  bool get hasMobileToken => mobileApiToken.trim().isNotEmpty;

  AppSettings copyWith({
    String? apiBaseUrl,
    String? mobileApiToken,
    ThemeMode? themeMode,
    bool? useDynamicColor,
    double? textScale,
  }) {
    return AppSettings(
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      mobileApiToken: mobileApiToken ?? this.mobileApiToken,
      themeMode: themeMode ?? this.themeMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      textScale: textScale ?? this.textScale,
    );
  }
}
