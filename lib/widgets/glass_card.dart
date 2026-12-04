import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/motion.dart';

/// A glass-morphism surface: translucent gradient, hairline light edge, soft
/// shadow and a light press-scale when tappable.
///
/// [blur] defaults to `0`. A `BackdropFilter` per card is the single most
/// expensive thing a scrolling list can do, and against the shared
/// `GlassBackdrop` the translucent gradient already reads as glass. Pass a
/// value only for a single hero surface.
class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius = 24,
    this.blur = 0,
    this.onTap,
    this.gradient,
    this.borderColor,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blur;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? borderColor;
  final bool shadow;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);
    final border = Border.all(color: widget.borderColor ?? k.glassBorder);
    final shadows = widget.shadow
        ? <BoxShadow>[
            BoxShadow(
              color: k.shadow,
              blurRadius: 28,
              spreadRadius: -8,
              offset: const Offset(0, 14),
            ),
            BoxShadow(
              color: k.shadowStrong,
              blurRadius: 4,
              spreadRadius: -1,
              offset: const Offset(0, 1),
            ),
          ]
        : null;
    final gradient = widget.gradient ?? k.glassGradient;

    final content = Padding(padding: widget.padding, child: widget.child);

    Widget surface;
    if (widget.blur > 0) {
      // Shadow is painted outside the clip so the blur cannot eat it.
      surface = Stack(
        children: [
          if (shadows != null)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    boxShadow: shadows,
                  ),
                ),
              ),
            ),
          ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: widget.blur,
                sigmaY: widget.blur,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: gradient,
                  border: border,
                ),
                child: content,
              ),
            ),
          ),
        ],
      );
    } else {
      surface = Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: gradient,
          border: border,
          boxShadow: shadows,
        ),
        child: content,
      );
      surface = ClipRRect(borderRadius: radius, child: surface);
    }

    // A non-tappable card has no press state to animate, so it does not get an
    // implicit animation widget (and its ticker) at all.
    if (widget.onTap == null) {
      return Padding(
        padding: widget.margin ?? EdgeInsets.zero,
        child: surface,
      );
    }

    final scale = Motion.scale(context, 0.979);

    return Padding(
      padding: widget.margin ?? EdgeInsets.zero,
      child: Semantics(
        button: true,
        container: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          child: scale == 1
              ? surface
              : AnimatedScale(
                  scale: _pressed ? scale : 1,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  child: surface,
                ),
        ),
      ),
    );
  }
}
