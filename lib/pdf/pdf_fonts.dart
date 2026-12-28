import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';

import '../models/exam.dart';
import '../math/math_parser.dart';
import '../models/print_style.dart';
import '../quran/quran_ref.dart';
import 'quran_shapes.dart';

class _FamilyFiles {
  const _FamilyFiles(this.regular, this.bold, this.marks);

  final ByteData regular;
  final ByteData bold;
  final List<MarkAnchors> marks;

  FontFamily attach(PdfDocument document) => FontFamily(
    FontFace(PdfTtfFont(document, regular), marks[0]),
    FontFace(PdfTtfFont(document, bold), marks[1]),
  );
}

/// ملفات الخطوط كما تُقرأ من الحزمة. كل خط يُحمّل مرة واحدة.
class PdfFontFiles {
  PdfFontFiles._(
    this._font,
    this._main,
    this._others,
    this._symbols,
    this._math,
    this._quran,
    this._slanted,
  );

  /// غامق نيو رومان المائل، بدل الغامق العادي.
  final ByteData? _slanted;
  static ByteData? _slantedFile;

  static final Map<PrintFont, _FamilyFiles> _families = {};
  static ByteData? _symbolsFile;
  static ByteData? _mathFile;

  /// خط الورقة [font]، ومعه [others] المستعملة في أجزاء من نصها.
  static Future<PdfFontFiles> load([
    PrintFont font = PrintFont.cairo,
    Iterable<PrintFont> others = const [],
    bool quran = false,
    bool slanted = false,
  ]) async {
    // بالتتابع: Future.wait لا يعمل مع المستقبلات المتزامنة لحزمة الملفات.
    final main = await _family(font);
    final extra = <PrintFont, _FamilyFiles>{};
    for (final other in {
      ...others,
      // الخط اللاتيني يحتاج خطاً لحروفه العربية.
      ?font.arabic,
      for (final other in others) ?other.arabic,
    }) {
      if (other != font) extra[other] = await _family(other);
    }
    return PdfFontFiles._(
      font,
      main,
      extra,
      _symbolsFile ??= await rootBundle.load('assets/pdf/Symbols.ttf'),
      _mathFile ??= await rootBundle.load('assets/math/WaraqatiMath.ttf'),
      quran ? await QuranShapes.load() : null,
      slanted
          ? _slantedFile ??= await rootBundle.load(
              'assets/pdf/TimesItalic-700.ttf',
            )
          : null,
    );
  }

  static Future<PdfFontFiles> forPaper(ExamDraft paper) {
    final text = jsonEncode(paper.toJson());
    return load(
      paper.style.font,
      [
        for (final font in PrintFont.values)
          if (text.contains('[[@${font.name}:') ||
              paper.style.headerFont.font == font ||
              paper.style.footerFont.font == font)
            font,
      ],
      text.contains('$equationOpen${QuranRef.prefix}'),
      paper.style.slanted,
    );
  }

  static Future<_FamilyFiles> _family(PrintFont font) async {
    final ready = _families[font];
    if (ready != null) return ready;
    Future<ByteData> file(int weight) =>
        rootBundle.load('assets/pdf/${font.file}-$weight.ttf');
    Future<MarkAnchors> marks(int weight) async => MarkAnchors(
      jsonDecode(
        await rootBundle.loadString('assets/pdf/${font.file}-$weight.json'),
      ) as Map<String, dynamic>,
    );
    return _families[font] = _FamilyFiles(await file(400), await file(700), [
      await marks(400),
      await marks(700),
    ]);
  }

  final PrintFont _font;
  final _FamilyFiles _main;
  final Map<PrintFont, _FamilyFiles> _others;
  final ByteData _symbols;
  final ByteData _math;
  final QuranShapes? _quran;

  PdfFonts attach(PdfDocument document) => PdfFonts(
    _slanted == null
        ? _main.attach(document)
        : FontFamily(
            FontFace(PdfTtfFont(document, _main.regular), _main.marks[0]),
            FontFace(PdfTtfFont(document, _slanted), _main.marks[1]),
          ),
    {
      for (final MapEntry(:key, :value) in _others.entries)
        key: value.attach(document),
    },
    FontFace(PdfTtfFont(document, _symbols), null),
    FontFace(PdfTtfFont(document, _math), null),
    font: _font,
    quran: _quran,
    quranFace: _quran == null
        ? null
        : FontFace(PdfTtfFont(document, _quran.font), null),
  );
}

class FontFamily {
  const FontFamily(this.regular, this.bold);

  final FontFace regular;
  final FontFace bold;

  FontFace weight({required bool bold}) => bold ? this.bold : regular;
}

class FontFace {
  FontFace(this.font, this.anchors);

  final PdfFont font;
  final MarkAnchors? anchors;

  double advance(int rune) => font.glyphMetrics(rune).advanceWidth;
}

class PdfFonts {
  PdfFonts(
    this.main,
    this.others,
    this.symbols,
    this.math, {
    this.font = PrintFont.cairo,
    this.quran,
    this.quranFace,
  });

  /// لا يُحمّلان إلا لورقة فيها آيات.
  final QuranShapes? quran;
  final FontFace? quranFace;

  /// خط الورقة.
  final PrintFont font;
  final FontFamily main;
  final Map<PrintFont, FontFamily> others;
  final FontFace symbols;
  final FontFace math;

  /// رموز لا يملكها أي خط، لننبّه المدرس إليها.
  final Set<int> missing = {};

  /// null لخط الورقة.
  FontFamily family(PrintFont? font) => others[font] ?? main;

  FontFace faceFor(int rune, {required bool bold, PrintFont? font}) {
    final main = family(font).weight(bold: bold);
    if (main.font.isRuneSupported(rune)) return main;
    final arabic = (font ?? this.font).arabic;
    if (arabic != null) {
      final face = family(arabic).weight(bold: bold);
      if (face.font.isRuneSupported(rune)) return face;
    }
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
