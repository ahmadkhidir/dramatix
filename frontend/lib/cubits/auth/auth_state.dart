/// Auth state — immutable snapshot of the current authentication session.
///
/// Replaces the mutable properties previously managed by AuthProvider.
library;

import 'package:firebase_auth/firebase_auth.dart';

/// Represents the current authentication state of the app.
enum AuthStatus {
  /// App is checking for an existing session (splash screen).
  unknown,

  /// User is authenticated.
  authenticated,

  /// User is not authenticated.
  unauthenticated,
}

/// Immutable auth state emitted by [AuthCubit].
class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isNewUser = false,
    this.authError,
  });

  /// Current authentication status.
  final AuthStatus status;

  /// The Firebase user object, or null if not signed in.
  final User? user;

  /// Whether this is the user's first-ever sign-in (for onboarding routing).
  final bool isNewUser;

  /// The latest auth error message, or null.
  final String? authError;

  /// Whether the user is currently authenticated.
  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// Create a copy with optional field overrides.
  AuthState copyWith({
    AuthStatus? status,
    User? user,
    bool? isNewUser,
    String? authError,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isNewUser: isNewUser ?? this.isNewUser,
      authError: clearError ? null : (authError ?? this.authError),
    );
  }
}
