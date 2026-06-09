/// Sign In / Sign Up screen.
///
/// Supports three auth methods:
///   - Continue with Apple
///   - Continue with Google
///   - Continue with Email (expands to inline form)
///
/// Email form supports Sign In and Create Account modes,
/// plus a Forgot Password flow via Firebase password reset.
///
/// See docs/Dramatix/screens.md#2-sign-in--sign-up.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_event.dart';
import 'package:dramatix/core/theme/app_colors.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  /// Toggle between Sign In and Create Account mode.
  bool _isSignUp = false;

  /// Whether the email form is expanded.
  bool _emailExpanded = false;

  /// Controllers for the email form fields.
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  /// Whether a submission is in progress.
  bool _submitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleAppleSignIn() async {
    setState(() => _submitting = true);
    context.read<AuthBloc>().add(const AuthSignInWithApple());
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _submitting = true);
    context.read<AuthBloc>().add(const AuthSignInWithGoogle());
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _handleEmailSubmit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) return;

    setState(() => _submitting = true);

    final auth = context.read<AuthBloc>();
    if (_isSignUp) {
      auth.add(AuthSignUpWithEmail(email: email, password: password));
    } else {
      auth.add(AuthSignInWithEmail(email: email, password: password));
    }

    if (mounted) setState(() => _submitting = false);
  }

  void _handleForgotPassword() {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      // Clear error and show prompt hint
      return;
    }
    context.read<AuthBloc>().add(AuthSendPasswordReset(email));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset email sent. Check your inbox.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch only the authError from the cubit (avoids full rebuilds).
    final error = context.select((AuthBloc bloc) => bloc.state.authError);

    return Scaffold(
      backgroundColor: AppColors.backstageBlack,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.dramaticCrimson,
                        AppColors.backstageBlack,
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.theater_comedy,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),

                // Tagline
                Text(
                  'Your characters are waiting.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white70,
                      ),
                ),
                const SizedBox(height: 40),

                // Error message
                if (error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.errorRed.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      error,
                      style: const TextStyle(color: AppColors.errorRed),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Provider buttons
                _AuthButton(
                  providerIcon: Icons.apple,
                  label: 'Continue with Apple',
                  onPressed: _submitting ? null : _handleAppleSignIn,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
                const SizedBox(height: 12),
                _AuthButton(
                  providerIcon: Icons.g_mobiledata,
                  label: 'Continue with Google',
                  onPressed: _submitting ? null : _handleGoogleSignIn,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                ),
                const SizedBox(height: 12),
                _AuthButton(
                  providerIcon: Icons.email_outlined,
                  label: 'Continue with Email',
                  onPressed: () {
                    setState(() => _emailExpanded = !_emailExpanded);
                  },
                  backgroundColor: AppColors.sceneGray.withValues(alpha: 0.2),
                  foregroundColor: Colors.white,
                ),

                // Email form
                if (_emailExpanded) ...[
                  const SizedBox(height: 16),
                  if (_isSignUp)
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        hintText: 'Display Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.next,
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      hintText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      hintText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                    style: const TextStyle(color: Colors.white),
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _handleEmailSubmit(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _submitting ? null : _handleEmailSubmit,
                      child: _submitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Mode toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _isSignUp
                            ? 'Already have an account?'
                            : "Don't have an account?",
                        style: const TextStyle(color: Colors.white70),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _isSignUp = !_isSignUp);
                        },
                        child: Text(_isSignUp ? 'Sign In' : 'Create Account'),
                      ),
                    ],
                  ),

                  // Forgot password (sign-in mode only)
                  if (!_isSignUp)
                    TextButton(
                      onPressed: _handleForgotPassword,
                      child: const Text('Forgot Password?'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A styled authentication provider button.
class _AuthButton extends StatelessWidget {
  final IconData? providerIcon;
  final String label;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;

  const _AuthButton({
    this.providerIcon,
    required this.label,
    required this.onPressed,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: providerIcon != null
            ? Icon(providerIcon, color: foregroundColor)
            : const SizedBox.shrink(),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
