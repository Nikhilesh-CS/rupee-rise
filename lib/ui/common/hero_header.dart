import 'package:flutter/material.dart';
import 'package:rupee_rise/app/theme.dart';

/// Flat Cyber Yellow hero with asymmetric bottom curve (40 left, 120 right).
class HeroHeader extends StatelessWidget {
  const HeroHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.height,
    this.topAction,
    this.bottomPadding = 88,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final double? height;
  final Widget? topAction;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.cyberYellow,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppRadii.heroBottomLeft),
          bottomRight: Radius.circular(AppRadii.heroBottomRight),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (topAction != null) ...[
                Align(alignment: Alignment.centerRight, child: topAction!),
                const Spacer(),
              ],
              Text(
                eyebrow.toUpperCase(),
                style: textTheme.labelSmall?.copyWith(color: AppColors.onyx),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: textTheme.headlineLarge?.copyWith(color: AppColors.onyx),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 10),
                Text(
                  subtitle!,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.subHeaderOnYellow,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
