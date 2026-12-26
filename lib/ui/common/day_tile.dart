import 'package:flutter/material.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/ui/common/formatters.dart';

/// Performance-friendly day tile (zero blur). Minimum touch target is 48dp.
///
/// Visual spec:
/// - Unpaid: Gray (#262626) with white number.
/// - Paid: Cyber Yellow (#FDE047) with black number and check mark.
/// - Locked (pre-launch): Charcoal with dimmed text and small lock icon.
class DayGridTile extends StatelessWidget {
  const DayGridTile({
    super.key,
    required this.day,
    required this.isPaid,
    required this.isLocked,
    this.isReadOnly = false,
    this.isHighlighted = false,
    this.onTap,
  });

  final int day;
  final bool isPaid;
  final bool isLocked;
  final bool isReadOnly;
  final bool isHighlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isPaid
        ? AppColors.cyberYellow
        : isLocked
        ? AppColors.charcoal
        : AppColors.gray;
    final fg = isPaid
        ? AppColors.onyx
        : isLocked
        ? const Color(0x80FFFFFF)
        : AppColors.white;

    final border = isHighlighted
        ? Border.all(color: AppColors.white, width: 2)
        : isLocked
        ? Border.all(color: AppColors.gray, width: 1)
        : null;

    final content = Container(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: border,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isPaid)
            const Positioned(
              top: 4,
              right: 4,
              child: Icon(Icons.check_rounded, size: 12, color: AppColors.onyx),
            )
          else if (isLocked)
            const Positioned(
              top: 4,
              right: 4,
              child: Icon(
                Icons.lock_outline_rounded,
                size: 11,
                color: Color(0x70FFFFFF),
              ),
            ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '$day',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (isReadOnly || onTap == null) {
      return Semantics(
        label: 'Day $day, Rs $day, ${isPaid ? 'paid' : 'unpaid'}',
        child: content,
      );
    }

    return Semantics(
      button: true,
      label:
          'Day $day, Rs $day, ${isLocked
              ? 'locked until 1 January 2027'
              : isPaid
              ? 'paid'
              : 'unpaid'}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

class DayListTile extends StatelessWidget {
  const DayListTile({
    super.key,
    required this.day,
    required this.isPaid,
    required this.isLocked,
    this.isHighlighted = false,
    this.onTap,
  });

  final int day;
  final bool isPaid;
  final bool isLocked;
  final bool isHighlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusLabel = isLocked
        ? 'LOCKED'
        : isPaid
        ? 'PAID'
        : 'UNPAID';
    final badgeBg = isPaid ? AppColors.cyberYellow : AppColors.onyx;
    final badgeFg = isPaid
        ? AppColors.onyx
        : isLocked
        ? const Color(0x88FFFFFF)
        : AppColors.white;

    return Material(
      color: isPaid
          ? const Color(0x1FFDE047)
          : isHighlighted
          ? AppColors.gray
          : AppColors.charcoal,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isHighlighted
                  ? AppColors.white
                  : isPaid
                  ? const Color(0x66FDE047)
                  : AppColors.gray,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isPaid ? AppColors.cyberYellow : AppColors.gray,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isPaid
                      ? Icons.check_rounded
                      : isLocked
                      ? Icons.lock_outline_rounded
                      : Icons.currency_rupee_rounded,
                  size: 18,
                  color: isPaid
                      ? AppColors.onyx
                      : isLocked
                      ? const Color(0x88FFFFFF)
                      : AppColors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Day $day',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      formatRupees(day),
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.subHeaderOnDark,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: isPaid ? null : Border.all(color: AppColors.gray),
                ),
                child: Text(
                  statusLabel,
                  style: textTheme.labelSmall?.copyWith(color: badgeFg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
