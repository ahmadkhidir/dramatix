/// Onboarding Wizard — guided first-time experience.
///
/// Full 5-step wizard will be implemented in Slice 1.14.
/// For Slice 1.2/1.3, this is a placeholder that allows the user
/// to skip directly to the Dashboard, marking onboarding as complete.
///
/// See docs/Dramatix/screens.md#3-onboarding-wizard.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_event.dart';
import 'package:dramatix/core/theme/app_colors.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authBloc = context.read<AuthBloc>();

    return Scaffold(
      backgroundColor: AppColors.backstageBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // Welcome illustration placeholder
              Container(
                width: 120,
                height: 120,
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
                  size: 56,
                ),
              ),
              const SizedBox(height: 32),

              Text(
                'Ready to direct your first scene?',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              const Text(
                'Create characters, write dialogue, and bring your stories '
                'to life with AI-powered video generation.',
                style: TextStyle(color: Colors.white70, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Value prop bullets
              const _BulletPoint(icon: Icons.people, text: 'Character-driven stories'),
              const _BulletPoint(icon: Icons.record_voice_over, text: 'Fully voiced dialogue'),
              const _BulletPoint(icon: Icons.smart_display, text: 'One-tap video generation'),

              const Spacer(),

              // Start Onboarding — redirects to full wizard (future)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    // For now, skip straight to dashboard.
                    // Full wizard implemented in Slice 1.14.
                    authBloc.add(const AuthCompleteOnboarding());
                    context.go('/dashboard');
                  },
                  child: const Text('Get Started'),
                ),
              ),
              const SizedBox(height: 12),

              // Skip wizard
              TextButton(
                onPressed: () {
                  authBloc.add(const AuthCompleteOnboarding());
                  context.go('/dashboard');
                },
                child: const Text(
                  "I know what I'm doing — take me to the Dashboard",
                  style: TextStyle(color: Colors.white54),
                ),
              ),

              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulletPoint extends StatelessWidget {
  final IconData icon;
  final String text;
  const _BulletPoint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.stageGold),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(color: Colors.white70, fontSize: 15)),
        ],
      ),
    );
  }
}
