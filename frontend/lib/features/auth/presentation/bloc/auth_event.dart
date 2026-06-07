/// Auth events — dispatched to [AuthBloc] to trigger state changes.
library;

import 'package:firebase_auth/firebase_auth.dart';

/// Base class for all auth events.
sealed class AuthEvent {
  const AuthEvent();
}

/// Firebase auth state changed (sign-in, sign-out, token refresh).
final class AuthStatusChanged extends AuthEvent {
  const AuthStatusChanged(this.user);
  final User? user;
}

/// Sign in with Apple.
final class AuthSignInWithApple extends AuthEvent {
  const AuthSignInWithApple();
}

/// Sign in with Google.
final class AuthSignInWithGoogle extends AuthEvent {
  const AuthSignInWithGoogle();
}

/// Sign in with email and password.
final class AuthSignInWithEmail extends AuthEvent {
  const AuthSignInWithEmail({
    required this.email,
    required this.password,
  });
  final String email;
  final String password;
}

/// Create a new account with email and password.
final class AuthSignUpWithEmail extends AuthEvent {
  const AuthSignUpWithEmail({
    required this.email,
    required this.password,
  });
  final String email;
  final String password;
}

/// Send a password reset email.
final class AuthSendPasswordReset extends AuthEvent {
  const AuthSendPasswordReset(this.email);
  final String email;
}

/// Sign out the current user.
final class AuthSignOut extends AuthEvent {
  const AuthSignOut();
}

/// Mark onboarding as complete (clears isNewUser flag).
final class AuthCompleteOnboarding extends AuthEvent {
  const AuthCompleteOnboarding();
}

/// Clear any displayed auth error.
final class AuthClearError extends AuthEvent {
  const AuthClearError();
}
