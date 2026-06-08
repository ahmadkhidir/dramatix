/// Firebase Authentication service.
///
/// Wraps Firebase Auth SDK calls for sign-in, sign-up, sign-out,
/// and JWT token retrieval. Exposes a stream of auth state changes
/// so the app can react to sign-in/sign-out events.
///
/// Also persists the onboarding-completed flag via [SharedPreferences]
/// so that returning users skip the onboarding wizard on subsequent launches.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? firebaseAuth,
    SharedPreferences? sharedPreferences,
  })  : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _prefsFuture =
            sharedPreferences != null
                ? Future.value(sharedPreferences)
                : SharedPreferences.getInstance();

  final FirebaseAuth _auth;
  final Future<SharedPreferences> _prefsFuture;

  static const _onboardingCompleteKey = 'auth.onboarding_complete';

  /// Stream of auth state changes (user signed in, signed out, token refresh).
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// The currently signed-in user, or null.
  User? get currentUser => _auth.currentUser;

  /// Whether a user is currently authenticated.
  bool get isSignedIn => currentUser != null;

  /// Get the current user's ID token (JWT) for API calls.
  /// Returns null if not signed in.
  Future<String?> getIdToken() async {
    return currentUser?.getIdToken();
  }

  /// Whether the user has completed the onboarding wizard.
  ///
  /// Returns `false` if the value has never been written (first launch).
  Future<bool> hasCompletedOnboarding() async {
    final prefs = await _prefsFuture;
    return prefs.getBool(_onboardingCompleteKey) ?? false;
  }

  /// Persist that the user has completed the onboarding wizard.
  ///
  /// After this call, [hasCompletedOnboarding] returns `true` on all
  /// subsequent app launches for this device.
  Future<void> completeOnboarding() async {
    final prefs = await _prefsFuture;
    await prefs.setBool(_onboardingCompleteKey, true);
  }

  /// Sign in with Apple (iOS/macOS).
  ///
  /// Throws [FirebaseAuthException] on failure.
  Future<UserCredential> signInWithApple() async {
    final appleProvider = AppleAuthProvider();
    return _auth.signInWithProvider(appleProvider);
  }

  /// Sign in with Google.
  ///
  /// Throws [FirebaseAuthException] on failure.
  Future<UserCredential> signInWithGoogle() async {
    final googleProvider = GoogleAuthProvider();
    return _auth.signInWithProvider(googleProvider);
  }

  /// Sign in with email and password.
  ///
  /// Throws [FirebaseAuthException] on failure.
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Create a new account with email and password.
  ///
  /// Automatically signs the user in on success.
  /// Throws [FirebaseAuthException] on failure.
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Send a password reset email.
  ///
  /// Throws [FirebaseAuthException] on failure.
  Future<void> sendPasswordResetEmail(String email) async {
    return _auth.sendPasswordResetEmail(email: email);
  }

  /// Sign out the current user.
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
