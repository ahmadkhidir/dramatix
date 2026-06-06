/// Dramatix root application widget.
///
/// Initializes Firebase Auth, sets up the AuthProvider and ServicesProvider
/// for state management, and configures MaterialApp with go_router and theme.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/services_provider.dart';
import 'routing/app_router.dart';
import 'theme/app_theme.dart';

class DramatixApp extends StatelessWidget {
  const DramatixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          // Create ServicesProvider once auth is available so we can
          // inject the AuthService into the ApiClient.
          return ChangeNotifierProvider(
            create: (_) => ServicesProvider(authService: auth.authService),
            child: Builder(
              builder: (context) {
                final router = AppRouter.create(auth);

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
