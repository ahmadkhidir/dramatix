/// go_router configuration for Dramatix.
///
/// Uses `StatefulShellRoute.indexedStack` for the four-tab bottom
/// navigation shell (Dashboard, My Stories, Cast Library, Profile).
/// Detail screens (Story Detail, New Story, Settings, Credits) are
/// top-level routes pushed on top of the shell.
///
/// Auth gating via redirect: unauthenticated users are redirected
/// to Sign In when accessing protected routes. Uses [GoRouterRefreshStream]
/// to listen for [AuthCubit] state changes via [_CubitListenable].
///
/// Phase 1 routes are defined here; Phase 2/3 routes added in later slices.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/features/auth/presentation/auth_cubit.dart';
import 'package:dramatix/features/auth/presentation/auth_state.dart';
import 'package:dramatix/features/auth/presentation/app_shell.dart';
import 'package:dramatix/features/characters/presentation/cast_library_screen.dart';
import 'package:dramatix/features/characters/presentation/character_create_screen.dart';
import 'package:dramatix/features/characters/presentation/character_detail_screen.dart';
import 'package:dramatix/features/stories/presentation/dashboard_screen.dart';
import 'package:dramatix/features/scenes/presentation/dialogue_editor_screen.dart';
import 'package:dramatix/features/stories/presentation/my_stories_screen.dart';
import 'package:dramatix/features/stories/presentation/new_story_screen.dart';
import 'package:dramatix/features/auth/presentation/onboarding_screen.dart';
import 'package:dramatix/features/profile/presentation/profile_screen.dart';
import 'package:dramatix/features/scenes/presentation/scene_planner_screen.dart';
import 'package:dramatix/features/auth/presentation/sign_in_screen.dart';
import 'package:dramatix/features/auth/presentation/splash_screen.dart';
import 'package:dramatix/features/stories/presentation/story_detail_screen.dart';
import 'package:dramatix/features/stories/presentation/story_review_screen.dart';

/// Creates and configures the GoRouter instance with all app routes.
class AppRouter {
  AppRouter._();

  /// Create the router with auth gating, using the given [authCubit]
  /// to determine whether the user has access to protected routes.
  ///
  /// Uses [_CubitListenable] to rebuild the router when auth state changes.
  static GoRouter create(AuthCubit authCubit) {
    return GoRouter(
      initialLocation: '/splash',
      debugLogDiagnostics: true,
      refreshListenable: _CubitListenable(authCubit),
      redirect: (context, state) {
        final authState = authCubit.state;
        final isAuthenticated = authState.isAuthenticated;
        final isNewUser = authState.isNewUser;
        final isOnSplash = state.matchedLocation == '/splash';
        final isOnSignIn = state.matchedLocation == '/sign-in';
        final isOnOnboarding = state.matchedLocation == '/onboarding';
        final isAuthUnknown = authState.status == AuthStatus.unknown;

        // Wait for auth state to resolve on splash screen.
        if (isOnSplash && isAuthUnknown) return null;

        // Not authenticated → restrict to splash and sign-in.
        if (!isAuthenticated) {
          if (isOnSplash || isOnSignIn) return null;
          return '/sign-in';
        }

        // Authenticated → redirect splash/sign-in to appropriate destination.
        if (isAuthenticated && (isOnSplash || isOnSignIn)) {
          if (isNewUser && !isOnOnboarding) return '/onboarding';
          return '/dashboard';
        }

        // Authenticated new user who hasn't visited onboarding yet.
        if (isAuthenticated && isNewUser && !isOnOnboarding) {
          return '/onboarding';
        }

        // Allowed through.
        return null;
      },
      routes: [
        // ── Auth Layer (no bottom nav) ──────────────────────────
        GoRoute(
          path: '/splash',
          name: 'splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/sign-in',
          name: 'signIn',
          builder: (context, state) => const SignInScreen(),
        ),
        GoRoute(
          path: '/onboarding',
          name: 'onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),

        // ── App Shell — 4-tab bottom navigation ─────────────────
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            // Branch 0 — Dashboard (Home)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/dashboard',
                  name: 'dashboard',
                  builder: (context, state) => const DashboardScreen(),
                ),
              ],
            ),

            // Branch 1 — My Stories
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/stories',
                  name: 'stories',
                  builder: (context, state) => const MyStoriesScreen(),
                ),
              ],
            ),

            // Branch 2 — Cast Library
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/cast-library',
                  name: 'castLibrary',
                  builder: (context, state) => const CastLibraryScreen(),
                ),
              ],
            ),

            // Branch 3 — Profile
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  name: 'profile',
                  builder: (context, state) => const ProfileScreen(),
                ),
              ],
            ),
          ],
        ),

        // ── Detail screens (pushed on top of the shell) ─────────
        GoRoute(
          path: '/story/new',
          name: 'newStory',
          builder: (context, state) => const NewStoryScreen(),
        ),
        GoRoute(
          path: '/story/:id',
          name: 'storyDetail',
          builder: (context, state) => StoryDetailScreen(
            storyId: state.pathParameters['id']!,
          ),
        ),

        // Character routes
        GoRoute(
          path: '/character/new',
          name: 'characterNew',
          builder: (context, state) => const CharacterCreateScreen(),
        ),
        GoRoute(
          path: '/character/:id',
          name: 'characterDetail',
          builder: (context, state) => CharacterDetailScreen(
            characterId: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: '/character/:id/edit',
          name: 'characterEdit',
          builder: (context, state) => CharacterCreateScreen(
            storyId: state.uri.queryParameters['story_id'],
          ),
        ),

        // ── Wizard screens (pushed on top of shell) ──────────────
        GoRoute(
          path: '/story/:storyId/scenes',
          name: 'scenePlanner',
          builder: (context, state) => ScenePlannerScreen(
            storyId: state.pathParameters['storyId']!,
          ),
        ),
        GoRoute(
          path: '/story/:storyId/dialogue',
          name: 'dialogueEditor',
          builder: (context, state) => DialogueEditorScreen(
            storyId: state.pathParameters['storyId']!,
          ),
        ),
        GoRoute(
          path: '/story/:storyId/review',
          name: 'storyReview',
          builder: (context, state) => StoryReviewScreen(
            storyId: state.pathParameters['storyId']!,
          ),
        ),

        // Settings / Account (non-tab)
        GoRoute(
          path: '/settings',
          name: 'settings',
          builder: (context, state) => const TabPlaceholderScreen(
            title: 'Settings',
          ),
        ),
        GoRoute(
          path: '/credits',
          name: 'credits',
          builder: (context, state) => const TabPlaceholderScreen(
            title: 'Credit Management',
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Listenable adapter for Cubit → GoRouter
// ---------------------------------------------------------------------------

/// Wraps an [AuthCubit] stream into a [ChangeNotifier] so GoRouter can
/// rebuild routes when auth state changes.
///
/// GoRouter's `refreshListenable` expects a [Listenable]; this adapter
/// bridges the gap from the reactive [Cubit.stream].
class _CubitListenable extends ChangeNotifier {
  _CubitListenable(AuthCubit cubit) {
    _subscription = cubit.stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
