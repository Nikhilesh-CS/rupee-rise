import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

class AuthErrorScreen extends ConsumerWidget {
  const AuthErrorScreen({
    super.key,
    required this.title,
    required this.message,
    this.showRetry = true,
    this.showSignOut = true,
  });

  final String title;
  final String message;
  final bool showRetry;
  final bool showSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: EntranceMotion(
              child: GlassCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CONNECTION CHECK',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.cyberYellow,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.subHeaderOnDark,
                      ),
                    ),
                    if (showRetry) ...[
                      const SizedBox(height: 20),
                      PillButton(
                        label: 'Try again',
                        icon: Icons.refresh_rounded,
                        onPressed: () => ref
                            .read(authGateProvider.notifier)
                            .recheckMembership(),
                      ),
                    ],
                    if (showSignOut) ...[
                      const SizedBox(height: 12),
                      PillButton(
                        label: 'Sign out',
                        variant: PillButtonVariant.outline,
                        onPressed: () =>
                            ref.read(authGateProvider.notifier).signOut(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
