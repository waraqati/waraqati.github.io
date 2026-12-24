import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';

/// ملفات الخطوط كما تُقرأ من الحزمة. تُحمّل مرة واحدة.
class PdfFontFiles {
  PdfFontFiles._(this._regular, this._bold, this._symbols, this._marks);

  static Future<PdfFontFiles>? _loading;

  static Future<PdfFontFiles> load() async {
    try {
      return await (_loading ??= _load());
    } on Object {
      _loading = null; // نحاول مرة أخرى في الطلب التالي
      rethrow;
    }
  }

  static Future<PdfFontFiles> _load() async {
    // بالتتابع: Future.wait لا يعمل مع المستقبلات المتزامنة لحزمة الملفات.
    Future<ByteData> font(String name) =>
        rootBundle.load('assets/pdf/$name.ttf');
    Future<MarkAnchors> marks(String name) async => MarkAnchors(
      jsonDecode(await rootBundle.loadString('assets/pdf/$name.json'))
          as Map<String, dynamic>,
    );
    return PdfFontFiles._(
      await font('Cairo-400'),
      await font('Cairo-700'),
      await font('Symbols'),
      [await marks('Cairo-400'), await marks('Cairo-700')],
    );
  }

  final ByteData _regular;
  final ByteData _bold;
  final ByteData _symbols;
  final List<MarkAnchors> _marks;

  PdfFonts attach(PdfDocument document) => PdfFonts(
    FontFace(PdfTtfFont(document, _regular), _marks[0]),
    FontFace(PdfTtfFont(document, _bold), _marks[1]),
    FontFace(PdfTtfFont(document, _symbols), null),
  );
}

class FontFace {
  FontFace(this.font, this.anchors);

  final PdfFont font;
  final MarkAnchors? anchors;

  double advance(int rune) => font.glyphMetrics(rune).advanceWidth;
}

class PdfFonts {
  PdfFonts(this.regular, this.bold, this.symbols);

  final FontFace regular;
  final FontFace bold;
  final FontFace symbols;

  /// رموز لا يملكها أي خط، لننبّه المدرس إليها.
  final Set<int> missing = {};

  FontFace faceFor(int rune, {required bool bold}) {
    final main = bold ? this.bold : regular;
    if (main.font.isRuneSupported(rune)) return main;
    if (symbols.font.isRuneSupported(rune)) return symbols;
    missing.add(rune);
    return main;
  }
}

/// نقاط ارتكاز التشكيل، بوحدة حجم الخط.
class MarkAnchors {
  MarkAnchors(Map<String, dynamic> json)
    : _unit = (json['unitsPerEm'] as num).toDouble() {
    (json['base'] as Map<String, dynamic>).forEach((cp, value) {
      _bases[int.parse(cp)] = [value as List<dynamic>];
    });
    (json['lig'] as Map<String, dynamic>).forEach((cp, value) {
      _bases[int.parse(cp)] = (value as List<dynamic>).cast<List<dynamic>>();
    });
    (json['mark'] as Map<String, dynamic>).forEach((cp, value) {
      _marks[int.parse(cp)] = (value as List<dynamic>).cast<num>();
    });
    (json['stack'] as Map<String, dynamic>).forEach((cp, value) {
      _stack[int.parse(cp)] = (value as List<dynamic>).cast<num>();
    });
  }

  final double _unit;
  final Map<int, List<List<dynamic>>> _bases = {};
  final Map<int, List<num>> _marks = {};
  final Map<int, List<num>> _stack = {};

  /// إزاحة كل علامة عن نقطة بداية الحرف [base] الذي عرضه [advance].
  List<(int mark, double x, double y)> place(
    int base,
    double advance,
    List<(int mark, int component)> marks,
  ) {
    final out = <(int, double, double)>[];
    final parts = _bases[base];
    final shadda = <int, (double, double)>{};
    for (final (mark, component) in marks) {
      final anchor = _marks[mark];
      if (anchor == null) continue;
      final under = shadda[component];
      final stacked = _stack[mark];
      if (under != null && stacked != null && anchor[0] == 0) {
        out.add((
          mark,
          under.$1 + stacked[0] / _unit,
          under.$2 + stacked[1] / _unit,
        ));
        continue;
      }
      final part = parts == null
          ? null
          : parts[component < parts.length ? component : parts.length - 1];
      final point = (part?[anchor[0].toInt()] as List<dynamic>?)?.cast<num>();
      final x =
          (point == null ? advance : point[0] / _unit) -
          (point == null ? advance / 2 : 0) -
          anchor[1] / _unit;
      final y = point == null ? 0.0 : (point[1] - anchor[2]) / _unit;
      if (mark == 0x651) shadda[component] = (x, y);
      out.add((mark, x, y));
    }
    return out;
  }
}
