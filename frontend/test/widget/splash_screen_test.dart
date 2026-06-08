/// Widget smoke tests for auth screens.
///
/// These are minimal "does it render" tests — verifying the widget tree
/// constructs without errors. Full interaction tests belong in integration tests.
library;

import 'package:dramatix/features/auth/data/repositories/auth_repository.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:dramatix/features/auth/presentation/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../unit/auth_bloc_test.dart';

Widget wrapWithAuthBloc(AuthBloc authBloc, Widget child) {
  return BlocProvider<AuthBloc>.value(
    value: authBloc,
    child: MaterialApp(home: child),
  );
}

void main() {
  late FakeAuthRepository authRepository;
  late AuthBloc authBloc;

  setUp(() {
    authRepository = FakeAuthRepository();
    authBloc = AuthBloc(authRepository: authRepository);
  });

  tearDown(() {
    authBloc.close();
    authRepository.dispose();
  });

  group('SplashScreen', () {
    testWidgets('loads without crashing', (tester) async {
      await tester.pumpWidget(
        wrapWithAuthBloc(authBloc, const SplashScreen()),
      );
      expect(find.byType(SplashScreen), findsOneWidget);
    });
  });

  group('SignInScreen', () {
    testWidgets('loads without crashing', (tester) async {
      await tester.pumpWidget(wrapSignInScreenHelper(authBloc));
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });
}

Widget wrapSignInScreenHelper(AuthBloc authBloc) {
  return wrapWithAuthBloc(authBloc, const SignInScreen());
}
