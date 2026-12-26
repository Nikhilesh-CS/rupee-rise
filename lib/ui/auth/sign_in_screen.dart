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
    final heroHeight = (screenHeight * 0.56).clamp(320.0, 500.0);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                HeroHeader(
                  eyebrow: '2027 Invite-Only Challenge',
                  title: AppConfig.appName,
                  subtitle: AppConfig.tagline,
                  height: heroHeight,
                  bottomPadding: 96,
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: -84,
                  child: EntranceMotion(
                    child: GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'MEMBER ACCESS',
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
                                  'INVITE ONLY',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.onyx,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Sign in with Google, then the owner adds you.',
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
                                border: Border.all(
                                  color: const Color(0x66F87171),
                                ),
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
              ],
            ),
            const SizedBox(height: 112),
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
