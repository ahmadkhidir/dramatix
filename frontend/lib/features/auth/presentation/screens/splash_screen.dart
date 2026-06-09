/// Splash screen — branded loading while app initializes.
///
/// Shows the Dramatix logo with animated stage-lighting effect.
/// Checks Firebase Auth session and auto-routes accordingly:
///   - Authenticated → Dashboard
///   - Not authenticated → Sign In
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_state.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => SplashScreenState();
}

class SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  bool _checkedAuth = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Check auth state and navigate. Called after the splash animation
  /// completes and the auth cubit has resolved the session.
  void _navigateBasedOnAuth(AuthStatus status) {
    if (_checkedAuth) return;
    _checkedAuth = true;

    if (!mounted) return;

    if (status == AuthStatus.authenticated) {
      context.go('/dashboard');
    } else if (status == AuthStatus.unauthenticated) {
      context.go('/sign-in');
    }
    // If status is still unknown (rare), wait for the cubit to update.
  }

  @override
  Widget build(BuildContext context) {
    // Watch auth state and navigate once resolved.
    final authState = context.select((AuthBloc bloc) => bloc.state);

    // Navigate once auth status is known.
    if (authState.status != AuthStatus.unknown) {
      // Use addPostFrameCallback to avoid building during build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateBasedOnAuth(authState.status);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E), // Backstage Black
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo mark with radial stage-light glow
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [
                      Color(0xFFD4343E), // Dramatic Crimson
                      Color(0xFF1A1A2E), // Backstage Black
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFD4343E).withValues(alpha: 0.4),
                      blurRadius: 40,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.theater_comedy,
                  color: Colors.white,
                  size: 48,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Dramatix',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your characters are waiting.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white70,
                    ),
              ),
              const SizedBox(height: 48),
              // Loading indicator shown while auth state is resolving
              if (authState.status == AuthStatus.unknown)
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
