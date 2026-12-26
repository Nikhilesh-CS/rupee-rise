import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:rupee_rise/app/config.dart';

/// Outcome of initializing Firebase before mounting the app widget tree.
sealed class FirebaseBootstrapResult {
  const FirebaseBootstrapResult();
}

final class FirebaseBootstrapReady extends FirebaseBootstrapResult {
  const FirebaseBootstrapReady({required this.usingEmulator});

  final bool usingEmulator;
}

final class FirebaseBootstrapFailed extends FirebaseBootstrapResult {
  const FirebaseBootstrapFailed({required this.message});

  final String message;
}

/// Initializes Firebase Core, Firestore offline persistence, App Check
/// (monitoring mode), and optional local emulators in non-release builds.
///
/// No secrets or real Firebase credentials are stored in source control.
/// Production Android builds read `android/app/google-services.json`, which
/// is supplied locally (gitignored) or restored by CI from GitHub Secrets.
abstract final class FirebaseBootstrap {
  static Future<FirebaseBootstrapResult> initialize() async {
    const useEmulator = !kReleaseMode && AppConfig.useFirebaseEmulator;

    try {
      if (Firebase.apps.isEmpty) {
        if (useEmulator) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: 'demo-emulator-api-key',
              appId: '1:000000000000:android:0000000000000000000000',
              messagingSenderId: '000000000000',
              projectId: AppConfig.firebaseEmulatorProjectId,
            ),
          );
        } else {
          await Firebase.initializeApp();
        }
      }

      final firestore = FirebaseFirestore.instance;
      firestore.settings = const Settings(persistenceEnabled: true);

      if (useEmulator) {
        await FirebaseAuth.instance.useAuthEmulator(
          AppConfig.firebaseEmulatorHost,
          AppConfig.firebaseAuthEmulatorPort,
        );
        firestore.useFirestoreEmulator(
          AppConfig.firebaseEmulatorHost,
          AppConfig.firebaseFirestoreEmulatorPort,
        );
      } else {
        // Monitoring mode only: never block sign-in if Play Integrity fails on
        // a sideloaded device until enforcement is intentionally verified.
        await _activateAppCheckMonitoring();
      }

      return const FirebaseBootstrapReady(usingEmulator: useEmulator);
    } on FirebaseException {
      return const FirebaseBootstrapFailed(
        message:
            'Firebase is not configured for this build. Add google-services.json '
            'or run in emulator mode for development.',
      );
    } catch (_) {
      return const FirebaseBootstrapFailed(
        message: 'Could not start RupeeRise right now. Please try again.',
      );
    }
  }

  static Future<void> _activateAppCheckMonitoring() async {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
      );
    } catch (_) {
      // Intentionally swallow in monitoring mode so sideloaded APK users
      // are never locked out; no PII or identifiers are logged.
    }
  }
}
