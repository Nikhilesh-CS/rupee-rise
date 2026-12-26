import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rupee_rise/app/theme.dart';

const SystemUiOverlayStyle _yellowHeroOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: AppColors.onyx,
  systemNavigationBarIconBrightness: Brightness.light,
);

/// Flat Cyber Yellow hero with asymmetric bottom curve (40 left, 120 right).
class HeroHeader extends StatelessWidget {
  const HeroHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.height,
    this.topAction,
    this.bottomPadding = 48,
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _yellowHeroOverlayStyle,
      child: Container(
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
            padding: EdgeInsets.fromLTRB(24, 24, 24, bottomPadding),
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
                  style: textTheme.headlineLarge?.copyWith(
                    color: AppColors.onyx,
                  ),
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
      ),
    );
  }
}

/// Yellow asymmetric hero paired with a floating glass card that sits across
/// the yellow-to-black edge **while staying 100% inside the Stack's hit-test
/// bounds** and never overlapping the headline or tagline.
class HeroGlassLayout extends StatelessWidget {
  const HeroGlassLayout({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    required this.card,
    this.cardOverlap = 112,
    this.topSpacing = 72,
    this.headerToCardGap = 28,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget card;

  /// How many logical pixels of the card bottom extend into the black area.
  final double cardOverlap;
  final double topSpacing;
  final double headerToCardGap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _yellowHeroOverlayStyle,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: cardOverlap,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.cyberYellow,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(AppRadii.heroBottomLeft),
                  bottomRight: Radius.circular(AppRadii.heroBottomRight),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    topSpacing,
                    24,
                    headerToCardGap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.onyx,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        style: textTheme.headlineLarge?.copyWith(
                          color: AppColors.onyx,
                        ),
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: card,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
