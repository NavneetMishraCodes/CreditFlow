import 'package:material_ui/material_ui.dart';

/// The four-colour Google "G", painted rather than shipped as an image asset.
///
/// Kept as vector strokes so it stays crisp on the gradient button at any size
/// and adds nothing to the bundle.
class GoogleGlyph extends StatelessWidget {
  const GoogleGlyph({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGlyphPainter()),
    );
  }
}

class _GoogleGlyphPainter extends CustomPainter {
  static const Color _red = Color(0xFFEA4335);
  static const Color _blue = Color(0xFF4285F4);
  static const Color _green = Color(0xFF34A853);
  static const Color _yellow = Color(0xFFFBBC05);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.23;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    const gap = 0.06; // radians between segments
    _arc(canvas, rect, paint, _red, -2.36, 1.10);
    _arc(canvas, rect, paint, _blue, -1.20, 0.92);
    _arc(canvas, rect, paint, _green, -0.20, 1.24);
    _arc(canvas, rect, paint, _yellow, 1.12, 1.30);

    // The horizontal bar that closes the G's mouth.
    final barHeight = stroke * 0.92;
    final barTop = size.height / 2 - barHeight / 2;
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.46, barTop, size.width * 0.42, barHeight),
      Paint()..color = _blue,
    );

    // Keep the small notch above the bar clear.
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.46, barTop - gap * 2, 0, 0),
      Paint(),
    );
  }

  void _arc(
    Canvas canvas,
    Rect rect,
    Paint paint,
    Color color,
    double start,
    double sweep,
  ) {
    canvas.drawArc(rect, start, sweep, false, paint..color = color);
  }

  @override
  bool shouldRepaint(covariant _GoogleGlyphPainter oldDelegate) => false;
}
