/// Unit tests for [AuthBloc] state transitions.
///
/// Uses a [FakeAuthRepository] to control auth state without Firebase.
/// Tests cover: initial state, sign-in success/error, sign-out,
/// onboarding persistence, and error mapping.
library;

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_event.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

// ── Fake AuthRepository ──────────────────────────────────────────────────────
//
// Implements [AuthRepository] without depending on Firebase or SharedPreferences.
// Exposes a stream controller so tests can inject [User]? events to simulate
// sign-in/sign-out transitions from Firebase's auth state listener.

class FakeAuthRepository implements AuthRepository {
  final _authController = StreamController<User?>.broadcast();

  // Configurable responses
  bool _signInSuccess = true;
  bool _signUpSuccess = true;
  bool _passwordResetSuccess = true;
  bool _hasCompletedOnboarding = false;
  Exception? _signInError;
  String _lastSignOutCall = '';
  String _lastPasswordResetEmail = '';

  // Track method calls for verification
  int signInWithAppleCalls = 0;
  int signInWithGoogleCalls = 0;
  int signInWithEmailCalls = 0;
  int signUpWithEmailCalls = 0;
  int signOutCalls = 0;
  int completeOnboardingCalls = 0;

  /// Inject a user into the auth stream (simulates Firebase auth state change).
  void emitUser(User? user) => _authController.add(user);

  /// Configure responses for test scenarios.
  void configure({
    bool signInSuccess = true,
    bool signUpSuccess = true,
    bool passwordResetSuccess = true,
    bool hasCompletedOnboarding = false,
    Exception? signInError,
  }) {
    _signInSuccess = signInSuccess;
    _signUpSuccess = signUpSuccess;
    _passwordResetSuccess = passwordResetSuccess;
    _hasCompletedOnboarding = hasCompletedOnboarding;
    _signInError = signInError;
  }

  // ── AuthRepository interface ───────────────────────────────────────────────

  @override
  Stream<User?> get authStateChanges => _authController.stream;

  @override
  User? get currentUser => null;

  @override
  bool get isSignedIn => currentUser != null;

  @override
  Future<String?> getIdToken() async => null;

  @override
  Future<bool> hasCompletedOnboarding() async => _hasCompletedOnboarding;

  @override
  Future<void> completeOnboarding() async {
    completeOnboardingCalls++;
    _hasCompletedOnboarding = true;
  }

  @override
  Future<UserCredential> signInWithApple() async {
    signInWithAppleCalls++;
    if (_signInError != null) throw _signInError!;
    if (!_signInSuccess) throw FirebaseAuthException(code: 'user-disabled');
    return _createMockCredential();
  }

  @override
  Future<UserCredential> signInWithGoogle() async {
    signInWithGoogleCalls++;
    if (_signInError != null) throw _signInError!;
    if (!_signInSuccess) throw FirebaseAuthException(code: 'network-request-failed');
    return _createMockCredential();
  }

  @override
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    signInWithEmailCalls++;
    if (_signInError != null) throw _signInError!;
    if (!_signInSuccess) throw FirebaseAuthException(code: 'wrong-password');
    return _createMockCredential();
  }

  @override
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    signUpWithEmailCalls++;
    if (_signInError != null) throw _signInError!;
    if (!_signUpSuccess) throw FirebaseAuthException(code: 'email-already-in-use');
    return _createMockCredential();
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    _lastPasswordResetEmail = email;
    if (!_passwordResetSuccess) throw FirebaseAuthException(code: 'user-not-found');
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _lastSignOutCall = 'signOut';
  }

  /// Helper to create a mock [UserCredential] for successful auth calls.
  UserCredential _createMockCredential() {
    // Use firebase_auth_mocks to create a MockUser if available,
    // otherwise return a minimal UserCredential-like object.
    return _MockUserCredential();
  }

  void dispose() => _authController.close();
}

