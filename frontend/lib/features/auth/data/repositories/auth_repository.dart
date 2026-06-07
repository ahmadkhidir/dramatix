/// Firebase Authentication service.
///
/// Wraps Firebase Auth SDK calls for sign-in, sign-up, sign-out,
/// and JWT token retrieval. Exposes a stream of auth state changes
/// so the app can react to sign-in/sign-out events.
library;

import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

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
