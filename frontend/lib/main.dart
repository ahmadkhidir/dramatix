/// Dramatix — AI-powered dialogue-driven video story generation.
///
/// Entry point. Initializes Firebase Auth and launches the app
/// with Cubit-based state management and go_router navigation.
library dramatix;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:dramatix/app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase initialization.
  // In local dev without Firebase credentials, this will fail gracefully
  // and the app runs with mock auth. In CI/staging/prod, Firebase must
  // be configured with the appropriate google-services.json / GoogleService-Info.plist.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase not configured — app runs with mock auth service.
    debugPrint('Firebase not initialized — running in mock auth mode.');
  }

  runApp(const DramatixApp());
}
