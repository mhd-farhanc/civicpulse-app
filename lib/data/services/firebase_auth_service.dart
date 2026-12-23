import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/citizen_profile.dart';

/// Web OAuth 2.0 client ID from `android/app/google-services.json` (`client_type: 3`).
const String _kGoogleServerClientId =
    '205186113699-hnvrj98900jcvoqgq9qsspqi50ec50ua.apps.googleusercontent.com';

class AuthFailureException implements Exception {
  const AuthFailureException(this.message, {this.cancelled = false, this.code});

  final String message;
  final bool cancelled;
  final String? code;

  @override
  String toString() => message;
}

class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? authOverride}) : _auth = authOverride;

  final FirebaseAuth? _auth;
  bool _googleInitialized = false;

  FirebaseAuth get _firebaseAuth => _auth ?? FirebaseAuth.instance;

  AuthUserSession? get currentSession => _mapUser(_firebaseAuth.currentUser);

  Stream<AuthUserSession?> get sessionChanges =>
      _firebaseAuth.userChanges().map(_mapUser);

  /// Returns a fresh short-lived Firebase ID token JWT for authenticated backend calls.
  Future<String?> getIdToken({bool forceRefresh = false}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return null;
    return user.getIdToken(forceRefresh);
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _kGoogleServerClientId,
    );
    _googleInitialized = true;
  }

  /// Signs in directly with Google (Gmail) using `google_sign_in` 7.2+.
  Future<AuthUserSession> signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailureException(
          'Google could not verify your account token. Please try again.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCred = await _firebaseAuth.signInWithCredential(credential);
      final session = _mapUser(userCred.user);
      if (session == null) {
        throw const AuthFailureException('Could not finish Google sign-in.');
      }
      return session;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailureException(
          'Google sign-in was cancelled.',
          cancelled: true,
        );
      }
      debugPrint('GoogleSignInException: ${e.code} ${e.description}');
      throw AuthFailureException(_friendlyGoogleError(e));
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(
        _friendlyFirebaseAuthError(e),
        code: e.code,
      );
    }
  }

  Future<AuthUserSession> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthFailureException('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AuthFailureException(
        'Password must be at least 6 characters long.',
      );
    }
    try {
      final cred = await _firebaseAuth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final session = _mapUser(cred.user);
      if (session == null) {
        throw const AuthFailureException('Could not sign in with email.');
      }
      return session;
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(
        _friendlyFirebaseAuthError(e),
        code: e.code,
      );
    }
  }

  Future<AuthUserSession> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = displayName.trim();
    if (trimmedName.isEmpty) {
      throw const AuthFailureException('Please enter your name.');
    }
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthFailureException('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AuthFailureException(
        'Please choose a password of at least 6 characters.',
      );
    }
    try {
      final cred = await _firebaseAuth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(trimmedName);
        await user.reload();
      }
      final refreshed = _firebaseAuth.currentUser ?? user;
      final session = _mapUser(refreshed);
      if (session == null) {
        throw const AuthFailureException('Could not create your account.');
      }
      return session;
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(
        _friendlyFirebaseAuthError(e),
        code: e.code,
      );
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthFailureException('Enter your email address first.');
    }
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: trimmedEmail);
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(
        _friendlyFirebaseAuthError(e),
        code: e.code,
      );
    }
  }

  Future<AuthUserSession> signInAsGuest() async {
    try {
      final cred = await _firebaseAuth.signInAnonymously();
      final session = _mapUser(cred.user);
      if (session == null) {
        throw const AuthFailureException('Could not start guest session.');
      }
      return session;
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(
        _friendlyFirebaseAuthError(e),
        code: e.code,
      );
    }
  }

  Future<void> signOut() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {
      // Ignore Google sign-out errors if user signed in via Email or Guest.
    }
    await _firebaseAuth.signOut();
  }

  AuthUserSession? _mapUser(User? user) {
    if (user == null) return null;
    final isGuest = user.isAnonymous;
    String provider = isGuest ? 'anonymous' : 'password';
    if (!isGuest) {
      for (final info in user.providerData) {
        if (info.providerId == 'google.com') {
          provider = 'google';
          break;
        }
      }
    }
    final name = (user.displayName ?? '').trim();
    final email = (user.email ?? '').trim();
    return AuthUserSession(
      uid: user.uid,
      isGuest: isGuest,
      authProvider: provider,
      displayName: name.isNotEmpty
          ? name
          : (isGuest
              ? 'Guest Citizen'
              : (email.contains('@') ? email.split('@').first : 'Citizen')),
      email: email,
    );
  }

  String _friendlyGoogleError(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Google sign-in was cancelled.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google sign-in was interrupted. Please try again.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Google sign-in is not configured for this build.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Play Services are unavailable or out of date.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Could not open Google account picker on this device.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'The selected Google account does not match. Please try again.';
      case GoogleSignInExceptionCode.unknownError:
        return error.description?.isNotEmpty == true
            ? 'Google sign-in failed: ${error.description}'
            : 'Google sign-in failed. Please check your connection and try again.';
    }
  }

  String _friendlyFirebaseAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address does not look valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password. Please check and try again.';
      case 'email-already-in-use':
        return 'An account already exists with that email. Try signing in instead.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 6 characters).';
      case 'network-request-failed':
        return 'No internet connection. Please connect and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a minute and try again.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
}
