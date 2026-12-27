import 'package:flutter/material.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

/// Bottom sheet shown when tapping an unpaid day.
///
/// Works regardless of how the user saves (UPI, bank transfer, or cash):
/// tells the user how much to save for that day and asks them to confirm.
Future<bool> showPayConfirmSheet(
  BuildContext context, {
  required int day,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      final formatted = formatRupees(day);

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.gray,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'DAY $day',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.cyberYellow,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Save $formatted',
                style: textTheme.headlineMedium?.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Move $formatted into your savings any way you like — UPI, '
                'bank transfer, or cash.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'DID YOU SAVE $formatted?',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.cyberYellow,
                ),
              ),
              const SizedBox(height: 10),
              PillButton(
                label: 'Yes, I saved $formatted',
                icon: Icons.check_rounded,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 10),
              PillButton(
                label: 'Not yet',
                variant: PillButtonVariant.outline,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: 14),
              Text(
                AppConfig.privacyNote,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Confirmation dialog before removing a ticked day.
Future<bool> showUndoConfirmDialog(
  BuildContext context, {
  required int day,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          'Remove tick for day $day?',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'This changes your record only (${formatRupees(day)}) and never moves money.',
          style: textTheme.bodyMedium?.copyWith(
            color: AppColors.subHeaderOnDark,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Keep',
                  variant: PillButtonVariant.outline,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PillButton(
                  label: 'Remove',
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
  return result ?? false;
}
