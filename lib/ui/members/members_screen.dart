import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/state/progress_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';
import 'package:rupee_rise/ui/members/member_detail_screen.dart';

/// Displays members who opted IN with "Show my progress".
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(visibleMembersProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(
            child: HeroHeader(
              eyebrow: 'Community',
              title: 'Members',
              subtitle: 'Only people who turn on sharing appear here.',
              bottomPadding: 56,
            ),
          ),
          membersAsync.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.cyberYellow),
              ),
            ),
            error: (_, _) => SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: GlassCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Could not load members',
                          style: textTheme.titleMedium?.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Check your connection and try again.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 16),
                        PillButton(
                          label: 'Retry',
                          onPressed: () =>
                              ref.invalidate(visibleMembersProvider),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            data: (members) {
              if (members.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.charcoal,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.gray),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_off_rounded,
                              color: AppColors.cyberYellow,
                              size: 32,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No members are sharing right now',
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium?.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Sharing is off by default. Turn on "Show my progress" in Profile to appear here.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.subHeaderOnDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                sliver: SliverList.separated(
                  itemCount: members.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final member = members[index];
                    return EntranceMotion(
                      delay: Duration(milliseconds: 40 * index.clamp(0, 8)),
                      child: _MemberCard(
                        member: member,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MemberDetailScreen(member: member),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.onTap});

  final UserProgress member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: AppColors.charcoal,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gray),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      member.name,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatRupees(member.totalSaved),
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.cyberYellow,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: LinearProgressIndicator(
                  value: member.progressFraction.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.gray,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.cyberYellow,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    '${member.completedCount} / ${AppConfig.totalDays} days',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.subHeaderOnDark,
                    ),
                  ),
                  const Spacer(),
                  if (member.fromCache)
                    Text(
                      'Cached',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.subHeaderOnDark,
                      ),
                    ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.subHeaderOnDark,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
