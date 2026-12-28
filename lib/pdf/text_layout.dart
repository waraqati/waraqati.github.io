import 'dart:math' as math;

import 'package:pdf/pdf.dart';

import '../math/math_layout.dart';
import '../models/print_style.dart';
import '../models/rich_text.dart';
import '../quran/quran.dart';
import '../quran/quran_ref.dart';
import 'arabic_shaper.dart';
import 'pdf_fonts.dart';
import 'quran_shapes.dart';

class TextSpec {
  const TextSpec(this.size, {this.bold = false, this.tight = false});

  final double size;
  final bool bold;

  /// أسطر متقاربة، للورقة اللاتينية بلا تشكيل.
  final bool tight;

  double get lineHeight => size * (tight ? 1.24 : _heightFactor);
  double get baseline => size * (tight ? 0.95 : _baselineFactor);

  TextSpec weight({required bool bold}) =>
      TextSpec(size, bold: bold, tight: tight);
}

const double _heightFactor = 1.62;

/// بُعد خط الكتابة عن أعلى السطر، نسبةً إلى الحجم.
const double _baselineFactor = 1.12;

/// نمط الرسم النهائي لحرف بعد دمج نمط الفقرة مع تنسيق المدرس.
class _Ink {
  const _Ink(this.size, this.bold, this.underline, this.color, this.font);

  final PrintFont? font;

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
  TextLine._(
    this.height,
    this.baseline,
    this.width,
    this._pieces,
    this._rules, [
    this._formulas = const [],
  ]);

  final double height;

  /// بُعد خط الكتابة عن أعلى السطر.
  final double baseline;
  final double width;
  final List<_Piece> _pieces;

  /// خطوط تحت النص: البداية والنهاية والنمط.
  final List<(double, double, _Ink)> _rules;
  final List<_Formula> _formulas;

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
    for (final formula in _formulas) {
      formula.draw(canvas, left, baseline);
    }
  }
}

/// معادلة موضوعة في سطر.
class _Formula {
  _Formula(this.box, this.x, this.color, this.layout);

  final MathBox box;
  final double x;
  final PdfColor color;
  final TextLayout layout;

  void draw(PdfGraphics canvas, double left, double baseline) {
    for (final op in box.at(left + x, baseline)) {
      switch (op) {
        case MathText(:final words) when words:
          layout
              .colored(color)
              .line(op.text, TextSpec(op.size))
              .draw(canvas, op.x, op.y);
        case MathText():
          canvas
            ..setFillColor(color)
            ..drawString(
              layout.fonts.math.font,
              op.size,
              layout.mathText(op.text),
              op.x,
              op.y,
            );
        case MathStroke():
          canvas
            ..setStrokeColor(color)
            ..setLineWidth(op.width)
            ..setLineJoin(PdfLineJoin.round)
            ..moveTo(op.points.first.$1, op.points.first.$2);
          for (final (x, y) in op.points.skip(1)) {
            canvas.lineTo(x, y);
          }
          canvas.strokePath();
      }
    }
  }
}

class _PdfMeasure implements MathMeasure {
  _PdfMeasure(this.layout);

  final TextLayout layout;

  @override
  double symbols(String text, double size) {
    var width = 0.0;
    for (final rune in layout.mathText(text).runes) {
      width += layout.fonts.math.advance(rune);
    }
    return width * size;
  }

  @override
  double words(String text, double size) =>
      layout.line(text, TextSpec(size)).width;
}

class TextLayout {
  TextLayout(
    this.fonts, {
    required this.rtl,
    this.scale = 1,
    this.boldAll = false,
    this.color = PdfColors.black,
    this.font,
  });

  final PdfFonts fonts;
  final bool rtl;
  final bool boldAll;

  /// خط هذا الجزء، أو null لخط الورقة.
  final PrintFont? font;

  /// لون النص الذي لم يلوّنه المدرس.
  final PdfColor color;

  /// نسبة التصغير التلقائي، لتصغر الأحجام الخاصة مع بقية الورقة.
  final double scale;

  late final MathLayout _math = MathLayout(_PdfMeasure(this));

  TextLayout colored(PdfColor color) =>
      TextLayout(fonts, rtl: true, scale: scale, color: color, font: font);

  /// يستبدل ما لا يملكه خط المعادلات، ويسجّله لتنبيه المدرس.
  String mathText(String text) => String.fromCharCodes([
    for (final rune in text.runes)
      if (fonts.math.font.isRuneSupported(rune)) rune else _unknown(rune),
  ]);

  int _unknown(int rune) {
    fonts.missing.add(rune);
    return 0x3F;
  }

