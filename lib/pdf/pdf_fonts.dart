import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';

import '../models/print_style.dart';

/// ملفات الخطوط كما تُقرأ من الحزمة. تُحمّل مرة واحدة.
class PdfFontFiles {
  PdfFontFiles._(
    this._regular,
    this._bold,
    this._symbols,
    this._math,
    this._marks,
  );

  static final Map<PrintFont, Future<PdfFontFiles>> _loading = {};

  static Future<PdfFontFiles> load([PrintFont font = PrintFont.cairo]) async {
    try {
      return await (_loading[font] ??= _load(font.file));
    } on Object {
      // نحاول مرة أخرى في الطلب التالي.
      _loading.remove(font)?.ignore();
      rethrow;
    }
  }

  static Future<PdfFontFiles> _load(String family) async {
    // بالتتابع: Future.wait لا يعمل مع المستقبلات المتزامنة لحزمة الملفات.
    Future<ByteData> font(String name) =>
        rootBundle.load('assets/pdf/$name.ttf');
    Future<MarkAnchors> marks(String name) async => MarkAnchors(
      jsonDecode(await rootBundle.loadString('assets/pdf/$name.json'))
          as Map<String, dynamic>,
    );
    return PdfFontFiles._(
      await font('$family-400'),
      await font('$family-700'),
      await font('Symbols'),
      await rootBundle.load('assets/math/WaraqatiMath.ttf'),
      [await marks('$family-400'), await marks('$family-700')],
    );
  }

  final ByteData _regular;
  final ByteData _bold;
  final ByteData _symbols;
  final ByteData _math;
  final List<MarkAnchors> _marks;

  PdfFonts attach(PdfDocument document) => PdfFonts(
    FontFace(PdfTtfFont(document, _regular), _marks[0]),
    FontFace(PdfTtfFont(document, _bold), _marks[1]),
    FontFace(PdfTtfFont(document, _symbols), null),
    FontFace(PdfTtfFont(document, _math), null),
  );
}

class FontFace {
  FontFace(this.font, this.anchors);

  final PdfFont font;
  final MarkAnchors? anchors;

  double advance(int rune) => font.glyphMetrics(rune).advanceWidth;
}

class PdfFonts {
  PdfFonts(this.regular, this.bold, this.symbols, this.math);

  final FontFace regular;
  final FontFace bold;
  final FontFace symbols;
  final FontFace math;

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

/// مواضع التشكيل على كل شكل حرف، محسوبة مسبقاً بـ HarfBuzz.
/// انظر `tool/make_pdf_fonts.py`.
class MarkAnchors {
  MarkAnchors(Map<String, dynamic> json)
    : _unit = (json['unitsPerEm'] as num).toDouble(),
      _shaddaHeight = (json['shaddaHeight'] as num).toDouble(),
      _single = _read(json['single']),
      _stacked = _read(json['stacked']);

  final double _unit;
  final double _shaddaHeight;
  final Map<int, List<Map<int, List<num>>>> _single;
  final Map<int, List<Map<int, List<num>>>> _stacked;

  static Map<int, List<Map<int, List<num>>>> _read(Object? json) => {
    for (final MapEntry(:key, :value)
        in (json! as Map<String, dynamic>).entries)
      int.parse(key): [
        for (final part in value as List<dynamic>)
          {
            for (final entry in (part as Map<String, dynamic>).entries)
              int.parse(entry.key): (entry.value as List<dynamic>).cast<num>(),
          },
      ],
  };

  static const int _shadda = 0x651;

  static bool _below(int mark) =>
      mark == 0x64D || mark == 0x650 || mark == 0x655;

  /// إزاحة كل علامة عن بداية الحرف [form] الذي عرضه [advance].
  List<(int mark, double x, double y)> place(
    int form,
    double advance,
    List<(int mark, int component)> marks,
  ) {
    if (marks.isEmpty) return const [];
    List<num>? find(
      Map<int, List<Map<int, List<num>>>> table,
      int part,
      int m,
    ) {
      final parts = table[form];
      if (parts == null) return null;
      return parts[part < parts.length ? part : parts.length - 1][m];
    }

    final out = <(int, double, double)>[];
    for (final (mark, part) in marks) {
      final single = find(_single, part, mark);
      final doubled =
          mark != _shadda && marks.any((m) => m.$1 == _shadda && m.$2 == part);
      final stacked = doubled ? find(_stacked, part, mark) : null;
      final point = stacked ?? single;
      final x = point == null ? advance / 2 : point[0] / _unit;
      var y = point == null ? 0.0 : point[1] / _unit;
      if (doubled && stacked == null && !_below(mark)) {
        y += _shaddaHeight * 0.9 / _unit;
      }
      out.add((mark, x, y));
    }
    return out;
  }
}
