import 'dart:math' as math;
import 'dart:ui';

import '../app/ui_lang.dart';

enum ShapeGroup {
  plane('أشكال مستوية', 'Plane shapes'),
  circles('دوائر وزوايا', 'Circles and angles'),
  solids('مجسمات', 'Solids'),
  axes('محاور ومستقيمات', 'Axes and lines');

  const ShapeGroup(this._ar, this._en);
  final String _ar;
  final String _en;
  String get label => say(_ar, _en);
}

/// الأشكال الجاهزة. الأسماء تُحفظ مع الورقة، فلا تُغيَّر.
enum ShapeKind {
  triangle('مثلث', 'Triangle', ShapeGroup.plane),
  rightTriangle('مثلث قائم', 'Right triangle', ShapeGroup.plane),
  isosceles('متساوي الساقين', 'Isosceles', ShapeGroup.plane),
  square('مربع', 'Square', ShapeGroup.plane),
  rectangle('مستطيل', 'Rectangle', ShapeGroup.plane),
  parallelogram('متوازي أضلاع', 'Parallelogram', ShapeGroup.plane),
  rhombus('معين', 'Rhombus', ShapeGroup.plane),
  trapezoid('شبه منحرف', 'Trapezoid', ShapeGroup.plane),
  pentagon('خماسي', 'Pentagon', ShapeGroup.plane),
  hexagon('سداسي', 'Hexagon', ShapeGroup.plane),
  circle('دائرة', 'Circle', ShapeGroup.circles),
  semicircle('نصف دائرة', 'Semicircle', ShapeGroup.circles),
  sector('قطاع دائري', 'Sector', ShapeGroup.circles),
  angle('زاوية', 'Angle', ShapeGroup.circles),
  cube('مكعب', 'Cube', ShapeGroup.solids),
  cuboid('متوازي مستطيلات', 'Cuboid', ShapeGroup.solids),
  cylinder('أسطوانة', 'Cylinder', ShapeGroup.solids),
  cone('مخروط', 'Cone', ShapeGroup.solids),
  sphere('كرة', 'Sphere', ShapeGroup.solids),
  pyramid('هرم', 'Pyramid', ShapeGroup.solids),
  prism('منشور ثلاثي', 'Prism', ShapeGroup.solids),
  axes('محوران', 'Axes', ShapeGroup.axes),
  numberLine('خط أعداد', 'Number line', ShapeGroup.axes),
  parallels('متوازيان وقاطع', 'Parallels', ShapeGroup.axes);

  const ShapeKind(this._ar, this._en, this.group);
  final String _ar;
  final String _en;
  final ShapeGroup group;
  String get label => say(_ar, _en);

  /// كم حرفاً عند الرؤوس، وكم قياساً على الأضلاع.
  int get points => geometryOf(this).points.length;
  int get sides => geometryOf(this).sides.length;
}

/// خط في الرسم: مضلع أو قوس، متصل أو متقطع.
class ShapeStroke {
  const ShapeStroke(this.path, {this.dashed = false, this.fill = false});

  final Path path;
  final bool dashed;

  /// يدخل في التظليل.
  final bool fill;
}

class ShapeGeometry {
  const ShapeGeometry(
    this.strokes,
    this.points,
    this.sides, {
    this.dots = const [],
  });

  final List<ShapeStroke> strokes;

  /// مركز كل كتابة عند الرؤوس، ثم على الأضلاع.
  final List<Offset> points;
  final List<Offset> sides;
  final List<Offset> dots;
}

Path _poly(List<Offset> points, {bool close = true}) =>
    Path()..addPolygon(points, close);

ShapeStroke _line(Offset a, Offset b, {bool dashed = false}) =>
    ShapeStroke(_poly([a, b], close: false), dashed: dashed);

Offset _unit(Offset v) => v.distance == 0 ? Offset.zero : v / v.distance;

/// الرؤوس خارج المضلع، والقياس عند منتصف كل ضلع من الخارج.
ShapeGeometry _polygon(
  List<Offset> p, {
  List<ShapeStroke> extra = const [],
  List<int>? sides,
}) {
  final center = p.reduce((a, b) => a + b) / p.length.toDouble();
  return ShapeGeometry(
    [ShapeStroke(_poly(p), fill: true), ...extra],
    [for (final v in p) v + _unit(v - center) * 8],
    [
      for (final i in sides ?? [for (var i = 0; i < p.length; i++) i])
        _beside(p[i], p[(i + 1) % p.length], center),
    ],
  );
}

