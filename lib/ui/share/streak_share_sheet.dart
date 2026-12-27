import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/ui/common/formatters.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

/// Opens a preview sheet rendering the user's streak/progress into a crisp
/// Hyper-Saturated Fluid PNG banner with the RupeeRise website link underneath,
/// ready to share to WhatsApp Status, Instagram, Telegram, or any app.
Future<void> showStreakShareSheet(
  BuildContext context, {
  required String memberName,
  required int activeStreak,
  required int bestStreak,
  required int totalSaved,
  required int completedDays,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (_) => _StreakShareSheetBody(
      memberName: memberName,
      activeStreak: activeStreak,
      bestStreak: bestStreak,
      totalSaved: totalSaved,
      completedDays: completedDays,
    ),
  );
}

class _StreakShareSheetBody extends ConsumerStatefulWidget {
  const _StreakShareSheetBody({
    required this.memberName,
    required this.activeStreak,
    required this.bestStreak,
    required this.totalSaved,
    required this.completedDays,
  });

  final String memberName;
  final int activeStreak;
  final int bestStreak;
  final int totalSaved;
  final int completedDays;

  @override
  ConsumerState<_StreakShareSheetBody> createState() =>
      _StreakShareSheetBodyState();
}

class _StreakShareSheetBodyState extends ConsumerState<_StreakShareSheetBody> {
  final GlobalKey _bannerKey = GlobalKey();
  bool _sharing = false;

  String _buildCaption() {
    if (widget.activeStreak > 0) {
      return 'I am on a ${widget.activeStreak}-day saving streak on RupeeRise (${formatRupees(widget.totalSaved)} saved)! '
          'Download the app: ${AppConfig.websiteUrl}';
    }
    return 'Tracking my 2027 savings challenge on RupeeRise (${formatRupees(widget.totalSaved)} saved, '
        '${widget.completedDays} / ${AppConfig.totalDays} days). '
        'Download the app: ${AppConfig.websiteUrl}';
  }

  Future<void> _share() async {
    if (_sharing) {
      return;
    }
    setState(() => _sharing = true);
    try {
      final renderObject = _bannerKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('Banner not ready');
      }
      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError('Could not encode banner');
      }
      final bytes = byteData.buffer.asUint8List();
      final ok = await ref
          .read(bannerSharerProvider)
          .sharePng(bytes: bytes, caption: _buildCaption());
      if (!mounted) {
        return;
      }
      if (!ok) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not open share sheet right now.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not create share banner. Try again.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.gray,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Share your streak',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            RepaintBoundary(
              key: _bannerKey,
              child: StreakBannerCard(
                memberName: widget.memberName,
                activeStreak: widget.activeStreak,
                bestStreak: widget.bestStreak,
                totalSaved: widget.totalSaved,
                completedDays: widget.completedDays,
              ),
            ),
            const SizedBox(height: 18),
            PillButton(
              label: 'Share banner',
              icon: Icons.share_rounded,
              isLoading: _sharing,
              onPressed: _share,
            ),
            const SizedBox(height: 10),
            PillButton(
              label: 'Close',
              variant: PillButtonVariant.outline,
              onPressed: _sharing ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shareable 4:5-style brand banner rendered locally as a PNG.
/// Includes the public website URL underneath so friends can download the app.
class StreakBannerCard extends StatelessWidget {
  const StreakBannerCard({
    super.key,
    required this.memberName,
    required this.activeStreak,
    required this.bestStreak,
    required this.totalSaved,
    required this.completedDays,
  });

  final String memberName;
  final int activeStreak;
  final int bestStreak;
  final int totalSaved;
  final int completedDays;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasStreak = activeStreak > 0;
    final headline = hasStreak
        ? '$activeStreak-DAY STREAK'
        : (bestStreak > 0 ? 'BEST: $bestStreak DAYS' : 'RISING IN 2027');
    final heroNumber = hasStreak
        ? '$activeStreak'
        : (bestStreak > 0 ? '$bestStreak' : '$completedDays');
    final heroUnit = hasStreak
        ? (activeStreak == 1 ? 'DAY IN A ROW' : 'DAYS IN A ROW')
        : (bestStreak > 0 ? 'BEST STREAK' : 'DAYS SAVED');
    final progress = (totalSaved / AppConfig.targetTotalInr).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        color: AppColors.onyx,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
              decoration: const BoxDecoration(
                color: AppColors.cyberYellow,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(28),
                  bottomRight: Radius.circular(72),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'RUPEERISE · 2027',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.onyx,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.onyx,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          headline,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.cyberYellow,
                            fontSize: 9,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    memberName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: const Color(0xCC0A0A0A),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.onyx,
                        size: 46,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        heroNumber,
                        style: textTheme.displayLarge?.copyWith(
                          color: AppColors.onyx,
                          fontSize: 64,
                          height: 0.95,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          heroUnit,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.onyx,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0x1AFFFFFF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _BannerStat(
                                label: 'TOTAL SAVED',
                                value: formatRupees(totalSaved),
                                highlight: true,
                              ),
                            ),
                            Expanded(
                              child: _BannerStat(
                                label: 'PROGRESS',
                                value:
                                    '$completedDays / ${AppConfig.totalDays}',
                              ),
                            ),
                            Expanded(
                              child: _BannerStat(
                                label: 'BEST',
                                value: '${bestStreak}d',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor: AppColors.gray,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.cyberYellow,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConfig.tagline,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.charcoal,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x55FDE047)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'JOIN & DOWNLOAD THE APP',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppConfig.websiteUrl,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.cyberYellow,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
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
}

class _BannerStat extends StatelessWidget {
  const _BannerStat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: AppColors.subHeaderOnDark,
            fontSize: 9,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              color: highlight ? AppColors.cyberYellow : AppColors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
