import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key, this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBusy = ref.watch(signInBusyProvider);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topSpacing = (screenHeight * 0.14).clamp(48.0, 128.0);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HeroGlassLayout(
              eyebrow: '2027 Savings Challenge',
              title: AppConfig.appName,
              subtitle: AppConfig.tagline,
              topSpacing: topSpacing,
              headerToCardGap: 32,
              cardOverlap: 108,
              card: EntranceMotion(
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'YOUR TRACKER',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.subHeaderOnDark,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cyberYellow,
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            child: Text(
                              'PRIVATE BY DEFAULT',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.onyx,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Sign in with Google to start your private tracker.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.white,
                        ),
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0x2EF87171),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0x66F87171)),
                          ),
                          child: Text(
                            errorMessage!,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      PillButton(
                        label: isBusy
                            ? 'Signing in...'
                            : 'Continue with Google',
                        icon: Icons.login_rounded,
                        isLoading: isBusy,
                        onPressed: () => ref
                            .read(authGateProvider.notifier)
                            .signInWithGoogle(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                AppConfig.privacyNote,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Your UPI ID stays only on this phone and is never sent to our servers.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}
