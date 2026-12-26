import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

class NotMemberScreen extends ConsumerWidget {
  const NotMemberScreen({super.key, required this.user});

  final AuthUser user;

  Future<void> _copyUid(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: user.uid));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('User ID copied. Send it to the owner.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(
              eyebrow: 'Invite Only',
              title: 'Ask the owner to add you',
              subtitle: 'Share your user ID below so you can be approved.',
              bottomPadding: 84,
            ),
            Transform.translate(
              offset: const Offset(0, -40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: EntranceMotion(
                  child: GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'YOUR USER ID',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.charcoal,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.gray),
                          ),
                          child: SelectableText(
                            user.uid,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        PillButton(
                          label: 'Copy user ID',
                          icon: Icons.copy_rounded,
                          onPressed: () => _copyUid(context),
                        ),
                        const SizedBox(height: 12),
                        PillButton(
                          label: 'Check again',
                          icon: Icons.refresh_rounded,
                          variant: PillButtonVariant.black,
                          onPressed: () => ref
                              .read(authGateProvider.notifier)
                              .recheckMembership(),
                        ),
                        const SizedBox(height: 12),
                        PillButton(
                          label: 'Sign out',
                          variant: PillButtonVariant.outline,
                          onPressed: () =>
                              ref.read(authGateProvider.notifier).signOut(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Text(
                'Signed in as ${user.displayName}. Only approved members can read or save tracker data.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
