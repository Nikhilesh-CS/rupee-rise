import 'package:flutter/material.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';

/// ~2-second cold-start intro animation built strictly with Flutter animations:
/// black screen -> yellow coin drop & bounce -> stretches up like a rising bar
/// -> "RupeeRise" slides in with elastic ease -> yellow liquid wave sweep.
///
/// Includes a Skip tap and degrades to a simple fade when reduce-motion is on.
class IntroOverlay extends StatefulWidget {
  const IntroOverlay({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2000),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _finish();
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.duration = const Duration(milliseconds: 350);
    }
    _controller.forward();
  }

  void _finish() {
    if (_finished) {
      return;
    }
    _finished = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;

          if (reduceMotion) {
            return Opacity(
              opacity: 1.0 - t,
              child: const ColoredBox(
                color: AppColors.onyx,
                child: Center(
                  child: Text(
                    AppConfig.appName,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cyberYellow,
                      letterSpacing: -1.6,
                    ),
                  ),
                ),
              ),
            );
          }

          final dropT = (t / 0.30).clamp(0.0, 1.0);
          final dropY = -220.0 * (1.0 - Curves.bounceOut.transform(dropT));

          final stretchT = ((t - 0.30) / 0.25).clamp(0.0, 1.0);
          final barHeight =
              56.0 + 116.0 * Curves.easeOutCubic.transform(stretchT);
          final barWidth =
              56.0 - 20.0 * Curves.easeOutCubic.transform(stretchT);

          final textT = ((t - 0.42) / 0.30).clamp(0.0, 1.0);
          final elastic = Curves.elasticOut.transform(textT);

          final waveT = ((t - 0.68) / 0.32).clamp(0.0, 1.0);
          final waveCurve = AppMotion.entranceCurve.transform(waveT);
          final fadeOut = ((t - 0.86) / 0.14).clamp(0.0, 1.0);

          final size = MediaQuery.sizeOf(context);

          return Opacity(
            opacity: 1.0 - fadeOut,
            child: ColoredBox(
              color: AppColors.onyx,
              child: Stack(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.translate(
                          offset: Offset(0, dropY),
                          child: Container(
                            width: barWidth,
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: AppColors.cyberYellow,
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: stretchT < 0.35
                                ? const Text(
                                    '₹',
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onyx,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Opacity(
                          opacity: textT.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - elastic) * 40.0),
                            child: const Text(
                              AppConfig.appName,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                color: AppColors.white,
                                letterSpacing: -1.6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (waveT > 0)
                    Positioned(
                      left: -size.width * 0.15,
                      right: -size.width * 0.15,
                      top: size.height * (1.0 - waveCurve * 1.15),
                      height: size.height * 1.25,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: AppColors.cyberYellow,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(140),
                            topRight: Radius.circular(60),
                            bottomLeft: Radius.circular(40),
                            bottomRight: Radius.circular(120),
                          ),
                        ),
                      ),
                    ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextButton(
                          onPressed: _finish,
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              color: AppColors.subHeaderOnDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
