import 'package:flutter/material.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/ui/common/day_tile.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';

/// Read-only 365-day grid for another member who opted into sharing.
class MemberDetailScreen extends StatelessWidget {
  const MemberDetailScreen({super.key, required this.member, this.now});

  final UserProgress member;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final paidSet = member.days.toSet();
    final activeStreak = member.currentStreak(now ?? DateTime.now());
    final bestStreak = member.longestStreak;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      appBar: AppBar(title: Text(member.name)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'READ-ONLY VIEW',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cyberYellow,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Text(
                            'SHARING ON',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.onyx,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      formatRupees(member.totalSaved),
                      style: textTheme.displayLarge?.copyWith(
                        color: AppColors.white,
                        fontSize: 48,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${member.completedCount} / ${AppConfig.totalDays} days completed · '
                      'Remaining ${formatRupees(member.remainingAmount)}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.subHeaderOnDark,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _StreakChip(
                            icon: Icons.local_fire_department_rounded,
                            label: 'ACTIVE STREAK',
                            value: '$activeStreak d',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StreakChip(
                            icon: Icons.emoji_events_rounded,
                            label: 'BEST STREAK',
                            value: '$bestStreak d',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 64,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final day = index + 1;
                return DayGridTile(
                  day: day,
                  isPaid: paidSet.contains(day),
                  isLocked: false,
                  isReadOnly: true,
                );
              }, childCount: AppConfig.totalDays),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.onyx,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.cyberYellow, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.subHeaderOnDark,
                    fontSize: 9,
                  ),
                ),
                Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
