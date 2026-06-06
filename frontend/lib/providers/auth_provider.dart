/// Authentication state provider.
///
/// Manages the current auth session state (signed in/out, user data)
/// and exposes it to the widget tree via ChangeNotifier.
///
/// Listens to Firebase auth state changes and updates the app state
/// accordingly. Also handles the auth lifecycle:
/// - Splash → check session → Dashboard or Sign In
/// - Sign In → Dashboard
/// - Sign Out → Sign In
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

/// Represents the current authentication state of the app.
enum AuthStatus {
  /// App is checking for an existing session (splash screen).
  unknown,

  /// User is authenticated.
  authenticated,

  /// User is not authenticated.
  unauthenticated,
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService})
      : _authService = authService ?? AuthService() {
    _listenToAuthChanges();
  }

  final AuthService _authService;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  String? _authError;
  bool _isNewUser = false;

  /// The underlying auth service (exposed for ServicesProvider injection).
  AuthService get authService => _authService;

  /// Current authentication status.
  AuthStatus get status => _status;

  /// The Firebase user object, or null if not signed in.
  User? get user => _user;

  /// Whether the user is currently authenticated.
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// Whether this is the user's first-ever sign-in (for onboarding routing).
  bool get isNewUser => _isNewUser;

  /// The latest auth error message, or null.
  String? get authError => _authError;

  /// The current user's ID token (JWT), ready for API calls.
  Future<String?> get idToken => _authService.getIdToken();

  /// Mark the user as having completed (or skipped) onboarding.
  void completeOnboarding() {
    _isNewUser = false;
    notifyListeners();
  }

  /// Clear any displayed auth error.
  void clearError() {
    _authError = null;
    notifyListeners();
  }

  void _listenToAuthChanges() {
    _authService.authStateChanges.listen((User? user) {
      // Detect first-ever sign-in by comparing creation time with
      // last sign-in time (within a 60-second window).
      final wasAuthenticated = _user != null;
      final isFirstSignIn = user != null &&
          !wasAuthenticated &&
          user.metadata.creationTime != null &&
          user.metadata.lastSignInTime != null &&
          user.metadata.lastSignInTime!
                  .difference(user.metadata.creationTime!)
                  .inSeconds <
              60;

      _user = user;
      _status = user != null
          ? AuthStatus.authenticated
          : AuthStatus.unauthenticated;
      _isNewUser = isFirstSignIn;
      _authError = null;
      notifyListeners();
    });
  }

  /// Sign in with Apple.
  Future<void> signInWithApple() async {
    try {
      _authError = null;
      await _authService.signInWithApple();
    } on FirebaseAuthException catch (e) {
      _authError = _mapFirebaseError(e);
      notifyListeners();
    }
  }

  /// Sign in with Google.
  Future<void> signInWithGoogle() async {
    try {
      _authError = null;
      await _authService.signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      _authError = _mapFirebaseError(e);
      notifyListeners();
    }
  }

  /// Sign in with email and password.
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      _authError = null;
      await _authService.signInWithEmail(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      _authError = _mapFirebaseError(e);
      notifyListeners();
    }
  }

  /// Create a new account with email and password.
  Future<void> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      _authError = null;
      await _authService.signUpWithEmail(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      _authError = _mapFirebaseError(e);
      notifyListeners();
    }
  }

  /// Send a password reset email for the given address.
  Future<void> sendPasswordReset(String email) async {
    try {
      _authError = null;
      await _authService.sendPasswordResetEmail(email);
    } on FirebaseAuthException catch (e) {
      _authError = _mapFirebaseError(e);
      notifyListeners();
    }
  }

  /// Sign out the current user.
  Future<void> signOut() async {
    await _authService.signOut();
  }

  /// Map Firebase error codes to user-friendly messages.
  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'account-exists-with-different-credential':
        return 'This email is linked to a different sign-in method.';
      default:
        return e.message ?? 'An unexpected error occurred.';
    }
  }
}
