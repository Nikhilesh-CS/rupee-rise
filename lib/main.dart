import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/app.dart';
import 'package:rupee_rise/repository/background_update_worker.dart';
import 'package:rupee_rise/repository/firebase_bootstrap.dart';
import 'package:rupee_rise/state/auth_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF0A0A0A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final bootstrap = await FirebaseBootstrap.initialize();
  final configError = bootstrap is FirebaseBootstrapFailed
      ? bootstrap.message
      : null;

  // Register periodic background update checks (zero user data, Spark-free).
  unawaited(UpdateBackgroundScheduler.initializeAndRegister());

  runApp(
    ProviderScope(
      overrides: [firebaseConfigErrorProvider.overrideWithValue(configError)],
      child: const RupeeRiseApp(),
    ),
  );
}
