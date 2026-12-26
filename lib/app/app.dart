import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/router.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/ui/intro/intro_overlay.dart';

class RupeeRiseApp extends ConsumerWidget {
  const RupeeRiseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final introDone = ref.watch(introCompletedProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            if (!introDone)
              Positioned.fill(
                child: IntroOverlay(
                  onComplete: () =>
                      ref.read(introCompletedProvider.notifier).state = true,
                ),
              ),
          ],
        );
      },
    );
  }
}
