/// Dramatix root application widget.
///
/// Sets up Bloc-based state management with [AuthBloc] and repository
/// injection via [RepositoryProvider] chains. No manual DI container —
/// dependencies flow through the widget tree via flutter_bloc providers.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_state.dart';
import 'package:dramatix/features/characters/data/repositories/character_repository.dart';
import 'package:dramatix/features/prompts/data/repositories/prompt_repository.dart';
import 'package:dramatix/features/relationships/data/repositories/character_relationship_repository.dart';
import 'package:dramatix/features/profile/data/repositories/user_repository.dart';
import 'package:dramatix/features/scenes/data/repositories/scene_repository.dart';
import 'package:dramatix/features/stories/data/repositories/story_repository.dart';

import 'app_router.dart';
import 'package:dramatix/core/theme/app_theme.dart';

class DramatixApp extends StatelessWidget {
  const DramatixApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ── Repository layer (bottom-up) ──────────────────────────
    // AuthRepository is standalone (wraps Firebase Auth).
    // ApiClient depends on AuthRepository for JWT tokens.
    // Feature repositories depend on ApiClient.

    return RepositoryProvider<AuthRepository>(
      create: (_) => AuthRepository(),
      child: Builder(
        builder: (context) {
          final authRepo = context.read<AuthRepository>();

          return RepositoryProvider<ApiClient>(
            create: (_) => ApiClient(authRepository: authRepo),
            child: Builder(
              builder: (context) {
                final apiClient = context.read<ApiClient>();

                return MultiRepositoryProvider(
                  providers: [
                    RepositoryProvider<StoryRepository>(
                      create: (_) => StoryRepository(apiClient: apiClient),
                    ),
                    RepositoryProvider<CharacterRepository>(
                      create: (_) => CharacterRepository(apiClient: apiClient),
                    ),
                    RepositoryProvider<SceneRepository>(
                      create: (_) => SceneRepository(apiClient: apiClient),
                    ),
                    RepositoryProvider<PromptRepository>(
                      create: (_) => PromptRepository(apiClient: apiClient),
                    ),
                    RepositoryProvider<CharacterRelationshipRepository>(
                      create: (_) =>
                          CharacterRelationshipRepository(apiClient: apiClient),
                    ),
                    RepositoryProvider<UserRepository>(
                      create: (_) => UserRepository(apiClient: apiClient),
                    ),
                  ],
                  child: Builder(
                    builder: (context) {
                      // ── Bloc layer ──────────────────────────
                      return BlocProvider<AuthBloc>(
                        create: (_) => AuthBloc(
                          authRepository: context.read<AuthRepository>(),
                        ),
                        child: BlocBuilder<AuthBloc, AuthState>(
                          builder: (context, authState) {
                            final router = AppRouter.create(
                              context.read<AuthBloc>(),
                            );

                            return MaterialApp.router(
                              title: 'Dramatix',
                              debugShowCheckedModeBanner: false,
                              theme: AppTheme.lightTheme,
                              darkTheme: AppTheme.darkTheme,
                              themeMode: ThemeMode.system,
                              routerConfig: router,
                            );
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
