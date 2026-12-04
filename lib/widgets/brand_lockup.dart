import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';

/// The app mark from the logo, on a light chip so it reads on any surface.
///
/// The chip stays near-white in both themes because the mark's own palette is
/// designed for a light plate; the surrounding shadow comes from the theme.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34, this.radius = 11});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF7FCF9),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: k.brand.withValues(alpha: k.isDark ? 0.28 : 0.18),
            blurRadius: 12,
            spreadRadius: -2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/branding/logo_mark.png',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        cacheWidth: 160,
        semanticLabel: 'CreditFlow logo',
      ),
    );
  }
}

/// Mark plus wordmark: "Credit" in ink, "Flow" in brand green.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.markSize = 30, this.fontSize = 19});

  final double markSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BrandMark(size: markSize, radius: markSize * 0.32),
        const SizedBox(width: 9),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(
                text: 'Credit',
                style: TextStyle(
                  color: k.textPrimary,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              TextSpan(
                text: 'Flow',
                style: TextStyle(
                  color: k.brandDeep,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
