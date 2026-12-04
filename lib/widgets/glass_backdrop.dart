import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';

/// The app-wide canvas: a soft gradient with three colour glows.
///
/// Painted once behind the whole navigator (see `MaterialApp.builder`) so every
/// transparent screen and translucent card sits on the same depth. The glows are
/// plain radial gradients — no blur filters, no animation, no per-frame cost.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            k.backgroundTop,
            k.background,
            k.backgroundBottom,
          ],
          stops: const <double>[0, 0.45, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -180,
            right: -140,
            child: _Glow(
              size: 520,
              inner: k.glowGreen,
              outer: k.glowGreenFade,
            ),
          ),
          Positioned(
            bottom: -220,
            left: -160,
            child: _Glow(size: 560, inner: k.glowTeal, outer: k.glowTealFade),
          ),
          Positioned(
            top: 300,
            left: -220,
            child: _Glow(size: 480, inner: k.glowMint, outer: k.glowMintFade),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.inner, required this.outer});

  final double size;
  final Color inner;
  final Color outer;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[inner, outer],
              stops: const <double>[0.1, 1],
            ),
          ),
        ),
      ),
    );
  }
}