/// Minimal [UserCredential] stub for testing.
class _MockUserCredential implements UserCredential {
  @override
  User? get user => null;
  @override
  AdditionalUserInfo? get additionalUserInfo => null;
  @override
  AuthCredential? get credential => null;
}

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late FakeAuthRepository authRepository;
  late AuthBloc authBloc;

  setUp(() {
    authRepository = FakeAuthRepository();
    authBloc = AuthBloc(authRepository: authRepository);
  });

  tearDown(() {
    authBloc.close();
    authRepository.dispose();
  });

  group('AuthBloc', () {
    // ── Initial State ────────────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'emits initial state with AuthStatus.unknown',
      build: () => authBloc,
      verify: (bloc) {
        expect(bloc.state.status, AuthStatus.unknown);
        expect(bloc.state.user, isNull);
        expect(bloc.state.isNewUser, isFalse);
        expect(bloc.state.authError, isNull);
      },
    );

    // ── Auth Status Changes ──────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'transitions to unauthenticated when Firebase emits null user',
      build: () => authBloc,
      act: (bloc) => authRepository.emitUser(null),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.unauthenticated)
            .having((s) => s.user, 'user', isNull),
      ],
    );

    // ── Sign Out ─────────────────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'dispatches sign-out to repository on AuthSignOut',
      build: () => authBloc,
      act: (bloc) => bloc.add(const AuthSignOut()),
      verify: (_) {
        expect(authRepository.signOutCalls, 1);
      },
    );

    // ── Error Mapping ────────────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'emits error state on email sign-in failure (wrong-password)',
      build: () {
        authRepository.configure(signInSuccess: false);
        return AuthBloc(authRepository: authRepository);
      },
      act: (bloc) => bloc.add(
        const AuthSignInWithEmail(email: 'test@test.com', password: 'wrong'),
      ),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.authError, 'authError',
                'Incorrect password. Please try again.',),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits error state on email sign-up failure (email-already-in-use)',
      build: () {
        authRepository.configure(signUpSuccess: false);
        return AuthBloc(authRepository: authRepository);
      },
      act: (bloc) => bloc.add(
        const AuthSignUpWithEmail(email: 'test@test.com', password: '123456'),
      ),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.authError, 'authError',
                'An account already exists with this email.',),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits error state for user-disabled',
      build: () {
        authRepository.configure(
          signInSuccess: false,
          signInError: FirebaseAuthException(code: 'user-disabled'),
        );
        return AuthBloc(authRepository: authRepository);
      },
      act: (bloc) => bloc.add(const AuthSignInWithApple()),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.authError, 'authError',
                'This account has been disabled. Contact support.',),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'silently ignores Google sign-in cancellation',
      build: () {
        authRepository.configure(
          signInSuccess: false,
          signInError: FirebaseAuthException(code: 'canceled'),
        );
        return AuthBloc(authRepository: authRepository);
      },
      act: (bloc) => bloc.add(const AuthSignInWithGoogle()),
      // No state change emitted — cancellation is a no-op
      expect: () => [],
    );

    // ── Onboarding Persistence ───────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'marks onboarding complete and persists via repository',
      build: () => authBloc,
      act: (bloc) => bloc.add(const AuthCompleteOnboarding()),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.isNewUser, 'isNewUser', false),
      ],
      verify: (_) {
        expect(authRepository.completeOnboardingCalls, 1);
      },
    );

    // ── Clear Error ──────────────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'clears auth error on AuthClearError',
      build: () => authBloc,
      seed: () => const AuthState(authError: 'Some error'),
      act: (bloc) => bloc.add(const AuthClearError()),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.authError, 'authError', isNull),
      ],
    );

    // ── Password Reset ───────────────────────────────────────────────────────

    blocTest<AuthBloc, AuthState>(
      'calls password reset on AuthSendPasswordReset',
      build: () => authBloc,
      act: (bloc) => bloc.add(
        const AuthSendPasswordReset('user@test.com'),
      ),
      verify: (_) {
        expect(authRepository._lastPasswordResetEmail, 'user@test.com');
      },
    );

    blocTest<AuthBloc, AuthState>(
      'emits error on password reset failure',
      build: () {
        authRepository.configure(passwordResetSuccess: false);
        return AuthBloc(authRepository: authRepository);
      },
      act: (bloc) => bloc.add(
        const AuthSendPasswordReset('unknown@test.com'),
      ),
      expect: () => [
        isA<AuthState>()
            .having((s) => s.authError, 'authError',
                'No account found with this email.',),
      ],
    );
  });
}
