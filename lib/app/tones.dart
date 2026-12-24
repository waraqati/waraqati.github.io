import 'dart:math' as math;
import 'dart:ui';

/// لون بسطوع محسوس ثابت (OKLCH): لونان بالسطوع نفسه يبدوان للعين متساويين
/// مهما اختلفت صبغتهما. منه تتناسق ألوان المواد كلها.
///
/// [light] من 0 إلى 1، و[chroma] شدة اللون، و[hue] درجات. الشدة التي لا
/// تعرضها الشاشة تُخفَّف ولا تتغير الصبغة.
Color tone(double light, double chroma, double hue) {
  for (var c = chroma; ; c -= 0.004) {
    final rgb = _rgb(light, math.max(c, 0), hue);
    if (c <= 0 || rgb.every((v) => v >= -0.0005 && v <= 1.0005)) {
      return Color.from(
        alpha: 1,
        red: rgb[0].clamp(0, 1),
        green: rgb[1].clamp(0, 1),
        blue: rgb[2].clamp(0, 1),
      );
    }
  }
}

List<double> _rgb(double light, double chroma, double hue) {
  final a = chroma * math.cos(hue * math.pi / 180);
  final b = chroma * math.sin(hue * math.pi / 180);
  double cube(double v) => v * v * v;
  final l = cube(light + 0.3963377774 * a + 0.2158037573 * b);
  final m = cube(light - 0.1055613458 * a - 0.0638541728 * b);
  final s = cube(light - 0.0894841775 * a - 1.2914855480 * b);
  double gamma(double v) => v <= 0.0031308
      ? 12.92 * v
      : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;
  return [
    gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  ];
}
