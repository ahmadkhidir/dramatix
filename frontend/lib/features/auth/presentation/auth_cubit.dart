/// Authentication Cubit — manages auth lifecycle via Cubit from flutter_bloc.
///
/// Replaces the old AuthProvider (ChangeNotifier). Listens to Firebase
/// auth state changes and emits AuthState snapshots. Exposes methods for
/// sign-in, sign-up, password reset, and sign-out.
///
/// Also detects first-ever sign-in by comparing creation time with
/// last sign-in time (within a 60-second window) to trigger onboarding.
library;

import 'package:bloc/bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:dramatix/features/auth/data/auth_service.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({AuthService? authService})
      : _authService = authService ?? AuthService(),
        super(const AuthState()) {
    _listenToAuthChanges();
  }

  final AuthService _authService;

  /// The underlying auth service (exposed for ApiClient injection).
  AuthService get authService => _authService;

  /// Listen to Firebase auth state changes and emit new AuthState snapshots.
  void _listenToAuthChanges() {
    _authService.authStateChanges.listen((User? user) {
      // Detect first-ever sign-in by comparing creation time with
      // last sign-in time (within a 60-second window).
      final wasAuthenticated = state.user != null;
      final isFirstSignIn = user != null &&
          !wasAuthenticated &&
          user.metadata.creationTime != null &&
          user.metadata.lastSignInTime != null &&
          user.metadata.lastSignInTime!
                  .difference(user.metadata.creationTime!)
                  .inSeconds <
              60;

      emit(state.copyWith(
        status: user != null
            ? AuthStatus.authenticated
            : AuthStatus.unauthenticated,
        user: user,
        isNewUser: isFirstSignIn,
        clearError: true,
      ));
    });
  }

  /// Mark the user as having completed (or skipped) onboarding.
  void completeOnboarding() {
    emit(state.copyWith(isNewUser: false));
  }

  /// Clear any displayed auth error.
  void clearError() {
    emit(state.copyWith(clearError: true));
  }

  /// Sign in with Apple.
  Future<void> signInWithApple() async {
    try {
      await _authService.signInWithApple();
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Sign in with Google.
  Future<void> signInWithGoogle() async {
    try {
      await _authService.signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Sign in with email and password.
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _authService.signInWithEmail(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Create a new account with email and password.
  Future<void> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _authService.signUpWithEmail(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Send a password reset email for the given address.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _authService.sendPasswordResetEmail(email);
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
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
