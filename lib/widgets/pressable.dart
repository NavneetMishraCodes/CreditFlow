import 'package:material_ui/material_ui.dart';

/// Gives any surface a subtle press-in scale, the way native iOS controls
/// respond to touch (no ripple, no ink).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.975,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _isDown = false;

  void _setDown(bool value) {
    if (widget.onTap == null || _isDown == value) return;
    setState(() => _isDown = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null ? null : (_) => _setDown(true),
      onTapUp: widget.onTap == null ? null : (_) => _setDown(false),
      onTapCancel: widget.onTap == null ? null : () => _setDown(false),
      child: AnimatedScale(
        scale: _isDown ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