Offset _beside(Offset a, Offset b, Offset center, [double gap = 7]) {
  final mid = (a + b) / 2;
  final along = _unit(b - a);
  var out = Offset(-along.dy, along.dx);
  final away = mid - center;
  if (out.dx * away.dx + out.dy * away.dy < 0) out = -out;
  // الكتابة أفقية، فتحتاج مسافة أكبر بجانب الضلع القائم.
  return mid + Offset(out.dx * (gap + 4), out.dy * gap);
}

ShapeStroke _corner(Offset at, Offset a, Offset b, [double size = 7]) {
  final u = _unit(a - at) * size;
  final v = _unit(b - at) * size;
  return ShapeStroke(_poly([at + u, at + u + v, at + v], close: false));
}

List<Offset> _regular(int n) => [
  for (var i = 0; i < n; i++)
    Offset(
      50 + 40 * math.sin(2 * math.pi * i / n + (n.isEven ? math.pi / n : 0)),
      50 - 40 * math.cos(2 * math.pi * i / n + (n.isEven ? math.pi / n : 0)),
    ),
];

Path _oval(
  double x,
  double y,
  double rx,
  double ry,
  double from,
  double sweep,
) => Path()
  ..addArc(
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
    from,
    sweep,
  );

const double _pi = math.pi;

