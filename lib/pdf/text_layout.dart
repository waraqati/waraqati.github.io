import 'dart:math' as math;

import 'package:pdf/pdf.dart';

import '../models/rich_text.dart';
import 'arabic_shaper.dart';
import 'pdf_fonts.dart';

class TextSpec {
  const TextSpec(this.size, {this.bold = false});

  final double size;
  final bool bold;

  double get lineHeight => size * _heightFactor;
}

const double _heightFactor = 1.62;

/// بُعد خط الكتابة عن أعلى السطر، نسبةً إلى الحجم.
const double _baselineFactor = 1.12;

/// نمط الرسم النهائي لحرف بعد دمج نمط الفقرة مع تنسيق المدرس.
class _Ink {
  const _Ink(this.size, this.bold, this.underline, this.color);

  final double size;
  final bool bold;
  final bool underline;
  final PdfColor color;
}

/// قطعة من حروف متتالية بنمط واحد، أو علامة تشكيل.
class _Piece {
  _Piece(this.face, this.ink, this.text, this.x, this.y);

  final FontFace face;
  final _Ink ink;
  final String text;
  final double x;
  final double y;
}

/// سطر جاهز للرسم.
class TextLine {
  TextLine._(this.height, this.baseline, this.width, this._pieces, this._rules);

  final double height;

  /// بُعد خط الكتابة عن أعلى السطر.
  final double baseline;
  final double width;
  final List<_Piece> _pieces;

  /// خطوط تحت النص: البداية والنهاية والنمط.
  final List<(double, double, _Ink)> _rules;

  /// [left] و[baseline] بإحداثيات PDF.
  void draw(PdfGraphics canvas, double left, double baseline) {
    for (final (from, to, ink) in _rules) {
      final thick = ink.size * 0.055;
      canvas
        ..setFillColor(ink.color)
        ..drawRect(
          left + from,
          baseline - ink.size * 0.2 - thick,
          to - from,
          thick,
        )
        ..fillPath();
    }
    for (final piece in _pieces) {
      canvas
        ..setFillColor(piece.ink.color)
        ..drawString(
          piece.face.font,
          piece.ink.size,
          piece.text,
          left + piece.x,
          baseline + piece.y,
        );
    }
  }
}

class TextLayout {
  TextLayout(
    this.fonts, {
    required this.rtl,
    this.scale = 1,
    this.boldAll = false,
    this.color = PdfColors.black,
  });

  final PdfFonts fonts;
  final bool rtl;
  final bool boldAll;

  /// لون النص الذي لم يلوّنه المدرس.
  final PdfColor color;

  /// نسبة التصغير التلقائي، لتصغر الأحجام الخاصة مع بقية الورقة.
  final double scale;

  /// يقسم النص المنسّق إلى أسطر لا تتجاوز [maxWidth].
  List<TextLine> lines(String rich, TextSpec spec, double maxWidth) {
    final inks = <_Ink>[];
    final paragraphs = <List<(String, int)>>[[]];
    for (final (text, style) in RichParse(rich.trim()).runs) {
      inks.add(
        _Ink(
          style.size == null ? spec.size : style.size! * scale,
          boldAll || spec.bold || style.bold,
          style.underline,
          style.color == null
              ? color
              : PdfColor.fromInt(0xFF000000 | style.color!),
        ),
      );
      final parts = text.split('\n');
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) paragraphs.add([]);
        paragraphs.last.add((parts[i], inks.length - 1));
      }
    }
    return [
      for (final runs in paragraphs) ..._paragraph(runs, inks, spec, maxWidth),
    ];
  }

  TextLine line(String rich, TextSpec spec) =>
      lines(rich.replaceAll('\n', ' '), spec, double.infinity).first;

  double _advance(Cluster c, List<_Ink> inks) {
    final rune = displayRune(c);
    final ink = inks[c.style];
    return fonts.faceFor(rune, bold: ink.bold).advance(rune) * ink.size;
  }

  List<TextLine> _paragraph(
    List<(String, int)> runs,
    List<_Ink> inks,
    TextSpec spec,
    double maxWidth,
  ) {
    final all = shape(runs);
    resolveDirections(all, rtl: rtl);
    final out = <TextLine>[];
    var start = 0;
    while (start < all.length && all[start].isSpace) {
      start++;
    }
    while (start < all.length) {
      var width = 0.0;
      var end = start;
      int? space;
      while (end < all.length) {
        width += _advance(all[end], inks);
        if (width > maxWidth && !all[end].isSpace && end > start) break;
        if (all[end].isSpace) space = end;
        end++;
      }
      // إن لم يتسع السطر نقطع عند آخر مسافة، والكلمة الأطول من السطر تُقسم.
      if (end < all.length && space != null && space > start) end = space;
      var last = end;
      while (last > start && all[last - 1].isSpace) {
        last--;
      }
      out.add(_build(all.sublist(start, last), inks));
      start = end;
      while (start < all.length && all[start].isSpace) {
        start++;
      }
    }
    return out.isEmpty
        ? [
            TextLine._(
              spec.lineHeight,
              spec.size * _baselineFactor,
              0,
              const [],
              const [],
            ),
          ]
        : out;
  }

  TextLine _build(List<Cluster> logical, List<_Ink> inks) {
    final pieces = <_Piece>[];
    final marks = <_Piece>[];
    final rules = <(double, double, _Ink)>[];
    var x = 0.0;
    var tallest = 0.0;
    FontFace? face;
    var style = -1;
    final run = StringBuffer();
    var runStart = 0.0;
    void flush() {
      if (run.isNotEmpty) {
        pieces.add(_Piece(face!, inks[style], run.toString(), runStart, 0));
        if (inks[style].underline) rules.add((runStart, x, inks[style]));
      }
      run.clear();
      runStart = x;
    }

    for (final c in visualOrder(logical)) {
      final ink = inks[c.style];
      final rune = displayRune(c);
      final next = fonts.faceFor(rune, bold: ink.bold);
      if (!identical(next, face) || c.style != style) {
        flush();
        face = next;
        style = c.style;
      }
      tallest = math.max(tallest, ink.size);
      final advance = next.advance(rune);
      final main = ink.bold ? fonts.bold : fonts.regular;
      for (final (mark, dx, dy) in main.anchors!.place(
        rune,
        advance,
        c.marks,
      )) {
        marks.add(
          _Piece(
            main,
            ink,
            String.fromCharCode(mark),
            x + dx * ink.size,
            dy * ink.size,
          ),
        );
      }
      run.writeCharCode(rune);
      x += advance * ink.size;
    }
    flush();
    return TextLine._(tallest * _heightFactor, tallest * _baselineFactor, x, [
      ...pieces,
      ...marks,
    ], rules);
  }
}
