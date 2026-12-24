import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// نخلتا الشعار أمام الشمس، مرسومتان بخطوط فتبقيان حادتين بأي حجم.
class PalmPainter extends CustomPainter {
  const PalmPainter({required this.palm, required this.sun, this.hill});

  final Color palm;
  final Color sun;

  /// الأرض في الشعار الكامل، ولا تُرسم في العلامة المائية.
  final Color? hill;

  static const Size design = Size(536, 418);

  /// السعفات: الطرف، ثم نقطة الانحناء، ثم القلب.
  static const List<List<double>> _tall = [
    [208, 20, 197, 80, 202, 150],
    [298, 38, 230, 52, 206, 142],
    [73, 60, 156, 62, 196, 146],
    [38, 168, 103, 94, 197, 155],
    [73, 242, 86, 158, 197, 164],
    [366, 163, 294, 88, 206, 150],
    [332, 242, 302, 150, 206, 161],
  ];
  static const List<List<double>> _short = [
    [422, 206, 414, 245, 413, 285],
    [490, 224, 427, 226, 415, 286],
    [340, 230, 390, 228, 411, 286],
    [304, 303, 333, 257, 410, 290],
    [332, 349, 339, 299, 410, 293],
    [524, 303, 490, 258, 416, 290],
    [502, 348, 501, 300, 416, 293],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // يملأ العرض ويقف على الحافة السفلى.
    final scale = size.width / design.width;
    canvas
      ..save()
      ..translate(0, size.height - design.height * scale)
      ..scale(scale)
      ..drawCircle(const Offset(259, 213), 129, Paint()..color = sun);
    if (hill != null) {
      canvas.drawPath(
        Path()
          ..moveTo(0, 404)
          ..quadraticBezierTo(200, 366, 536, 372)
          ..lineTo(536, 418)
          ..lineTo(0, 418)
          ..close(),
        Paint()..color = hill!,
      );
    }
    // طبقة واحدة، كي لا يشتد اللون الشفاف حيث تتقاطع السعفات.
    canvas.saveLayer(
      Offset.zero & design,
      Paint()..color = Colors.black.withValues(alpha: palm.a),
    );
    final solid = palm.withValues(alpha: 1);
    void tree(List<List<double>> fronds, double width, Path trunk) {
      final stroke = Paint()
        ..color = solid
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width;
      for (final f in fronds) {
        canvas.drawPath(
          Path()
            ..moveTo(f[0], f[1])
            ..quadraticBezierTo(f[2], f[3], f[4], f[5]),
          stroke,
        );
      }
      canvas.drawPath(trunk, Paint()..color = solid);
    }

    tree(
      _tall,
      20,
      Path()..addPolygon(const [
        Offset(190, 145),
        Offset(214, 145),
        Offset(188, 418),
        Offset(162, 418),
      ], true),
    );
    tree(
      _short,
      13.5,
      Path()..addPolygon(const [
        Offset(404, 284),
        Offset(424, 284),
        Offset(412, 418),
        Offset(393, 418),
      ], true),
    );
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(PalmPainter old) =>
      old.palm != palm || old.sun != sun || old.hill != hill;
}

/// علامة مائية خفيفة للزينة: لا تُلمس ولا يقرؤها قارئ الشاشة.
class PalmMark extends StatelessWidget {
  const PalmMark({
    super.key,
    required this.color,
    this.width = 300,
    this.strength = 0.07,
  });

  final Color color;
  final double width;
  final double strength;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(
            width,
            width * PalmPainter.design.height / PalmPainter.design.width,
          ),
          painter: PalmPainter(
            palm: color.withValues(alpha: strength),
            sun: AppColors.gold.withValues(alpha: strength * 1.7),
          ),
        ),
      ),
    ),
  );
}

/// [child] وخلفه النخلة في الزاوية السفلى.
class PalmBackdrop extends StatelessWidget {
  const PalmBackdrop({
    super.key,
    required this.child,
    this.color,
    this.strength = 0.07,
  });

  final Widget child;
  final Color? color;
  final double strength;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 0,
        bottom: 0,
        child: PalmMark(color: color ?? accentOf(context), strength: strength),
      ),
      Positioned.fill(child: child),
    ],
  );
}

/// الشعار كاملاً بألوانه.
class PalmLogo extends StatelessWidget {
  const PalmLogo({super.key, this.width = 168});

  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(width * 0.16),
    child: ColoredBox(
      color: const Color(0xFF0D4C3B),
      child: CustomPaint(
        size: Size(width, width * 0.78),
        painter: const PalmPainter(
          palm: Color(0xFF06392A),
          sun: AppColors.gold,
          hill: Color(0xFF16614D),
        ),
      ),
    ),
  );
}
