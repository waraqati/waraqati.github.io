import 'package:pdf/pdf.dart';

import 'arabic_shaper.dart';
import 'pdf_fonts.dart';

class TextSpec {
  const TextSpec(this.size, {this.bold = false});

  final double size;
  final bool bold;

  double get lineHeight => size * 1.62;

  /// بُعد خط الكتابة عن أعلى السطر.
  double get baseline => size * 1.12;
}

/// قطعة من حروف متتالية بخط واحد، أو علامة تشكيل.
class _Piece {
  _Piece(this.face, this.text, this.x, this.y);

  final FontFace face;
  final String text;
  final double x;
  final double y;
}

/// سطر جاهز للرسم.
class TextLine {
  TextLine._(this.spec, this.width, this._pieces);

  final TextSpec spec;
  final double width;
  final List<_Piece> _pieces;

  /// [left] و[baseline] بإحداثيات PDF.
  void draw(PdfGraphics canvas, double left, double baseline) {
    for (final piece in _pieces) {
      canvas.drawString(
        piece.face.font,
        spec.size,
        piece.text,
        left + piece.x * spec.size,
        baseline + piece.y * spec.size,
      );
    }
  }
}

class TextLayout {
  TextLayout(this.fonts, {required this.rtl});

  final PdfFonts fonts;
  final bool rtl;

  double _advance(Cluster c, TextSpec spec) {
    final rune = displayRune(c);
    return fonts.faceFor(rune, bold: spec.bold).advance(rune) * spec.size;
  }

  /// يقسم النص إلى أسطر لا تتجاوز [maxWidth].
  List<TextLine> lines(String text, TextSpec spec, double maxWidth) => [
    for (final paragraph in text.trim().split('\n'))
      ..._paragraph(paragraph, spec, maxWidth),
  ];

  TextLine line(String text, TextSpec spec) =>
      _paragraph(text.replaceAll('\n', ' '), spec, double.infinity).first;

  List<TextLine> _paragraph(String text, TextSpec spec, double maxWidth) {
    final all = shape([(text, 0)]);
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
        width += _advance(all[end], spec);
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
      out.add(_build(all.sublist(start, last), spec));
      start = end;
      while (start < all.length && all[start].isSpace) {
        start++;
      }
    }
    return out.isEmpty ? [TextLine._(spec, 0, const [])] : out;
  }

  TextLine _build(List<Cluster> logical, TextSpec spec) {
    final pieces = <_Piece>[];
    final marks = <_Piece>[];
    var x = 0.0;
    FontFace? face;
    final run = StringBuffer();
    var runStart = 0.0;
    void flush() {
      if (run.isNotEmpty) {
        pieces.add(_Piece(face!, run.toString(), runStart, 0));
      }
      run.clear();
      runStart = x;
    }

    for (final c in visualOrder(logical)) {
      final rune = displayRune(c);
      final next = fonts.faceFor(rune, bold: spec.bold);
      if (!identical(next, face)) {
        flush();
        face = next;
      }
      final advance = next.advance(rune);
      final main = spec.bold ? fonts.bold : fonts.regular;
      for (final (mark, dx, dy) in main.anchors!.place(
        rune,
        advance,
        c.marks,
      )) {
        marks.add(_Piece(main, String.fromCharCode(mark), x + dx, dy));
      }
      run.writeCharCode(rune);
      x += advance;
    }
    flush();
    return TextLine._(spec, x * spec.size, [...pieces, ...marks]);
  }
}
