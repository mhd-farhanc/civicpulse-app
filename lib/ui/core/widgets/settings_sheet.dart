import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/models/app_settings.dart';
import '../../../data/models/citizen_profile.dart';
import '../../../data/repositories/civicpulse_repository.dart';
import '../../../data/services/civicpulse_api_client.dart';
import '../../../data/services/location_service.dart';
import '../../../data/services/pothole_detector.dart';
import 'feedback_banner.dart';

/// Opens the Google-style Material 3 Server & Appearance Settings sheet.
Future<void> showSettingsSheet({
  required BuildContext context,
  required CivicPulseRepository repository,
  required ValueChanged<AppSettings> onSettingsChanged,
  AuthUserSession? session,
  Future<void> Function()? onSignOut,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _SettingsSheet(
      repository: repository,
      onSettingsChanged: onSettingsChanged,
      session: session,
      onSignOut: onSignOut,
    ),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.repository,
    required this.onSettingsChanged,
    this.session,
    this.onSignOut,
  });

  final CivicPulseRepository repository;
  final ValueChanged<AppSettings> onSettingsChanged;
  final AuthUserSession? session;
  final Future<void> Function()? onSignOut;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final TextEditingController _urlController;
  late ThemeMode _themeMode;
  late bool _dynamicColor;
  late double _textScale;
  bool _testing = false;
  bool _saving = false;
  ConnectionDiagnostics? _diagnostics;
  String? _testError;

  @override
  void initState() {
    super.initState();
    final current = widget.repository.settings;
    _urlController = TextEditingController(text: current.apiBaseUrl);
    _themeMode = current.themeMode;
    _dynamicColor = current.useDynamicColor;
    _textScale = current.textScale;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testError = null;
      _diagnostics = null;
    });
    try {
      final result = await widget.repository.testConnection(
        overrideUrl: _urlController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _diagnostics = result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _testError = error.toString());
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final targetUrl = _urlController.text.trim().isEmpty
        ? defaultApiBaseUrl
        : _urlController.text.trim();
    final urlIssue = validateApiBaseUrl(
      targetUrl,
      requireProductionHttps: kReleaseMode,
    );
    if (urlIssue != null) {
      setState(() => _testError = urlIssue);
      return;
    }

    setState(() => _saving = true);
    final updated = widget.repository.settings.copyWith(
      apiBaseUrl: targetUrl,
      themeMode: _themeMode,
      useDynamicColor: _dynamicColor,
      textScale: _textScale,
    );
    await widget.repository.updateSettings(updated);
    widget.onSettingsChanged(updated);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Settings updated')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Connection & Settings',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Configure the CivicPulse API endpoint and display preferences.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Text('Server preset', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.dns_outlined, size: 17),
                  label: const Text('Private Server (Tailscale)'),
                  onPressed: () {
                    _urlController.text =
                        'https://civicpulse-server.tail75987e.ts.net';
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.cloud_done_outlined, size: 17),
                  label: const Text('Render (.onrender.com)'),
                  onPressed: () {
                    _urlController.text =
                        'https://civicpulse-website.onrender.com';
                  },
                ),
                if (kDebugMode)
                  ActionChip(
                    avatar: const Icon(Icons.phone_android_outlined, size: 17),
                    label: const Text('Debug Emulator'),
                    onPressed: () {
                      _urlController.text = 'http://10.0.2.2:8000';
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: 'https://civicpulse-server.tail75987e.ts.net',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Uploads are secured automatically with your active sign-in session.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _testing ? null : _testConnection,
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check_rounded),
                label: Text(_testing ? 'Testing…' : 'Test connection'),
              ),
            ),
            if (_testError != null) ...[
              const SizedBox(height: 10),
              FeedbackBanner(message: _testError!, tone: FeedbackTone.error),
            ],
            if (_diagnostics != null) ...[
              const SizedBox(height: 10),
              FeedbackBanner(
                message: _diagnostics!.message,
                tone: _diagnostics!.mobileTokenValid == false
                    ? FeedbackTone.warning
                    : FeedbackTone.success,
              ),
            ],
            const Divider(height: 28),
            Text('Text Size', style: theme.textTheme.labelLarge),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 1.0, label: Text('Standard')),
                  ButtonSegment(value: 1.15, label: Text('Large')),
                  ButtonSegment(value: 1.3, label: Text('Extra Large')),
                ],
                selected: {_textScale},
                onSelectionChanged: (selection) {
                  setState(() => _textScale = selection.first);
                },
              ),
            ),
            const SizedBox(height: 18),
            Text('Appearance', style: theme.textTheme.labelLarge),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined),
                    label: Text('Auto'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Dark'),
                  ),
                ],
                selected: {_themeMode},
                onSelectionChanged: (selection) {
                  setState(() => _themeMode = selection.first);
                },
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Material You dynamic color'),
              subtitle: const Text(
                'Adapt palette to your Android wallpaper when supported',
              ),
              value: _dynamicColor,
              onChanged: (value) => setState(() => _dynamicColor = value),
            ),
            const Divider(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'On-device verification specs',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Model: ${PotholeDetector.modelId} ([1,3,640,640] → [1,5,8400])\n'
                    'Confidence threshold: ${(PotholeDetector.defaultConfidenceThreshold * 100).toInt()}%\n'
                    'Max GPS uncertainty: ${LocationService.minimumAccuracyMetres.toInt()} m',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save changes'),
              ),
            ),
            if (widget.session != null && widget.onSignOut != null) ...[
              const Divider(height: 28),
              Text('Account', style: theme.textTheme.labelLarge),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: scheme.primaryContainer,
                      child: Icon(
                        widget.session!.isAuthorityAdmin
                            ? Icons.admin_panel_settings_outlined
                            : widget.session!.isFieldWorker
                            ? Icons.engineering_rounded
                            : Icons.person_outline_rounded,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.session!.displayName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            widget.session!.email.isNotEmpty
                                ? widget.session!.email
                                : (widget.session!.isGuest
                                      ? 'Guest session'
                                      : widget.session!.authProvider),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await widget.onSignOut!();
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: scheme.error,
                    side: BorderSide(
                      color: scheme.error.withValues(alpha: 0.55),
                    ),
                  ),
                  icon: Icon(
                    widget.session!.isGuest &&
                            !widget.session!.isAuthorityAdmin &&
                            !widget.session!.isFieldWorker
                        ? Icons.login_rounded
                        : Icons.logout_rounded,
                  ),
                  label: Text(
                    widget.session!.isGuest &&
                            !widget.session!.isAuthorityAdmin &&
                            !widget.session!.isFieldWorker
                        ? 'Exit Guest & Sign In'
                        : 'Sign Out',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
