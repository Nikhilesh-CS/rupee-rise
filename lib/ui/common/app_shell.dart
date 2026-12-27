import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/repository/community_streak_notifier.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';
import 'package:rupee_rise/ui/home/home_screen.dart';
import 'package:rupee_rise/ui/members/members_screen.dart';
import 'package:rupee_rise/ui/profile/profile_screen.dart';

/// Authenticated shell hosting the 3-tab bottom navigation
/// (Home, Members, Profile) plus foreground notification syncing.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _syncedDailyReminders = false;

  @override
  void initState() {
    super.initState();
    // Erase legacy UPI / pending-payment keys left on devices upgrading from
    // v1.0.0–v1.0.3.
    unawaited(
      ref.read(localStoreProvider).clearLegacyPaymentData().catchError((_) {}),
    );
  }

  Future<void> _refreshDailyQueue(List<int> paidDays) async {
    if (_syncedDailyReminders) {
      return;
    }
    _syncedDailyReminders = true;
    try {
      final settings = await ref.read(reminderSettingsProvider.future);
      if (!settings.enabled) {
        return;
      }
      await ref
          .read(reminderServiceProvider)
          .syncSchedule(
            settings: settings,
            paidDays: paidDays,
            now: ref.read(clockProvider)(),
          );
    } catch (_) {
      // Keep app startup completely non-blocking.
    }
  }

  Future<void> _checkCommunityStreaks(List<UserProgress> members) async {
    try {
      final gate = ref.read(authGateProvider);
      final selfUid = gate is AuthGateMember ? gate.user.uid : null;
      await CommunityStreakNotifier.processMembers(
        visibleMembers: members,
        selfUid: selfUid,
        now: ref.read(clockProvider)(),
        localStore: ref.read(localStoreProvider),
        reminderService: ref.read(reminderServiceProvider),
      );
    } catch (_) {
      // Non-critical celebration check.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<UserProgress?>>(myProgressProvider, (_, next) {
      final progress = next.valueOrNull;
      if (progress != null) {
        unawaited(_refreshDailyQueue(progress.days));
      }
    });

    ref.listen<AsyncValue<List<UserProgress>>>(visibleMembersProvider, (
      _,
      next,
    ) {
      final members = next.valueOrNull;
      if (members != null) {
        unawaited(_checkCommunityStreaks(members));
      }
    });

    final tabIndex = ref.watch(shellTabIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: IndexedStack(
        index: tabIndex,
        children: const [HomeScreen(), MembersScreen(), ProfileScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.charcoal,
        indicatorColor: AppColors.cyberYellow,
        surfaceTintColor: Colors.transparent,
        selectedIndex: tabIndex,
        onDestinationSelected: (index) =>
            ref.read(shellTabIndexProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded, color: AppColors.white),
            selectedIcon: Icon(Icons.grid_view_rounded, color: AppColors.onyx),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.group_rounded, color: AppColors.white),
            selectedIcon: Icon(Icons.group_rounded, color: AppColors.onyx),
            label: 'Members',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded, color: AppColors.white),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.onyx),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
