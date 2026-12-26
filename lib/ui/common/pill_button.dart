import 'package:flutter/material.dart';
import 'package:rupee_rise/app/theme.dart';

enum PillButtonVariant { yellow, black, outline }

/// Pill-shaped action button with 48dp minimum touch target and 0.95 press scale.
/// Respects the OS reduce-motion preference.
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillButtonVariant.yellow,
    this.icon,
    this.isLoading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (!_enabled || _pressed == value) {
      return;
    }
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final (bg, fg, border) = switch (widget.variant) {
      PillButtonVariant.yellow => (
        AppColors.cyberYellow,
        AppColors.onyx,
        BorderSide.none,
      ),
      PillButtonVariant.black => (
        AppColors.onyx,
        AppColors.white,
        const BorderSide(color: AppColors.gray, width: 1),
      ),
      PillButtonVariant.outline => (
        Colors.transparent,
        AppColors.white,
        const BorderSide(color: AppColors.white, width: 2),
      ),
    };

    final effectiveOpacity = _enabled ? 1.0 : 0.55;

    final content = Row(
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          ),
          const SizedBox(width: 10),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );

    return AnimatedScale(
      scale: (_pressed && !reduceMotion) ? AppMotion.pressedScale : 1.0,
      duration: AppMotion.pressScaleDuration,
      curve: AppMotion.entranceCurve,
      child: Opacity(
        opacity: effectiveOpacity,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            side: border,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _enabled ? widget.onPressed : null,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
