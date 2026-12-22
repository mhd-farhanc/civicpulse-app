import 'package:material_ui/material_ui.dart';

import '../../../data/models/citizen_profile.dart';
import '../../../data/services/firebase_auth_service.dart';
import '../../core/widgets/civic_background.dart';
import '../../core/widgets/civic_pulse_logo.dart';
import '../../core/widgets/feedback_banner.dart';

enum _EmailAuthMode { signIn, signUp, authority }

/// Senior-friendly sign-in screen supporting Google (Gmail), Email/Password, Authority Admin, and Guest mode.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.authService,
    this.onSignedIn,
    this.onAuthorityLogin,
  });

  final FirebaseAuthService authService;
  final ValueChanged<AuthUserSession>? onSignedIn;
  final Future<AuthUserSession> Function({
    required String email,
    required String password,
  })? onAuthorityLogin;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _EmailAuthMode _mode = _EmailAuthMode.signIn;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _errorMessage;
  String? _infoMessage;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    await _runAuthAction(() => widget.authService.signInWithGoogle());
  }

  Future<void> _handleEmailSubmit() async {
    FocusScope.of(context).unfocus();
    await _runAuthAction(() async {
      if (_mode == _EmailAuthMode.signUp) {
        return widget.authService.registerWithEmail(
          displayName: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      }
      if (_mode == _EmailAuthMode.authority) {
        final handler = widget.onAuthorityLogin;
        if (handler == null) {
          throw const AuthFailureException(
            'Authority sign-in is unavailable in this configuration.',
          );
        }
        return handler(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }

      try {
        return await widget.authService.signInWithEmail(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      } on AuthFailureException catch (e) {
        final handler = widget.onAuthorityLogin;
        final canTryAuthority = handler != null &&
            (e.code == 'user-not-found' || e.code == 'invalid-credential');
        if (!canTryAuthority) rethrow;
        try {
          return await handler(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
        } catch (_) {
          rethrow;
        }
      }
    });
  }

  Future<void> _handlePasswordReset() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      await widget.authService.sendPasswordReset(_emailCtrl.text);
      if (!mounted) return;
      setState(() {
        _infoMessage =
            'Password reset email sent. Check your inbox (and spam folder).';
      });
    } on AuthFailureException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Could not send reset email. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleGuestSignIn() async {
    await _runAuthAction(() => widget.authService.signInAsGuest());
  }

  Future<void> _runAuthAction(Future<AuthUserSession> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      final session = await action();
      if (!mounted) return;
      widget.onSignedIn?.call(session);
    } on AuthFailureException catch (e) {
      if (!mounted) return;
      if (!e.cancelled) {
        setState(() => _errorMessage = e.message);
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    return CivicWallpaperBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          const CivicPulseLogo(size: 72),
                          const SizedBox(height: 14),
                          Text(
                            'CivicPulse',
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sign in to save reports and earn CivicScore points for every pothole you verify.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (_errorMessage != null) ...[
                      FeedbackBanner(
                        message: _errorMessage!,
                        tone: FeedbackTone.error,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_infoMessage != null) ...[
                      FeedbackBanner(
                        message: _infoMessage!,
                        tone: FeedbackTone.success,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Primary Google / Gmail Sign-In Card
                    Card(
                      elevation: 0,
                      color: scheme.surface.withValues(alpha: isDark ? 0.92 : 0.95),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Quick Sign-In',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Use your Gmail / Google account in one tap.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: _busy ? null : _handleGoogleSignIn,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(58),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: scheme.onPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      'G',
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Flexible(
                                    child: Text(
                                      'Continue with Google (Gmail)',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Email & Password Card
                    Card(
                      elevation: 0,
                      color: scheme.surface.withValues(alpha: isDark ? 0.92 : 0.95),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<_EmailAuthMode>(
                              segments: const [
                                ButtonSegment<_EmailAuthMode>(
                                  value: _EmailAuthMode.signIn,
                                  label: Text('Sign In'),
                                ),
                                ButtonSegment<_EmailAuthMode>(
                                  value: _EmailAuthMode.signUp,
                                  label: Text('Sign Up'),
                                ),
                                ButtonSegment<_EmailAuthMode>(
                                  value: _EmailAuthMode.authority,
                                  label: Text('Admin'),
                                ),
                              ],
                              selected: <_EmailAuthMode>{_mode},
                              onSelectionChanged: _busy
                                  ? null
                                  : (values) {
                                      setState(() {
                                        _mode = values.first;
                                        _errorMessage = null;
                                        _infoMessage = null;
                                      });
                                    },
                            ),
                            const SizedBox(height: 14),

                            if (_mode == _EmailAuthMode.authority) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer
                                      .withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.admin_panel_settings_outlined,
                                      color: scheme.primary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Authority Admin login unlocks Worker & Admin sections.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            if (_mode == _EmailAuthMode.signUp) ...[
                              TextField(
                                controller: _nameCtrl,
                                enabled: !_busy,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(fontSize: 16),
                                decoration: InputDecoration(
                                  labelText: 'Your Name',
                                  hintText: 'e.g. Rajesh Kumar',
                                  prefixIcon: const Icon(Icons.person_outline),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            TextField(
                              controller: _emailCtrl,
                              enabled: !_busy,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              style: const TextStyle(fontSize: 16),
                              decoration: InputDecoration(
                                labelText: 'Email Address',
                                hintText: 'name@example.com',
                                prefixIcon: const Icon(Icons.email_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            TextField(
                              controller: _passwordCtrl,
                              enabled: !_busy,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _handleEmailSubmit(),
                              style: const TextStyle(fontSize: 16),
                              decoration: InputDecoration(
                                labelText: 'Password (6+ characters)',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),

                            if (_mode == _EmailAuthMode.signIn) ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed:
                                      _busy ? null : _handlePasswordReset,
                                  child: const Text(
                                    'Forgot password?',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                              ),
                            ] else
                              const SizedBox(height: 14),

                            FilledButton.tonalIcon(
                              onPressed: _busy ? null : _handleEmailSubmit,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              icon: _busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : Icon(
                                      _mode == _EmailAuthMode.signUp
                                          ? Icons.check_circle_outline
                                          : _mode == _EmailAuthMode.authority
                                          ? Icons.admin_panel_settings_outlined
                                          : Icons.mail_lock_outlined,
                                    ),
                              label: Text(
                                _mode == _EmailAuthMode.signUp
                                    ? 'Create Free Account'
                                    : _mode == _EmailAuthMode.authority
                                    ? 'Sign In as Authority Admin'
                                    : 'Sign In with Email',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Guest Login Card
                    Card(
                      elevation: 0,
                      color: scheme.surfaceContainerHigh
                          .withValues(alpha: isDark ? 0.86 : 0.9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.directions_walk_rounded,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Just reporting once?',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Continue as a Guest without an email. Note: CivicScore points are only saved when signed in.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _handleGuestSignIn,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(54),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              icon: const Icon(Icons.person_outline_rounded),
                              label: const Text(
                                'Continue as Guest',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
