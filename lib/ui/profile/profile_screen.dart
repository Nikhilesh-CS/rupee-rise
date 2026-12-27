import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/challenge.dart';
import 'package:rupee_rise/model/upi_link.dart';
import 'package:rupee_rise/model/user_progress.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/state/progress_providers.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  final _upiController = TextEditingController();
  final _accountNameController = TextEditingController();
  bool _hydratedName = false;
  bool _hydratedUpi = false;
  String? _nameError;
  String? _upiError;
  bool _savingName = false;
  bool _savingUpi = false;
  bool _clearing = false;

  @override
  void dispose() {
    _nameController.dispose();
    _upiController.dispose();
    _accountNameController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _saveName(String uid) async {
    final valid = UserProgress.validateAndNormalizeName(_nameController.text);
    if (valid == null) {
      setState(() => _nameError = 'Name must be 1 to 30 characters.');
      return;
    }
    setState(() {
      _nameError = null;
      _savingName = true;
    });
    try {
      await ref
          .read(progressRepositoryProvider)
          .updateName(uid: uid, name: valid);
      if (mounted) {
        _showSnack('Display name saved.');
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Could not save name right now.');
      }
    } finally {
      if (mounted) {
        setState(() => _savingName = false);
      }
    }
  }

  Future<void> _saveUpi() async {
    final normalized = UpiLink.normalizeUpiId(_upiController.text);
    if (!UpiLink.isValidUpiId(normalized)) {
      setState(
        () => _upiError = 'Enter a valid UPI ID (for example: number@jio).',
      );
      return;
    }
    setState(() {
      _upiError = null;
      _savingUpi = true;
    });
    await ref
        .read(upiSettingsProvider.notifier)
        .save(
          upiId: normalized,
          accountName: _accountNameController.text.trim(),
        );
    if (mounted) {
      setState(() => _savingUpi = false);
      _showSnack('UPI ID saved on this phone only.');
    }
  }

  Future<void> _toggleVisible(String uid, bool value) async {
    try {
      await ref
          .read(progressRepositoryProvider)
          .updateVisibility(uid: uid, visible: value);
      if (mounted) {
        _showSnack(
          value
              ? 'Other members can now see your progress.'
              : 'Your progress is now hidden.',
        );
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Could not update sharing setting.');
      }
    }
  }

  Future<void> _toggleReminder(
    bool enable,
    ReminderSettings current,
    List<int> paidDays,
  ) async {
    if (enable) {
      final granted = await ref
          .read(reminderServiceProvider)
          .requestPermission();
      if (!granted) {
        if (mounted) {
          _showSnack('Notification permission is needed for daily reminders.');
        }
        return;
      }
    }
    await ref
        .read(reminderSettingsProvider.notifier)
        .saveSettings(current.copyWith(enabled: enable), paidDays);
    if (mounted) {
      final launched = ChallengeMath.isLaunched(ref.read(clockProvider)());
      _showSnack(
        !enable
            ? 'Daily reminder turned off.'
            : launched
            ? 'Daily reminder set for ${current.formattedTime}.'
            : 'Reminder saved. It will start on 1 Jan 2027.',
      );
    }
  }

  Future<void> _pickReminderTime(
    ReminderSettings current,
    List<int> paidDays,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hourIst, minute: current.minuteIst),
    );
    if (picked == null || !mounted) {
      return;
    }
    final next = current.copyWith(
      hourIst: picked.hour,
      minuteIst: picked.minute,
    );
    await ref
        .read(reminderSettingsProvider.notifier)
        .saveSettings(next, paidDays);
    if (mounted) {
      _showSnack('Reminder time updated to ${next.formattedTime}.');
    }
  }

  Future<void> _exportJson(UserProgress? progress, String fallbackName) async {
    final payload =
        (progress ??
                UserProgress(
                  uid: '',
                  name: fallbackName,
                  visible: false,
                  days: const [],
                ))
            .toExportJson();
    final jsonText = const JsonEncoder.withIndent('  ').convert(payload);

    await showDialog<void>(
      context: context,
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(
            'Export my data (JSON)',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                jsonText,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.white,
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ),
          ),
          actions: [
            PillButton(
              label: 'Copy JSON',
              icon: Icons.copy_rounded,
              fullWidth: false,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: jsonText));
                if (context.mounted) {
                  Navigator.of(context).pop();
                  _showSnack('JSON export copied to clipboard.');
                }
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _clearMyData(String uid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(
            'Clear all my data?',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'This clears your ticked days, turns sharing off, erases your saved UPI ID and reminder from this phone, and signs you out. '
            'To delete your account document permanently, ask the owner.',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.subHeaderOnDark,
            ),
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: PillButton(
                    label: 'Cancel',
                    variant: PillButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PillButton(
                    label: 'Clear',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _clearing = true);
    try {
      await ref.read(progressRepositoryProvider).clearMyData(uid: uid);
      await ref.read(localStoreProvider).wipeAll();
      await ref.read(upiSettingsProvider.notifier).reset();
      await ref.read(reminderSettingsProvider.notifier).reset();
      await ref.read(authGateProvider.notifier).signOut();
    } catch (_) {
      if (mounted) {
        _showSnack('Could not clear cloud data right now. Try again online.');
      }
    } finally {
      if (mounted) {
        setState(() => _clearing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(authGateProvider);
    final user = gate is AuthGateMember ? gate.user : null;
    final progress = ref.watch(myProgressProvider).valueOrNull;
    final upiAsync = ref.watch(upiSettingsProvider);
    final reminderAsync = ref.watch(reminderSettingsProvider);
    final now = ref.watch(clockProvider)();
    final isLaunched = ChallengeMath.isLaunched(now);
    final textTheme = Theme.of(context).textTheme;

    if (!_hydratedName && user != null) {
      _nameController.text = progress?.name ?? user.displayName;
      _hydratedName = true;
    }
    final upiSettings = upiAsync.valueOrNull;
    if (!_hydratedUpi && upiSettings != null) {
      _upiController.text = upiSettings.upiId ?? '';
      _accountNameController.text = upiSettings.accountName.isEmpty
          ? (user?.displayName ?? '')
          : upiSettings.accountName;
      _hydratedUpi = true;
    }

    final reminder = reminderAsync.valueOrNull ?? const ReminderSettings();

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(
              eyebrow: 'Settings & Privacy',
              title: 'Profile',
              subtitle: AppConfig.deviceOnlyNote,
              bottomPadding: 52,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionCard(
                    eyebrow: 'Display name',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameController,
                          maxLength: AppConfig.maxDisplayNameLength,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                          ),
                          decoration: _inputDecoration(
                            hint: 'Your name (1–30 chars)',
                            errorText: _nameError,
                          ),
                        ),
                        const SizedBox(height: 12),
                        PillButton(
                          label: 'Save name',
                          variant: PillButtonVariant.black,
                          isLoading: _savingName,
                          onPressed: user == null
                              ? null
                              : () => _saveName(user.uid),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    eyebrow: upiSettings?.hasUpiId == true
                        ? 'Your UPI ID (device only)'
                        : 'Set my UPI ID (device only)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (upiSettings?.hasUpiId != true) ...[
                          Text(
                            'No UPI ID saved on this phone yet. Add one before your first payment.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.cyberYellow,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        TextField(
                          controller: _upiController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                          ),
                          decoration: _inputDecoration(
                            hint: 'example: number@jio',
                            errorText: _upiError,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _accountNameController,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                          ),
                          decoration: _inputDecoration(
                            hint: 'Savings account name (optional)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          AppConfig.deviceOnlyNote,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 12),
                        PillButton(
                          label: upiSettings?.hasUpiId == true
                              ? 'Update UPI ID'
                              : 'Set my UPI ID',
                          isLoading: _savingUpi,
                          onPressed: _saveUpi,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    eyebrow: 'Sharing',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.cyberYellow,
                      title: Text(
                        'Show my progress',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        (progress?.visible ?? false)
                            ? 'ON: Other members see your name, ticked days, and total.'
                            : 'OFF: Nobody else can read any of your progress.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.subHeaderOnDark,
                        ),
                      ),
                      value: progress?.visible ?? false,
                      onChanged: user == null
                          ? null
                          : (value) => _toggleVisible(user.uid, value),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    eyebrow: 'Daily reminder (local, no server)',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppColors.cyberYellow,
                          title: Text(
                            'Remind me daily',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            isLaunched
                                ? 'Inexact local alert at ${reminder.formattedTime}.'
                                : 'Saved for ${reminder.formattedTime}. Does not run before 1 Jan 2027.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.subHeaderOnDark,
                            ),
                          ),
                          value: reminder.enabled,
                          onChanged: (value) => _toggleReminder(
                            value,
                            reminder,
                            progress?.days ?? const [],
                          ),
                        ),
                        const SizedBox(height: 8),
                        PillButton(
                          label: 'Change time (${reminder.formattedTime})',
                          variant: PillButtonVariant.black,
                          icon: Icons.schedule_rounded,
                          onPressed: () => _pickReminderTime(
                            reminder,
                            progress?.days ?? const [],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    eyebrow: 'App updates',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'RupeeRise checks for new releases in the background and verifies every download with SHA-256 before installing.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 14),
                        PillButton(
                          label: 'Check for updates',
                          variant: PillButtonVariant.black,
                          icon: Icons.system_update_rounded,
                          onPressed: () async {
                            ref
                                    .read(
                                      updateBannerDismissedProvider.notifier,
                                    )
                                    .state =
                                false;
                            ref.invalidate(updateInfoProvider);
                            final latest = await ref.read(
                              updateInfoProvider.future,
                            );
                            if (!mounted) {
                              return;
                            }
                            if (latest == null) {
                              _showSnack('You are on the latest version.');
                            } else {
                              ref.read(shellTabIndexProvider.notifier).state =
                                  0;
                              _showSnack(
                                'Update ${latest.latestVersion} is ready on Home.',
                              );
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        PillButton(
                          label: 'Enable update notifications',
                          variant: PillButtonVariant.outline,
                          icon: Icons.notifications_active_outlined,
                          onPressed: () async {
                            final granted = await ref
                                .read(reminderServiceProvider)
                                .requestPermission();
                            if (!mounted) {
                              return;
                            }
                            _showSnack(
                              granted
                                  ? 'You will be notified when a new version is released.'
                                  : 'Allow notifications in Settings to get update alerts.',
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    eyebrow: 'Your data',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Online: your display name, sharing switch, and ticked days only. '
                          'Device only: your UPI ID and reminder time.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 14),
                        PillButton(
                          label: 'Export my data (JSON)',
                          variant: PillButtonVariant.black,
                          icon: Icons.download_rounded,
                          onPressed: () =>
                              _exportJson(progress, user?.displayName ?? ''),
                        ),
                        const SizedBox(height: 10),
                        PillButton(
                          label: 'Clear my data & sign out',
                          variant: PillButtonVariant.outline,
                          isLoading: _clearing,
                          onPressed: user == null
                              ? null
                              : () => _clearMyData(user.uid),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  PillButton(
                    label: 'Sign out',
                    variant: PillButtonVariant.outline,
                    icon: Icons.logout_rounded,
                    onPressed: () =>
                        ref.read(authGateProvider.notifier).signOut(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConfig.privacyNote,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.subHeaderOnDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint, String? errorText}) {
    return InputDecoration(
      hintText: hint,
      errorText: errorText,
      hintStyle: const TextStyle(color: Color(0x88FFFFFF)),
      filled: true,
      fillColor: AppColors.onyx,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.gray),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.gray),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.cyberYellow, width: 1.5),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.eyebrow, required this.child});

  final String eyebrow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.subHeaderOnDark),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
