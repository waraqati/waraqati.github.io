import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'geo_shape.dart';

/// يرسم الشكل وما كُتب عليه. القياسات بوحدات الشكل (نحو 100 للعرض).
class ShapeDrawing {
  ShapeDrawing(this.shape, {this.labels = true})
    : _geometry = geometryOf(shape.kind) {
    _texts = labels ? _layout() : const [];
    var box = _geometry.strokes.first.path.getBounds();
    for (final stroke in _geometry.strokes.skip(1)) {
      box = box.expandToInclude(stroke.path.getBounds());
    }
    for (final (text, center) in _texts) {
      box = box.expandToInclude(
        Rect.fromCenter(
          center: center,
          width: text.width,
          height: text.height * 0.8,
        ),
      );
    }
    bounds = box.inflate(2);
  }

  static const double _textSize = 8.5;

  final GeoShape shape;
  final bool labels;
  final ShapeGeometry _geometry;
  late final List<(TextPainter, Offset)> _texts;
  late final Rect bounds;

  List<(TextPainter, Offset)> _layout() {
    TextPainter text(String value, [double size = _textSize]) => TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Alexandria',
          fontSize: size,
          height: 1.3,
          color: Colors.black,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final out = <(TextPainter, Offset)>[];
    void all(List<String> values, List<Offset> places) {
      for (var i = 0; i < places.length && i < values.length; i++) {
        final value = values[i].trim();
        if (value.isEmpty) continue;
        final painter = text(value);
        // الكتابة الطويلة تبتعد عن الضلع بدل أن تقطعه.
        final center = _geometry.strokes.first.path.getBounds().center;
        final extra = math.max(0, painter.width - 12) / 2;
        final side = (places[i].dx - center.dx).sign;
        // قياس الزاوية يبدأ بعد قوسها.
        final arc =
            identical(places, _geometry.sides) &&
            (shape.kind == ShapeKind.angle ||
                shape.kind == ShapeKind.sector && i == 1);
        final inside = _geometry.strokes.first.path.contains(places[i]);
        out.add((
          painter,
          places[i] +
              Offset(
                arc
                    ? extra
                    : inside || (places[i].dx - center.dx).abs() < 12
                    ? 0
                    : side * extra,
                0,
              ),
        ));
      }
    }

    all(shape.points, _geometry.points);
    all(shape.sides, _geometry.sides);
    if (shape.kind == ShapeKind.numberLine) {
      for (var i = 0; i <= 10; i++) {
        out.add((
          text('${shape.start + i * shape.step}', 6.5),
          Offset(i * 15, 10),
        ));
      }
    }
    if (shape.kind == ShapeKind.axes) {
      for (var i = -5; i <= 5; i++) {
        if (i == 0) continue;
        out
          ..add((text('$i', 5.2), Offset(i * 11, 6)))
          ..add((text('${-i}', 5.2), Offset(-6, i * 11)));
      }
    }
    return out;
  }

  void paint(Canvas canvas, {Color color = Colors.black, double line = 1}) {
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = line
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (shape.shaded) {
      for (final stroke in _geometry.strokes.where((s) => s.fill)) {
        canvas.drawPath(
          stroke.path,
          Paint()..color = color.withValues(alpha: 0.12),
        );
      }
    }
    for (final stroke in _geometry.strokes) {
      canvas.drawPath(
        stroke.dashed ? _dashed(stroke.path, line) : stroke.path,
        ink,
      );
    }
    for (final dot in _geometry.dots) {
      canvas.drawCircle(dot, line * 1.3, Paint()..color = color);
    }
    for (final (text, center) in _texts) {
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    }
  }

  static Path _dashed(Path source, double line) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += line * 6) {
        out.addPath(metric.extractPath(at, at + line * 3), Offset.zero);
      }
    }
    return out;
  }

  /// صورة بيضاء الخلفية تصلح للطباعة.
  Future<ui.Image> image({int longest = 1400}) async {
    final scale = longest / math.max(bounds.width, bounds.height);
    final width = (bounds.width * scale).ceil();
    final height = (bounds.height * scale).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..color = Colors.white,
      )
      ..scale(scale)
      ..translate(-bounds.left, -bounds.top);
    paint(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return image;
  }
}

/// معاينة الشكل على الشاشة، بحجم يلائم مكانها.
class ShapeView extends StatelessWidget {
  const ShapeView(this.shape, {super.key, this.labels = true, this.color});

  final GeoShape shape;
  final bool labels;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _ShapePainter(shape, labels, color ?? Colors.black),
  );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.shape, this.labels, this.color);

  final GeoShape shape;
  final bool labels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final drawing = ShapeDrawing(shape, labels: labels);
    final box = drawing.bounds;
    final scale = math.min(size.width / box.width, size.height / box.height);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-box.center.dx, -box.center.dy);
    // سماكة مقروءة مهما صغر الزر.
    drawing.paint(canvas, color: color, line: math.max(1, 1.6 / scale));
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.shape != shape || old.color != color || old.labels != labels;
}
