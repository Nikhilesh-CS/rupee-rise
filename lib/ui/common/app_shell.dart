import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/ui/home/home_screen.dart';
import 'package:rupee_rise/ui/members/members_screen.dart';
import 'package:rupee_rise/ui/profile/profile_screen.dart';
import 'package:rupee_rise/ui/setup/upi_setup_screen.dart';

/// Authenticated shell hosting the one-time UPI setup gate and 3-tab
/// bottom navigation (Home, Members, Profile).
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upiAsync = ref.watch(upiSettingsProvider);
    final tabIndex = ref.watch(shellTabIndexProvider);

    final upiSettings = upiAsync.valueOrNull;
    final showFirstTimeSetup =
        upiSettings != null &&
        !upiSettings.hasUpiId &&
        !upiSettings.setupCompleted;

    if (showFirstTimeSetup) {
      return const UpiSetupScreen();
    }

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