/// الرسم في مساحة تقريبية 100×100، والأبعاد النهائية من حدوده.
ShapeGeometry geometryOf(ShapeKind kind) {
  Offset o(double x, double y) => Offset(x, y);
  switch (kind) {
    case ShapeKind.triangle:
      return _polygon([o(34, 10), o(0, 70), o(100, 70)]);
    case ShapeKind.rightTriangle:
      final p = [o(0, 5), o(0, 70), o(92, 70)];
      return _polygon(p, extra: [_corner(p[1], p[0], p[2])]);
    case ShapeKind.isosceles:
      return _polygon(
        [o(40, 5), o(5, 80), o(75, 80)],
        extra: [
          _line(o(19.5, 41.5), o(25.5, 44.3)),
          _line(o(60.5, 41.5), o(54.5, 44.3)),
        ],
      );
    case ShapeKind.square:
      return _polygon([o(0, 0), o(70, 0), o(70, 70), o(0, 70)]);
    case ShapeKind.rectangle:
      return _polygon([o(0, 0), o(105, 0), o(105, 60), o(0, 60)]);
    case ShapeKind.parallelogram:
      return _polygon([o(26, 0), o(116, 0), o(90, 56), o(0, 56)]);
    case ShapeKind.rhombus:
      return _polygon([o(40, 0), o(80, 50), o(40, 100), o(0, 50)]);
    case ShapeKind.trapezoid:
      return _polygon([o(26, 0), o(76, 0), o(106, 58), o(0, 58)]);
    case ShapeKind.pentagon:
      return _polygon(_regular(5));
    case ShapeKind.hexagon:
      return _polygon(_regular(6));
    case ShapeKind.circle:
      return ShapeGeometry(
        [
          ShapeStroke(_oval(45, 45, 45, 45, 0, 2 * _pi), fill: true),
          _line(o(45, 45), o(90, 45)),
        ],
        [o(38, 45)],
        [o(67, 38)],
        dots: [o(45, 45)],
      );
    case ShapeKind.semicircle:
      return ShapeGeometry(
        [ShapeStroke(_oval(50, 50, 50, 50, _pi, _pi)..close(), fill: true)],
        [o(-7, 52), o(107, 52), o(50, 42)],
        [o(50, 58)],
        dots: [o(50, 50)],
      );
    case ShapeKind.sector:
      const a = 0.42 * _pi;
      final end = o(90 * math.cos(-a), 90 * math.sin(-a));
      return ShapeGeometry(
        [
          ShapeStroke(
            Path()
              ..lineTo(90, 0)
              ..arcTo(
                Rect.fromCircle(center: Offset.zero, radius: 90),
                0,
                -a,
                false,
              )
              ..close(),
            fill: true,
          ),
          ShapeStroke(_oval(0, 0, 18, 18, 0, -a)),
        ],
        [o(-6, 5), o(97, 3), end + o(2, -7)],
        [o(45, 8), o(29 * math.cos(-a / 2) + 3, 29 * math.sin(-a / 2))],
        dots: [Offset.zero],
      );
    case ShapeKind.angle:
      const a = 0.27 * _pi;
      final end = o(100 * math.cos(-a), 100 * math.sin(-a));
      return ShapeGeometry(
        [
          _line(Offset.zero, o(105, 0)),
          _line(Offset.zero, end),
          ShapeStroke(_oval(0, 0, 24, 24, 0, -a)),
        ],
        [o(-6, 5), o(105, 8), end + o(-8, -3)],
        [o(38 * math.cos(-a / 2), 38 * math.sin(-a / 2))],
        dots: [Offset.zero],
      );
    case ShapeKind.cube:
      return _box(62, 62, 24);
    case ShapeKind.cuboid:
      return _box(98, 48, 26);
    case ShapeKind.cylinder:
      return ShapeGeometry(
        [
          ShapeStroke(
            Path()
              ..addArc(const Rect.fromLTWH(0, 0, 70, 22), _pi, _pi)
              ..lineTo(70, 91)
              ..arcTo(const Rect.fromLTWH(0, 80, 70, 22), 0, _pi, false)
              ..close(),
            fill: true,
          ),
          ShapeStroke(_oval(35, 11, 35, 11, 0, _pi)),
          ShapeStroke(_oval(35, 91, 35, 11, _pi, _pi), dashed: true),
          _line(o(35, 11), o(70, 11)),
        ],
        const [],
        [o(51, 5), o(80, 51)],
        dots: [o(35, 11)],
      );
    case ShapeKind.cone:
      return ShapeGeometry(
        [
          ShapeStroke(
            Path()
              ..moveTo(38, 0)
              ..lineTo(76, 90)
              ..arcTo(const Rect.fromLTWH(0, 79, 76, 22), 0, _pi, false)
              ..close(),
            fill: true,
          ),
          ShapeStroke(_oval(38, 90, 38, 11, _pi, _pi), dashed: true),
          _line(o(38, 0), o(38, 90), dashed: true),
          _line(o(38, 90), o(76, 90), dashed: true),
        ],
        const [],
        [o(57, 85), o(32, 54), o(66, 42)],
        dots: [o(38, 90)],
      );
    case ShapeKind.sphere:
      return ShapeGeometry(
        [
          ShapeStroke(_oval(42, 42, 42, 42, 0, 2 * _pi), fill: true),
          ShapeStroke(_oval(42, 42, 42, 12, 0, _pi)),
          ShapeStroke(_oval(42, 42, 42, 12, _pi, _pi), dashed: true),
          _line(o(42, 42), o(84, 42), dashed: true),
        ],
        [o(35, 42)],
        [o(62, 36)],
        dots: [o(42, 42)],
      );
    case ShapeKind.pyramid:
      final top = o(56, 0);
      final p = [o(0, 78), o(74, 78), o(108, 54), o(34, 54)];
      final foot = (p[0] + p[2]) / 2;
      return ShapeGeometry(
        [
          ShapeStroke(_poly([top, p[0], p[1], p[2]]), fill: true),
          _line(top, p[1]),
          _line(p[0], p[3], dashed: true),
          _line(p[3], p[2], dashed: true),
          _line(p[3], top, dashed: true),
          _line(top, foot, dashed: true),
        ],
        const [],
        [o(37, 85), o(98, 71), o(47, 44)],
        dots: [foot],
      );
    case ShapeKind.prism:
      final f = [o(24, 26), o(0, 76), o(52, 76)];
      final d = o(56, -22);
      return ShapeGeometry(
        [
          ShapeStroke(
            _poly([f[0], f[1], f[2], f[2] + d, f[0] + d]),
            fill: true,
          ),
          _line(f[0], f[2]),
          _line(f[1], f[1] + d, dashed: true),
          _line(f[1] + d, f[2] + d, dashed: true),
          _line(f[1] + d, f[0] + d, dashed: true),
        ],
        const [],
        [o(26, 83), o(87, 71), o(3, 48)],
      );
    case ShapeKind.axes:
      const n = 5;
      const s = 11.0;
      final end = n * s + 7;
      return ShapeGeometry(
        [
          _line(o(-end, 0), o(end, 0)),
          _line(o(0, end), o(0, -end)),
          for (final (tip, back) in [
            (o(end, 0), o(-4, -2.5)), (o(end, 0), o(-4, 2.5)), //
            (o(0, -end), o(-2.5, 4)), (o(0, -end), o(2.5, 4)),
          ])
            _line(tip, tip + back),
          for (var i = -n; i <= n; i++)
            if (i != 0) ...[
              _line(o(i * s, -1.6), o(i * s, 1.6)),
              _line(o(-1.6, i * s), o(1.6, i * s)),
            ],
        ],
        [o(end + 6, 0), o(0, -end - 7)],
        const [],
      );
    case ShapeKind.numberLine:
      return ShapeGeometry(
        [
          _line(o(-8, 0), o(158, 0)),
          for (final (tip, back) in [
            (o(158, 0), o(-4, -2.5)), (o(158, 0), o(-4, 2.5)), //
            (o(-8, 0), o(4, -2.5)), (o(-8, 0), o(4, 2.5)),
          ])
            _line(tip, tip + back),
          for (var i = 0; i <= 10; i++) _line(o(i * 15, -3), o(i * 15, 3)),
        ],
        const [],
        const [],
      );
    case ShapeKind.parallels:
      return ShapeGeometry(
        [
          _line(o(0, 0), o(120, 0)),
          _line(o(0, 42), o(120, 42)),
          _line(o(88, -22), o(30, 64)),
          _line(o(20, -3), o(25, 0)), _line(o(20, 3), o(25, 0)), //
          _line(o(20, 39), o(25, 42)), _line(o(20, 45), o(25, 42)),
        ],
        const [],
        [
          o(84, -6), o(64, -6), o(57, 7), o(79, 7), //
          o(58, 35), o(38, 35), o(30, 49), o(51, 49),
        ],
      );
  }
}

