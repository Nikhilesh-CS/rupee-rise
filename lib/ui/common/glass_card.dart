import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:rupee_rise/app/theme.dart';

/// Glassmorphism surface tuned for readable white text across the
/// Cyber Yellow to Onyx hero boundary.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.glassCard),
        boxShadow: [
          BoxShadow(
            color: AppColors.onyx.withValues(alpha: 0.45),
            blurRadius: 32,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.glassCard),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: AppColors.glassDarkTint,
              borderRadius: BorderRadius.circular(AppRadii.glassCard),
              border: Border.all(color: AppColors.glassBorder, width: 1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
