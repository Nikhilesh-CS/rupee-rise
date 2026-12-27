import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/model/upi_link.dart';
import 'package:rupee_rise/repository/upi_launcher.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';
import 'package:rupee_rise/ui/common/day_tile.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/floating_motion.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';
import 'package:rupee_rise/ui/pay/pay_sheets.dart';

enum DayViewMode { grid, list }

enum DayFilter { all, unpaid, paid }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  DayViewMode _viewMode = DayViewMode.grid;
  DayFilter _filter = DayFilter.all;
  int? _searchDay;
  String? _ensuredUid;
  bool _isPromptingOutcome = false;
  bool _checkedInitialPending = false;
  bool _awaitingReturnFromUpi = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_ensureProfileInitialized());
      unawaited(_checkPendingPaymentIfNeeded());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingReturnFromUpi) {
      _awaitingReturnFromUpi = false;
      unawaited(_checkPendingPaymentIfNeeded(force: true));
    }
  }

  Future<void> _ensureProfileInitialized() async {
    final gate = ref.read(authGateProvider);
    if (gate is! AuthGateMember || _ensuredUid == gate.user.uid) {
      return;
    }
    _ensuredUid = gate.user.uid;
    try {
      await ref
          .read(progressRepositoryProvider)
          .ensureProfileExists(uid: gate.user.uid, name: gate.user.displayName);
    } catch (_) {
      // Offline or transient write failure; Firestore snapshots/retry remain active.
    }
  }

  Future<void> _checkPendingPaymentIfNeeded({bool force = false}) async {
    if (!mounted || _isPromptingOutcome) {
      return;
    }
    if (!ref.read(introCompletedProvider)) {
      return;
    }
    if (!force && _checkedInitialPending) {
      return;
    }
    _checkedInitialPending = true;

    final pendingDay = await ref.read(pendingPaymentDayProvider.future);
    if (pendingDay == null || !mounted) {
      return;
    }

    _isPromptingOutcome = true;
    try {
      final paid = await showPaymentOutcomeDialog(context, day: pendingDay);
      await ref.read(pendingPaymentDayProvider.notifier).clear();

      if (paid) {
        final gate = ref.read(authGateProvider);
        if (gate is AuthGateMember) {
          await _ensureProfileInitialized();
          await ref
              .read(progressRepositoryProvider)
              .addDay(uid: gate.user.uid, day: pendingDay);
          if (mounted) {
            _showSnack('Day $pendingDay ticked (${formatRupees(pendingDay)}).');
          }
        }
      } else if (mounted) {
        _showSnack('Day $pendingDay left unpaid.');
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Could not save right now. Check connection and try again.');
      }
    } finally {
      _isPromptingOutcome = false;
    }
  }

  Future<void> _onDayTap(
    int day, {
    required bool isPaid,
    required bool locked,
  }) async {
    if (locked) {
      _showSnack('Starts 1 Jan 2027. Days unlock on launch day.');
      return;
    }

    final gate = ref.read(authGateProvider);
    if (gate is! AuthGateMember) {
      return;
    }

    if (isPaid) {
      final confirmed = await showUndoConfirmDialog(context, day: day);
      if (!confirmed || !mounted) {
        return;
      }
      try {
        await ref
            .read(progressRepositoryProvider)
            .removeDay(uid: gate.user.uid, day: day);
        if (mounted) {
          _showSnack('Day $day removed from your record.');
        }
      } catch (_) {
        if (mounted) {
          _showSnack('Could not update right now. Try again.');
        }
      }
      return;
    }

    final upiSettings = await ref.read(upiSettingsProvider.future);
    if (!mounted) {
      return;
    }
    if (!upiSettings.hasUpiId) {
      final openProfile = await showMissingUpiPrompt(context);
      if (openProfile) {
        ref.read(shellTabIndexProvider.notifier).state = 2;
      }
      return;
    }

    final proceed = await showPayConfirmSheet(context, day: day);
    if (!proceed || !mounted) {
      return;
    }

    final upiId = upiSettings.upiId!;
    final Uri payUri;
    try {
      payUri = UpiLink.buildPayUri(
        upiId: upiId,
        accountName: upiSettings.accountName.isEmpty
            ? gate.user.displayName
            : upiSettings.accountName,
        day: day,
      );
    } on ArgumentError {
      _showSnack('Saved UPI ID is invalid. Update it in Profile.');
      ref.read(shellTabIndexProvider.notifier).state = 2;
      return;
    }

    // Persist pending day BEFORE launching the external UPI app so the app
    // still asks for confirmation if Android kills the process while paying.
    await ref.read(pendingPaymentDayProvider.notifier).setPending(day);
    final outcome = await ref
        .read(externalLauncherProvider)
        .launchUpiUri(payUri);

    if (!mounted) {
      return;
    }
    if (outcome == ExternalLaunchOutcome.unavailable) {
      await ref.read(pendingPaymentDayProvider.notifier).clear();
      if (mounted) {
        await showNoUpiAppDialog(context, upiId: upiId, day: day);
      }
      return;
    }

    _awaitingReturnFromUpi = true;
  }

  void _onSearchChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _searchDay = null);
      return;
    }
    final parsed = int.tryParse(trimmed.replaceAll(',', ''));
    if (parsed != null && ChallengeMath.isValidDay(parsed)) {
      setState(() => _searchDay = parsed);
    } else {
      setState(() => _searchDay = -1);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(introCompletedProvider, (previous, next) {
      if (next && previous != true) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(_checkPendingPaymentIfNeeded());
        });
      }
    });

    final now = ref.watch(clockProvider)();
    final isLaunched = ChallengeMath.isLaunched(now);
    final daysUntilLaunch = ChallengeMath.daysUntilLaunch(now);
    final gate = ref.watch(authGateProvider);
    final memberName = gate is AuthGateMember
        ? gate.user.displayName
        : 'Member';
    final progressAsync = ref.watch(myProgressProvider);
    final updateAsync = ref.watch(updateInfoProvider);
    final bannerDismissed = ref.watch(updateBannerDismissedProvider);

    final screenHeight = MediaQuery.sizeOf(context).height;
    final topSpacing = (screenHeight * 0.08).clamp(32.0, 84.0);

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: progressAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.cyberYellow),
        ),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GlassCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Could not load your tracker',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Check your connection and retry.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.subHeaderOnDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PillButton(
                    label: 'Retry',
                    onPressed: () => ref.invalidate(myProgressProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (progress) {
          final paidList = progress?.days ?? const <int>[];
          final paidSet = paidList.toSet();
          final totalSaved = ChallengeMath.totalSaved(paidList);
          final remaining = ChallengeMath.remainingAmount(paidList);
          final completed = paidSet.length;
          final fraction = ChallengeMath.progressFraction(paidList);
          final isOffline =
              (progress?.fromCache ?? false) ||
              (gate is AuthGateMember && gate.fromCache);
          final pendingSync = progress?.hasPendingWrites ?? false;

          final visibleDays = _filteredDays(paidSet);
          final updateInfo = bannerDismissed ? null : updateAsync.valueOrNull;
          final installState = ref.watch(updateInstallProvider);

          return CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HeroGlassLayout(
                      eyebrow: 'Welcome, $memberName',
                      title: AppConfig.appName,
                      subtitle: AppConfig.tagline,
                      topSpacing: topSpacing,
                      headerToCardGap: 28,
                      cardOverlap: 108,
                      card: EntranceMotion(
                        child: FloatingMotion(
                          child: _StatsGlassCard(
                            totalSaved: totalSaved,
                            remaining: remaining,
                            completed: completed,
                            fraction: fraction,
                            isLaunched: isLaunched,
                            daysUntilLaunch: daysUntilLaunch,
                            isOffline: isOffline,
                            pendingSync: pendingSync,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (updateInfo != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: _UpdateBanner(
                          updateInfo: updateInfo,
                          installState: installState,
                          onDismiss: () =>
                              ref
                                      .read(
                                        updateBannerDismissedProvider.notifier,
                                      )
                                      .state =
                                  true,
                          onStartUpdate: () => ref
                              .read(updateInstallProvider.notifier)
                              .startUpdate(updateInfo),
                          onAllowAndInstall: () => ref
                              .read(updateInstallProvider.notifier)
                              .requestPermissionAndInstall(),
                          onRetryInstall: () => ref
                              .read(updateInstallProvider.notifier)
                              .retryInstall(),
                        ),
                      ),
                    if (!isLaunched)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: _CountdownNotice(
                          daysUntilLaunch: daysUntilLaunch,
                        ),
                      ),
                    _ControlsBar(
                      viewMode: _viewMode,
                      filter: _filter,
                      searchController: _searchController,
                      onViewModeChanged: (mode) =>
                          setState(() => _viewMode = mode),
                      onFilterChanged: (filter) =>
                          setState(() => _filter = filter),
                      onSearchChanged: _onSearchChanged,
                      onClearSearch: () {
                        _searchController.clear();
                        setState(() => _searchDay = null);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              if (visibleDays.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.charcoal,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.gray),
                      ),
                      child: Text(
                        _searchDay == -1
                            ? 'Enter a day number from 1 to 365.'
                            : 'No days match this filter yet.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.subHeaderOnDark,
                        ),
                      ),
                    ),
                  ),
                )
              else if (_viewMode == DayViewMode.grid)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 64,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final day = visibleDays[index];
                      final isPaid = paidSet.contains(day);
                      return DayGridTile(
                        day: day,
                        isPaid: isPaid,
                        isLocked: !isLaunched,
                        isHighlighted: _searchDay == day,
                        onTap: () =>
                            _onDayTap(day, isPaid: isPaid, locked: !isLaunched),
                      );
                    }, childCount: visibleDays.length),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.separated(
                    itemCount: visibleDays.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final day = visibleDays[index];
                      final isPaid = paidSet.contains(day);
                      return DayListTile(
                        day: day,
                        isPaid: isPaid,
                        isLocked: !isLaunched,
                        isHighlighted: _searchDay == day,
                        onTap: () =>
                            _onDayTap(day, isPaid: isPaid, locked: !isLaunched),
                      );
                    },
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: Text(
                    AppConfig.privacyNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.subHeaderOnDark,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<int> _filteredDays(Set<int> paidSet) {
    if (_searchDay == -1) {
      return const <int>[];
    }
    if (_searchDay != null) {
      final d = _searchDay!;
      final matchesFilter = switch (_filter) {
        DayFilter.all => true,
        DayFilter.paid => paidSet.contains(d),
        DayFilter.unpaid => !paidSet.contains(d),
      };
      return matchesFilter ? [d] : const <int>[];
    }

    final days = <int>[];
    for (var day = AppConfig.minDay; day <= AppConfig.maxDay; day++) {
      final isPaid = paidSet.contains(day);
      final include = switch (_filter) {
        DayFilter.all => true,
        DayFilter.paid => isPaid,
        DayFilter.unpaid => !isPaid,
      };
      if (include) {
        days.add(day);
      }
    }
    return days;
  }
}

