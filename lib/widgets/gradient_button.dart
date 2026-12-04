import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/pressable.dart';

/// The primary action: a brand gradient pill with a soft glow and press scale.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// An arbitrary leading widget, used for the Google glyph.
  final Widget? leading;

  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final isEnabled = onPressed != null && !isLoading;

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: label,
      child: Pressable(
        onTap: isEnabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: isEnabled ? 1 : 0.6,
          child: Container(
            height: height,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              gradient: k.brandFill,
              borderRadius: BorderRadius.circular(18),
              boxShadow: isEnabled
                  ? <BoxShadow>[
                      BoxShadow(
                        color: k.brandDeep.withValues(alpha: 0.32),
                        blurRadius: 22,
                        spreadRadius: -4,
                        offset: const Offset(0, 10),
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (leading != null) ...<Widget>[
                          leading!,
                          const SizedBox(width: 9),
                        ] else if (icon != null) ...<Widget>[
                          Icon(icon, size: 19, color: Colors.white),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
