import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'math_layout.dart';

/// رسم المعادلة على الشاشة، بالتخطيط نفسه المستعمل في PDF.
class MathView extends StatelessWidget {
  const MathView(
    this.source, {
    super.key,
    this.size = 20,
    this.color,
    this.showSlots = false,
  });

  final String source;
  final double size;
  final Color? color;
  final bool showSlots;

  @override
  Widget build(BuildContext context) {
    final box = MathLayout(
      const _ScreenMeasure(),
      showSlots: showSlots,
    ).equation(source, size);
    return Semantics(
      label: source,
      child: CustomPaint(
        size: Size(box.width + 2, box.height + 2),
        painter: _MathPainter(box, color ?? AppColors.ink),
      ),
    );
  }
}

TextPainter _paint(String text, double size, bool words, [Color? color]) =>
    TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: words ? 'Alexandria' : 'WaraqatiMath',
          fontSize: size,
          height: 1,
          color: color,
        ),
      ),
      textDirection: words ? TextDirection.rtl : TextDirection.ltr,
    )..layout();

class _ScreenMeasure implements MathMeasure {
  const _ScreenMeasure();

  // القياس يتكرر مع كل حرف يُكتب، فيُحفظ بحجم واحد ويُضرب بالنسبة.
  static final Map<(String, bool), double> _cache = {};
  static const double _unit = 100;

  static double _width(String text, double size, bool words) {
    if (_cache.length > 4000) _cache.clear();
    return _cache.putIfAbsent((text, words), () {
          final painter = _paint(text, _unit, words);
          final width = painter.width;
          painter.dispose();
          return width;
        }) *
        size /
        _unit;
  }

  @override
  double symbols(String text, double size) => _width(text, size, false);

  @override
  double words(String text, double size) => _width(text, size, true);
}

class _MathPainter extends CustomPainter {
  const _MathPainter(this.box, this.color);

  final MathBox box;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = box.up + 1;
    for (final op in box.at(1, 0)) {
      switch (op) {
        case MathText():
          final painter = _paint(op.text, op.size, op.words, color);
          final up = painter.computeDistanceToActualBaseline(
            TextBaseline.alphabetic,
          );
          painter.paint(canvas, Offset(op.x, baseline - op.y - up));
          painter.dispose();
        case MathStroke():
          final paint = Paint()
            ..color = op.dashed ? color.withValues(alpha: 0.45) : color
            ..style = PaintingStyle.stroke
            ..strokeWidth = op.width
            ..strokeJoin = StrokeJoin.round;
          final path = Path()
            ..moveTo(op.points.first.$1, baseline - op.points.first.$2);
          for (final (x, y) in op.points.skip(1)) {
            path.lineTo(x, baseline - y);
          }
          canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_MathPainter old) => old.box != box || old.color != color;
}
