import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/upi_link.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

/// Confirm bottom sheet shown before opening the user's UPI app.
Future<bool> showPayConfirmSheet(
  BuildContext context, {
  required int day,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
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
                'Pay ${formatRupees(day)} to your savings UPI?',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                AppConfig.privacyNote,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
              const SizedBox(height: 22),
              PillButton(
                label: 'Pay ${formatRupees(day)}',
                icon: Icons.open_in_new_rounded,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 10),
              PillButton(
                label: 'Cancel',
                variant: PillButtonVariant.outline,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// Dialog shown when no UPI app can handle `upi://pay`, offering copy helpers.
Future<void> showNoUpiAppDialog(
  BuildContext context, {
  required String upiId,
  required int day,
}) async {
  final amount = UpiLink.formatAmountWithDecimals(day);
  await showDialog<void>(
    context: context,
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          'No UPI app found',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Install PhonePe, Google Pay, Paytm, or another UPI app to pay directly. You can also copy the details below.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.subHeaderOnDark,
              ),
            ),
            const SizedBox(height: 14),
            _CopyRow(label: 'UPI ID', value: upiId),
            const SizedBox(height: 10),
            _CopyRow(label: 'Amount', value: 'Rs $amount', copyValue: amount),
          ],
        ),
        actions: [
          PillButton(
            label: 'Done',
            fullWidth: false,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    },
  );
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, this.copyValue});

  final String label;
  final String value;
  final String? copyValue;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.onyx,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gray),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.subHeaderOnDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy $label',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: copyValue ?? value));
              if (!context.mounted) {
                return;
              }
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('$label copied'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
            },
            icon: const Icon(Icons.copy_rounded, color: AppColors.cyberYellow),
          ),
        ],
      ),
    );
  }
}

/// Non-dismissible confirmation shown on return from the UPI app or after
/// an app restart while a payment was pending.
///
/// The user's explicit Yes is the ONLY signal allowed to tick a day.
Future<bool> showPaymentOutcomeDialog(
  BuildContext context, {
  required int day,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          'Did the payment of ${formatRupees(day)} go through?',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Only tap Yes if your UPI app shows the payment succeeded. '
          'RupeeRise never reads results from your UPI app.',
          style: textTheme.bodyMedium?.copyWith(
            color: AppColors.subHeaderOnDark,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'No',
                  variant: PillButtonVariant.outline,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PillButton(
                  label: 'Yes',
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

/// Prompts the user to set their device-only UPI ID before paying (for example
/// after signing in on a new phone).
Future<bool> showMissingUpiPrompt(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      return AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          'Set your UPI ID first',
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Your UPI ID is stored only on each phone, so it does not transfer with Google sign-in. '
          'Add it in Profile before paying.',
          style: textTheme.bodyMedium?.copyWith(
            color: AppColors.subHeaderOnDark,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Later',
                  variant: PillButtonVariant.outline,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PillButton(
                  label: 'Open Profile',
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
