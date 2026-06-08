/// Authentication Bloc — manages auth lifecycle via the Bloc pattern.
///
/// Listens to Firebase auth state changes via [AuthRepository] and exposes
/// sign-in, sign-up, password reset, and sign-out methods as dispatched
/// [AuthEvent]s. Emits [AuthState] snapshots in response.
///
/// Detects first-ever sign-in by comparing creation time with last sign-in
/// time (within a 60-second window) to trigger onboarding.
library;

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState()) {
    _listenToAuthChanges();

    on<AuthStatusChanged>(_onAuthStatusChanged);
    on<AuthSignInWithApple>(_onSignInWithApple);
    on<AuthSignInWithGoogle>(_onSignInWithGoogle);
    on<AuthSignInWithEmail>(_onSignInWithEmail);
    on<AuthSignUpWithEmail>(_onSignUpWithEmail);
    on<AuthSendPasswordReset>(_onSendPasswordReset);
    on<AuthSignOut>(_onSignOut);
    on<AuthCompleteOnboarding>(_onCompleteOnboarding);
    on<AuthClearError>(_onClearError);
  }

  final AuthRepository _authRepository;
  StreamSubscription<User?>? _authSubscription;

  /// The underlying auth repository (exposed for ApiClient injection).
  AuthRepository get authRepository => _authRepository;

  /// Listen to Firebase auth state changes and dispatch [AuthStatusChanged].
  void _listenToAuthChanges() {
    _authSubscription = _authRepository.authStateChanges.listen((User? user) {
      add(AuthStatusChanged(user));
    });
  }

  /// Handle auth state change from Firebase stream.
  ///
  /// On sign-in, checks whether the user has already completed onboarding
  /// (persisted via SharedPreferences) and overrides [AuthState.isNewUser]
  /// accordingly, so returning users skip the wizard on subsequent launches.
  Future<void> _onAuthStatusChanged(
    AuthStatusChanged event,
    Emitter<AuthState> emit,
  ) async {
    final wasAuthenticated = state.user != null;
    final user = event.user;

    if (user == null) {
      // Signed out — unauthenticated state with user cleared.
      emit(state.copyWith(
        status: AuthStatus.unauthenticated,
        isNewUser: false,
        clearError: true,
        clearUser: true,
      ));
      return;
    }

    // Detect brand-new Firebase user (creationTime ≈ lastSignInTime).
    final isFirstFirebaseSignIn = user != null &&
        !wasAuthenticated &&
        user.metadata.creationTime != null &&
        user.metadata.lastSignInTime != null &&
        user.metadata.lastSignInTime!
                .difference(user.metadata.creationTime!)
                .inSeconds <
            60;

    // Load persisted onboarding state to override the heuristic.
    // If the user previously completed onboarding on any device session,
    // we skip the wizard even if this is technically a "new" Firebase account.
    final hasCompletedOnboarding =
        await _authRepository.hasCompletedOnboarding();

    emit(state.copyWith(
      status: AuthStatus.authenticated,
      user: user,
      // Show onboarding only for genuinely new users who haven't completed it.
      isNewUser: isFirstFirebaseSignIn && !hasCompletedOnboarding,
      clearError: true,
    ));
  }

  /// Handle Apple sign-in.
  Future<void> _onSignInWithApple(
    AuthSignInWithApple event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.signInWithApple();
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Handle Google sign-in.
  Future<void> _onSignInWithGoogle(
    AuthSignInWithGoogle event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      // User-triggered cancellation is not an error — silently ignore.
      if (e.code == 'canceled' ||
          e.code == 'web-context-cancelled' ||
          e.code == 'web-context-canceled') {
        return;
      }
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Handle email sign-in.
  Future<void> _onSignInWithEmail(
    AuthSignInWithEmail event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.signInWithEmail(
        email: event.email,
        password: event.password,
      );
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Handle email sign-up.
  Future<void> _onSignUpWithEmail(
    AuthSignUpWithEmail event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.signUpWithEmail(
        email: event.email,
        password: event.password,
      );
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Handle password reset.
  Future<void> _onSendPasswordReset(
    AuthSendPasswordReset event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _authRepository.sendPasswordResetEmail(event.email);
    } on FirebaseAuthException catch (e) {
      emit(state.copyWith(authError: _mapFirebaseError(e)));
    }
  }

  /// Handle sign-out.
  Future<void> _onSignOut(
    AuthSignOut event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.signOut();
  }

  /// Mark onboarding as complete and persist across app restarts.
  Future<void> _onCompleteOnboarding(
    AuthCompleteOnboarding event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.completeOnboarding();
    emit(state.copyWith(isNewUser: false));
  }

  /// Clear displayed error.
  void _onClearError(
    AuthClearError event,
    Emitter<AuthState> emit,
  ) {
    emit(state.copyWith(clearError: true));
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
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
