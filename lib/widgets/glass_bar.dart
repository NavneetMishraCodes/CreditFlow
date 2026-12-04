import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';

/// Accessors for the heights used with `extendBodyBehindAppBar`.
double glassContentTop(BuildContext context) =>
    MediaQuery.paddingOf(context).top;

double glassAppBarInset(BuildContext context) =>
    kToolbarHeight + MediaQuery.paddingOf(context).top;

/// A frosted bar: blurs whatever passes behind it and tints it.
///
/// Used only for fixed chrome (app bars, the floating tab bar), never inside a
/// scrolling list, so the blur costs one save-layer per frame instead of one
/// per row. The tint follows the theme (white wash in light, deep green in dark).
class GlassBar extends StatelessWidget {
  const GlassBar({
    super.key,
    this.sigma = 18,
    this.opacity = 0.74,
    this.borderRadius = BorderRadius.zero,
    this.border,
    this.child,
  });

  final double sigma;
  final double opacity;
  final BorderRadius borderRadius;
  final BoxBorder? border;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: (k.isDark ? k.backgroundTop : Colors.white).withValues(
              alpha: opacity,
            ),
            borderRadius: borderRadius,
            border: border,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A transparent app bar with a frosted background.
///
/// Pair it with `Scaffold(extendBodyBehindAppBar: true)` so content actually
/// scrolls beneath the blur.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      title: title,
      actions: actions,
      bottom: bottom,
      flexibleSpace: GlassBar(
        border: Border(bottom: BorderSide(color: k.hairline)),
      ),
    );
  }
}