  /// يقسم النص المنسّق إلى أسطر لا تتجاوز [maxWidth].
  List<TextLine> lines(String rich, TextSpec spec, double maxWidth) {
    final inks = <_Ink>[];
    final paragraphs = <List<(String, int)>>[[]];
    final parse = RichParse(rich.trim());
    for (final (text, style) in parse.runs) {
      inks.add(
        _Ink(
          style.size == null ? spec.size : style.size! * scale,
          boldAll || spec.bold || style.bold,
          style.underline,
          style.color == null
              ? color
              : PdfColor.fromInt(0xFF000000 | style.color!),
          style.font ?? font,
        ),
      );
      final parts = text.split('\n');
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) paragraphs.add([]);
        paragraphs.last.add((parts[i], inks.length - 1));
      }
    }
    final equations = [for (final e in parse.equations) e.$3];
    var used = 0;
    final out = <TextLine>[];
    for (final runs in paragraphs) {
      final clusters = <Cluster>[];
      final boxes = <int, MathBox>{};
      final words = <int, QuranWord>{};
      for (final c in shape(runs)) {
        clusters.add(c);
        if (c.original != equationMark.codeUnitAt(0) ||
            used >= equations.length) {
          continue;
        }
        final verse = QuranRef.parse(equations[used]);
        if (verse != null) {
          clusters
            ..removeLast()
            ..addAll(_verse(verse, c.style, words));
          used++;
          continue;
        }
        c.equation = used;
        boxes[used] = _math.equation(equations[used], inks[c.style].size);
        used++;
      }
      out.addAll(_paragraph(clusters, boxes, words, inks, spec, maxWidth));
    }
    return out;
  }

  TextLine line(String rich, TextSpec spec) =>
      lines(rich.replaceAll('\n', ' '), spec, double.infinity).first;

  /// كلمات الآية كتلاً مفردة، فينكسر السطر بينها لا في وسطها.
  List<Cluster> _verse(QuranRef ref, int style, Map<int, QuranWord> words) {
    final shapes = fonts.quran;
    if (shapes == null || !shapes.quran.contains(ref)) return const [];
    final out = <Cluster>[];
    final pieces = shapes.quran.pieces(ref);
    // ارتفاع واحد لكل أسطر الآية، كي لا تتفاوت المسافات بينها.
    final pauses = pieces.any((p) => p.any(Quran.hasPause));
    for (final parts in pieces) {
      if (out.isNotEmpty) out.add(Cluster(0x20, style: style));
      // ألف: لأن اتجاه الكلمة من اليمين.
      final word = Cluster(0x627, style: style)..equation = -1 - words.length;
      words[word.equation!] = shapes.word(parts, pauses: pauses);
      out.add(word);
    }
    if (ref.name) {
      out.addAll(shape([(' [${shapes.quran.title(ref)}]', style)]));
    }
    return out;
  }

  /// خط المصحف أصغر رسماً من خطوط الورقة بالحجم نفسه.
  static const double _verseScale = 1.12;

  double _advance(
    Cluster c,
    List<_Ink> inks,
    Map<int, MathBox> boxes,
    Map<int, QuranWord> words,
  ) {
    final word = words[c.equation];
    if (word != null) return word.width * inks[c.style].size * _verseScale;
    final box = boxes[c.equation];
    if (box != null) return box.width;
    final rune = displayRune(c);
    final ink = inks[c.style];
    return fonts.faceFor(rune, bold: ink.bold, font: ink.font).advance(rune) *
        ink.size;
  }

  List<TextLine> _paragraph(
    List<Cluster> all,
    Map<int, MathBox> boxes,
    Map<int, QuranWord> words,
    List<_Ink> inks,
    TextSpec spec,
    double maxWidth,
  ) {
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
        width += _advance(all[end], inks, boxes, words);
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
      out.add(_build(all.sublist(start, last), inks, boxes, words, spec.tight));
      start = end;
      while (start < all.length && all[start].isSpace) {
        start++;
      }
    }
    return out.isEmpty
        ? [TextLine._(spec.lineHeight, spec.baseline, 0, const [], const [])]
        : out;
  }

  TextLine _build(
    List<Cluster> logical,
    List<_Ink> inks,
    Map<int, MathBox> boxes,
    Map<int, QuranWord> words,
    bool tight,
  ) {
    final formulas = <_Formula>[];
    var up = 0.0;
    var down = 0.0;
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
      final word = words[c.equation];
      if (word != null) {
        flush();
        face = null;
        style = -1;
        final size = ink.size * _verseScale;
        final verse = _Ink(size, false, false, ink.color, null);
        for (final (rune, dx, dy) in word.glyphs) {
          pieces.add(
            _Piece(
              fonts.quranFace!,
              verse,
              String.fromCharCode(rune),
              x + dx * size,
              dy * size,
            ),
          );
        }
        final width = word.width * size;
        if (ink.underline) rules.add((x, x + width, ink));
        tallest = math.max(tallest, ink.size);
        up = math.max(up, size * word.up);
        down = math.max(down, size * 0.72);
        x += width;
        runStart = x;
        continue;
      }
      final box = boxes[c.equation];
      if (box != null) {
        flush();
        face = null;
        style = -1;
        formulas.add(_Formula(box, x, ink.color, this));
        if (ink.underline) rules.add((x, x + box.width, ink));
        tallest = math.max(tallest, ink.size);
        up = math.max(up, box.up + ink.size * 0.18);
        down = math.max(down, box.down + ink.size * 0.18);
        x += box.width;
        runStart = x;
        continue;
      }
      final rune = displayRune(c);
      final next = fonts.faceFor(rune, bold: ink.bold, font: ink.font);
      if (!identical(next, face) || c.style != style) {
        flush();
        face = next;
        style = c.style;
      }
      tallest = math.max(tallest, ink.size);
      final advance = next.advance(rune);
      // التشكيل من خط حرفه نفسه، فقد يأتي الحرف من خط مرافق.
      final main = next.anchors == null
          ? fonts.family(ink.font).weight(bold: ink.bold)
          : next;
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
    final spec = TextSpec(tallest, tight: tight);
    final baseline = math.max(spec.baseline, up);
    return TextLine._(
      baseline + math.max(spec.lineHeight - spec.baseline, down),
      baseline,
      x,
      [...pieces, ...marks],
      rules,
      formulas,
    );
  }
}