ShapeGeometry _box(double w, double h, double depth) {
  final d = Offset(depth, -depth * 0.8);
  const a = Offset.zero;
  final b = Offset(w, 0);
  final c = Offset(w, h);
  final e = Offset(0, h);
  return ShapeGeometry(
    [
      ShapeStroke(_poly([a, a + d, b + d, c + d, c, e]), fill: true),
      ShapeStroke(_poly([a, b, c], close: false)),
      _line(b, b + d),
      _line(e, e + d, dashed: true),
      _line(e + d, a + d, dashed: true),
      _line(e + d, c + d, dashed: true),
    ],
    const [],
    [Offset(w / 2, h + 7), c + d / 2 + const Offset(9, 4), Offset(-9, h / 2)],
  );
}

/// شكل بما كتبه المدرس عليه. يُحفظ مع صورته ليمكن تعديله.
class GeoShape {
  const GeoShape(
    this.kind, {
    this.points = const [],
    this.sides = const [],
    this.shaded = false,
    this.start = 0,
    this.step = 1,
  });

  static GeoShape? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final kind = ShapeKind.values
        .where((k) => k.name == json['kind'])
        .firstOrNull;
    if (kind == null) return null;
    List<String> texts(Object? v) =>
        v is List ? v.whereType<String>().toList() : const [];
    int number(Object? v, int fallback) => v is num ? v.round() : fallback;
    return GeoShape(
      kind,
      points: texts(json['points']),
      sides: texts(json['sides']),
      shaded: json['shaded'] == true,
      start: number(json['start'], 0),
      step: number(json['step'], 1),
    );
  }

  final ShapeKind kind;
  final List<String> points;
  final List<String> sides;
  final bool shaded;

  /// لخط الأعداد: أول رقم والزيادة.
  final int start;
  final int step;

  GeoShape copy({
    List<String>? points,
    List<String>? sides,
    bool? shaded,
    int? start,
    int? step,
  }) => GeoShape(
    kind,
    points: points ?? this.points,
    sides: sides ?? this.sides,
    shaded: shaded ?? this.shaded,
    start: start ?? this.start,
    step: step ?? this.step,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'points': points,
    'sides': sides,
    if (shaded) 'shaded': true,
    if (start != 0) 'start': start,
    if (step != 1) 'step': step,
  };
}
