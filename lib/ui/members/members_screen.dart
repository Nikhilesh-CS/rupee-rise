import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';
import 'package:rupee_rise/ui/members/member_detail_screen.dart';
import 'package:rupee_rise/ui/share/streak_share_sheet.dart';

enum LeaderboardSort { streak, total }

/// Displays the community leaderboard of members who opted IN with
/// "Show my progress", ranked by active saving streak or total saved.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  LeaderboardSort _sort = LeaderboardSort.streak;

  List<UserProgress> _rankMembers(List<UserProgress> raw, DateTime now) {
    final sorted = List<UserProgress>.of(raw);
    sorted.sort((a, b) {
      final aStreak = a.currentStreak(now);
      final bStreak = b.currentStreak(now);
      final aBest = a.longestStreak;
      final bBest = b.longestStreak;

      if (_sort == LeaderboardSort.streak) {
        final byStreak = bStreak.compareTo(aStreak);
        if (byStreak != 0) {
          return byStreak;
        }
        final byBest = bBest.compareTo(aBest);
        if (byBest != 0) {
          return byBest;
        }
        final byTotal = b.totalSaved.compareTo(a.totalSaved);
        if (byTotal != 0) {
          return byTotal;
        }
      } else {
        final byTotal = b.totalSaved.compareTo(a.totalSaved);
        if (byTotal != 0) {
          return byTotal;
        }
        final byStreak = bStreak.compareTo(aStreak);
        if (byStreak != 0) {
          return byStreak;
        }
        final byBest = bBest.compareTo(aBest);
        if (byBest != 0) {
          return byBest;
        }
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(visibleMembersProvider);
    final gate = ref.watch(authGateProvider);
    final selfUid = gate is AuthGateMember ? gate.user.uid : null;
    final now = ref.watch(clockProvider)();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(
            child: HeroHeader(
              eyebrow: 'Community Leaderboard',
              title: 'Members',
              subtitle:
                  'Ranked by who saves consistently. Only members with sharing ON appear.',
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
                          'Could not load leaderboard',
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
            data: (rawMembers) {
              if (rawMembers.isEmpty) {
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
                              Icons.emoji_events_outlined,
                              color: AppColors.cyberYellow,
                              size: 36,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No members on the board yet',
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium?.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Sharing is off by default. Turn on "Show my progress" in Profile to join the streak leaderboard.',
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

              final ranked = _rankMembers(rawMembers, now);
              final myRankIndex = selfUid == null
                  ? -1
                  : ranked.indexWhere((m) => m.uid == selfUid);

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        _SortPill(
                          label: 'Streak',
                          icon: Icons.local_fire_department_rounded,
                          selected: _sort == LeaderboardSort.streak,
                          onTap: () =>
                              setState(() => _sort = LeaderboardSort.streak),
                        ),
                        const SizedBox(width: 8),
                        _SortPill(
                          label: 'Total saved',
                          icon: Icons.savings_rounded,
                          selected: _sort == LeaderboardSort.total,
                          onTap: () =>
                              setState(() => _sort = LeaderboardSort.total),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _YourRankBanner(
                      rank: myRankIndex >= 0 ? myRankIndex + 1 : null,
                      onShare: myRankIndex >= 0
                          ? () {
                              final me = ranked[myRankIndex];
                              showStreakShareSheet(
                                context,
                                memberName: me.name,
                                activeStreak: me.currentStreak(now),
                                bestStreak: me.longestStreak,
                                totalSaved: me.totalSaved,
                                completedDays: me.completedCount,
                              );
                            }
                          : null,
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < ranked.length; i++) ...[
                      EntranceMotion(
                        delay: Duration(milliseconds: 40 * i.clamp(0, 8)),
                        child: _MemberCard(
                          rank: i + 1,
                          member: ranked[i],
                          isSelf: ranked[i].uid == selfUid,
                          activeStreak: ranked[i].currentStreak(now),
                          sort: _sort,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MemberDetailScreen(
                                member: ranked[i],
                                now: now,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (i != ranked.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.cyberYellow : AppColors.charcoal,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? AppColors.cyberYellow : AppColors.gray,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppColors.onyx : AppColors.white,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: selected ? AppColors.onyx : AppColors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YourRankBanner extends StatelessWidget {
  const _YourRankBanner({required this.rank, this.onShare});

  final int? rank;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: rank != null ? const Color(0x1FFDE047) : AppColors.charcoal,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: rank != null ? const Color(0x66FDE047) : AppColors.gray,
        ),
      ),
      child: Row(
        children: [
          Icon(
            rank != null
                ? Icons.emoji_events_rounded
                : Icons.visibility_off_rounded,
            color: AppColors.cyberYellow,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              rank != null
                  ? 'You are ranked #$rank on the leaderboard.'
                  : 'Turn on "Show my progress" in Profile to join the leaderboard.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.white,
                fontWeight: rank != null ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (onShare != null)
            IconButton(
              tooltip: 'Share streak banner',
              onPressed: onShare,
              icon: const Icon(
                Icons.share_rounded,
                color: AppColors.cyberYellow,
              ),
            ),
        ],
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.rank,
    required this.member,
    required this.isSelf,
    required this.activeStreak,
    required this.sort,
    required this.onTap,
  });

  final int rank;
  final UserProgress member;
  final bool isSelf;
  final int activeStreak;
  final LeaderboardSort sort;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bestStreak = member.longestStreak;
    final isLeader = rank == 1;
    final streakLabel = '$activeStreak-day streak';

    final (badgeBg, badgeFg, badgeBorder) = switch (rank) {
      1 => (AppColors.cyberYellow, AppColors.onyx, AppColors.cyberYellow),
      2 => (const Color(0x28FFFFFF), AppColors.white, const Color(0x88FFFFFF)),
      3 => (
        const Color(0x28F59E0B),
        const Color(0xFFFCD34D),
        const Color(0x88F59E0B),
      ),
      _ => (AppColors.onyx, AppColors.subHeaderOnDark, AppColors.gray),
    };

    return Material(
      color: AppColors.charcoal,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isLeader || isSelf
                  ? AppColors.cyberYellow
                  : AppColors.gray,
              width: isLeader ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: badgeBorder),
                    ),
                    child: Text(
                      '#$rank',
                      style: textTheme.labelSmall?.copyWith(
                        color: badgeFg,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSelf ? '${member.name} (You)' : member.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sort == LeaderboardSort.streak
                              ? formatRupees(member.totalSaved)
                              : streakLabel,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (sort == LeaderboardSort.streak)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: activeStreak > 0
                            ? const Color(0x28FDE047)
                            : AppColors.onyx,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(
                          color: activeStreak > 0
                              ? AppColors.cyberYellow
                              : AppColors.gray,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 16,
                            color: activeStreak > 0
                                ? AppColors.cyberYellow
                                : AppColors.subHeaderOnDark,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$activeStreak${activeStreak == 1 ? ' day' : ' days'}',
                            style: textTheme.labelSmall?.copyWith(
                              color: activeStreak > 0
                                  ? AppColors.cyberYellow
                                  : AppColors.subHeaderOnDark,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      formatRupees(member.totalSaved),
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.cyberYellow,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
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
                    '${member.completedCount} / ${AppConfig.totalDays} days · Best: ${bestStreak}d',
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