class _StatsGlassCard extends StatelessWidget {
  const _StatsGlassCard({
    required this.totalSaved,
    required this.remaining,
    required this.completed,
    required this.fraction,
    required this.isLaunched,
    required this.daysUntilLaunch,
    required this.isOffline,
    required this.pendingSync,
  });

  final int totalSaved;
  final int remaining;
  final int completed;
  final double fraction;
  final bool isLaunched;
  final int daysUntilLaunch;
  final bool isOffline;
  final bool pendingSync;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final badge = !isLaunched
        ? 'STARTS 1 JAN 2027'
        : pendingSync
        ? 'SYNCING'
        : isOffline
        ? 'OFFLINE'
        : 'LIVE';

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'TOTAL SAVED',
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
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  badge,
                  style: textTheme.labelSmall?.copyWith(color: AppColors.onyx),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupees(totalSaved),
              style: textTheme.displayLarge?.copyWith(
                color: AppColors.white,
                fontSize: 58,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppColors.gray,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.cyberYellow,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Remaining: ${formatRupees(remaining)}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.subHeaderOnDark,
                  ),
                ),
              ),
              Text(
                '$completed / ${AppConfig.totalDays} days',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountdownNotice extends StatelessWidget {
  const _CountdownNotice({required this.daysUntilLaunch});

  final int daysUntilLaunch;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x66FDE047)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_rounded, color: AppColors.cyberYellow),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Starts 1 Jan 2027 — $daysUntilLaunch ${daysUntilLaunch == 1 ? 'day' : 'days'} left. All 365 days unlock on launch day.',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({
    required this.updateInfo,
    required this.installState,
    required this.onDismiss,
    required this.onStartUpdate,
    required this.onAllowAndInstall,
    required this.onRetryInstall,
  });

  final UpdateInfo updateInfo;
  final UpdateInstallState installState;
  final VoidCallback onDismiss;
  final VoidCallback onStartUpdate;
  final VoidCallback onAllowAndInstall;
  final VoidCallback onRetryInstall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canDismiss = installState is! UpdateInstallDownloading;

    final (title, actionLabel, onAction) = switch (installState) {
      UpdateInstallDownloading(:final progress) => (
        progress > 0
            ? 'Downloading ${updateInfo.latestVersion} (${(progress * 100).round()}%)'
            : 'Downloading ${updateInfo.latestVersion}...',
        null,
        null,
      ),
      UpdateInstallNeedsPermission() => (
        'Allow RupeeRise once to install updates.',
        'Allow',
        onAllowAndInstall,
      ),
      UpdateInstallReady() => (
        '${updateInfo.latestVersion} ready to install.',
        'Install',
        onRetryInstall,
      ),
      UpdateInstallError(:final message) => (message, 'Retry', onStartUpdate),
      UpdateInstallIdle() => (
        'New version available (${updateInfo.latestVersion}).',
        'Update',
        onStartUpdate,
      ),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      decoration: BoxDecoration(
        color: const Color(0x22FDE047),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cyberYellow),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.system_update_rounded,
                color: AppColors.cyberYellow,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.white),
                ),
              ),
              if (actionLabel != null && onAction != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.cyberYellow,
                      foregroundColor: AppColors.onyx,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(48, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: onAction,
                    child: Text(
                      actionLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              if (canDismiss)
                IconButton(
                  tooltip: 'Dismiss',
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded, color: AppColors.white),
                ),
            ],
          ),
          if (installState case UpdateInstallDownloading(:final progress)) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                value: progress > 0 ? progress : null,
                minHeight: 6,
                backgroundColor: AppColors.gray,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.cyberYellow,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ControlsBar extends StatelessWidget {
  const _ControlsBar({
    required this.viewMode,
    required this.filter,
    required this.searchController,
    required this.onViewModeChanged,
    required this.onFilterChanged,
    required this.onSearchChanged,
    required this.onClearSearch,
  });

  final DayViewMode viewMode;
  final DayFilter filter;
  final TextEditingController searchController;
  final ValueChanged<DayViewMode> onViewModeChanged;
  final ValueChanged<DayFilter> onFilterChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FilterChipPill(
                      label: 'All',
                      selected: filter == DayFilter.all,
                      onTap: () => onFilterChanged(DayFilter.all),
                    ),
                    _FilterChipPill(
                      label: 'Unpaid',
                      selected: filter == DayFilter.unpaid,
                      onTap: () => onFilterChanged(DayFilter.unpaid),
                    ),
                    _FilterChipPill(
                      label: 'Paid',
                      selected: filter == DayFilter.paid,
                      onTap: () => onFilterChanged(DayFilter.paid),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Grid view',
                style: IconButton.styleFrom(
                  backgroundColor: viewMode == DayViewMode.grid
                      ? AppColors.cyberYellow
                      : AppColors.charcoal,
                  foregroundColor: viewMode == DayViewMode.grid
                      ? AppColors.onyx
                      : AppColors.white,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => onViewModeChanged(DayViewMode.grid),
                icon: const Icon(Icons.grid_view_rounded),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: 'List view',
                style: IconButton.styleFrom(
                  backgroundColor: viewMode == DayViewMode.list
                      ? AppColors.cyberYellow
                      : AppColors.charcoal,
                  foregroundColor: viewMode == DayViewMode.list
                      ? AppColors.onyx
                      : AppColors.white,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => onViewModeChanged(DayViewMode.list),
                icon: const Icon(Icons.view_list_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: searchController,
            keyboardType: TextInputType.number,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.white),
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Jump to day / amount (1–365)',
              hintStyle: const TextStyle(color: Color(0x88FFFFFF)),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.subHeaderOnDark,
              ),
              suffixIcon: searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: onClearSearch,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.subHeaderOnDark,
                      ),
                    ),
              filled: true,
              fillColor: AppColors.charcoal,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                borderSide: const BorderSide(color: AppColors.gray),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                borderSide: const BorderSide(color: AppColors.gray),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                borderSide: const BorderSide(
                  color: AppColors.cyberYellow,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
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
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? AppColors.cyberYellow : AppColors.gray,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: selected ? AppColors.onyx : AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
