/// Dramatix root application widget.
///
/// Sets up BloC-based state management with [AuthCubit] and service
/// injection via [RepositoryProvider]. Configures MaterialApp with
/// go_router routing and theme.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:dramatix/features/auth/presentation/auth_cubit.dart';
import 'package:dramatix/features/auth/presentation/auth_state.dart';
import 'package:dramatix/core/di/services_provider.dart';
import 'package:dramatix/app/app_router.dart';
import 'package:dramatix/core/theme/app_theme.dart';

class DramatixApp extends StatefulWidget {
  const DramatixApp({super.key});

  @override
  State<DramatixApp> createState() => _DramatixAppState();
}

class _DramatixAppState extends State<DramatixApp> {
  /// Lazily created when auth is available.
  ServicesProvider? _services;

  @override
  void dispose() {
    _services?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AuthCubit(),
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, authState) {
          final authCubit = context.read<AuthCubit>();

          // Create ServicesProvider once and cache it in state.
          _services ??= ServicesProvider(
            authService: authCubit.authService,
          );

          return RepositoryProvider<ServicesProvider>.value(
            value: _services!,
            child: Builder(
              builder: (context) {
                final router = AppRouter.create(authCubit);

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
  }
}
