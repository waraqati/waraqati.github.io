import 'dart:convert';

import 'package:flutter/services.dart';

import '../quran/quran.dart';

/// رسم كلمات المصحف محسوباً مسبقاً بـ HarfBuzz، لأن حزمة PDF لا تركّب
/// علامات الرسم العثماني. انظر `tool/make_quran.py`.
class QuranShapes {
  QuranShapes._(this.quran, this.font, this._unit, this._space, this._words);

  static QuranShapes? _ready;

  static Future<QuranShapes> load() async {
    final done = _ready;
    if (done != null) return done;
    final quran = await Quran.load();
    final font = await rootBundle.load('assets/quran/AmiriQuran.ttf');
    final json = jsonDecode(
      await rootBundle.loadString('assets/quran/shapes.json', cache: false),
    ) as Map<String, dynamic>;
    return _ready = QuranShapes._(
      quran,
      font,
      (json['unitsPerEm'] as num).toDouble(),
      (json['space'] as num).toDouble(),
      json['words'] as Map<String, dynamic>,
    );
  }

  final Quran quran;
  final ByteData font;
  final double _unit;
  final double _space;
  final Map<String, dynamic> _words;

  /// رسم أجزاء متلاصقة من اليمين إلى اليسار، بحجم 1.
  QuranWord word(List<String> parts, {bool pauses = false}) {
    var x = 0.0;
    final glyphs = <(int, double, double)>[];
    for (final part in parts.reversed) {
      final flat = _words[part] as List<dynamic>?;
      if (flat == null) throw StateError('no shape for $part');
      if (x > 0) x += _space / _unit;
      for (var i = 1; i < flat.length; i += 3) {
        glyphs.add((
          0xE000 + (flat[i] as int),
          x + (flat[i + 1] as int) / _unit,
          (flat[i + 2] as int) / _unit,
        ));
      }
      x += (flat[0] as int) / _unit;
    }
    return QuranWord(x, glyphs, pauses ? 1.85 : 1.35);
  }
}

class QuranWord {
  const QuranWord(this.width, this.glyphs, this.up);

  /// الارتفاع فوق خط الكتابة. علامات الوقف أعلى من التشكيل.
  final double up;

  final double width;
  final List<(int rune, double x, double y)> glyphs;
}
