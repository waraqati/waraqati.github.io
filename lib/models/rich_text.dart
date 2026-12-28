/// التنسيق داخل النص: `**غامق**` و`__خط تحته__` و`[[18:حجم]]` و`[[#C62828:لون]]`
/// و`[[@amiri:نوع الخط]]`.
///
/// يُخزَّن النص مع علاماته، فيبقى مقروءاً وصالحاً للنسخ. القراءة تعطي نمط كل
/// حرف، والتعديل يغيّر أنماط الحروف ثم يكتب العلامات من جديد، فلا تتشابك.
library;

import '../math/equations.dart';
import 'print_style.dart';

/// يحل محل المعادلة في النص الظاهر، حرفاً واحداً لا ينقسم.
const String equationMark = '\uFFFC';

class RichStyle {
  const RichStyle({
    this.bold = false,
    this.underline = false,
    this.size,
    this.color,
    this.font,
  });

  static const RichStyle plain = RichStyle();

  final bool bold;
  final bool underline;

  /// بالنقاط، أو null لحجم الورقة.
  final double? size;

  /// ‎0xRRGGBB، أو null للأسود.
  final int? color;

  /// null لخط الورقة.
  final PrintFont? font;

  RichStyle _with({
    bool? bold,
    bool? underline,
    double? Function()? size,
    int? Function()? color,
    PrintFont? Function()? font,
  }) => RichStyle(
    bold: bold ?? this.bold,
    underline: underline ?? this.underline,
    size: size == null ? this.size : size(),
    color: color == null ? this.color : color(),
    font: font == null ? this.font : font(),
  );

  RichStyle withBold(bool value) => _with(bold: value);
  RichStyle withUnderline(bool value) => _with(underline: value);
  RichStyle withSize(double? value) => _with(size: () => value);
  RichStyle withColor(int? value) => _with(color: () => value);
  RichStyle withFont(PrintFont? value) => _with(font: () => value);

  @override
  bool operator ==(Object other) =>
      other is RichStyle &&
      other.bold == bold &&
      other.underline == underline &&
      other.size == size &&
      other.color == color &&
      other.font == font;

  @override
  int get hashCode => Object.hash(bold, underline, size, color, font);
}

const double minTextSize = 6;
const double maxTextSize = 60;

final RegExp _token = RegExp(
  r'\[\[(\d{1,2}(?:\.5)?|#[0-9A-Fa-f]{6}|@(?:cairo|naskh|amiri|tajawal|times|arial|almarai|scheherazade|kufi|ruqaa)):|\]\]|\*+|_+|\n',
);

/// نتيجة قراءة نص منسّق، لكل وحدة نصية فيه نمطها وهل هي علامة.
class RichParse {
  RichParse(this.raw)
    : isMarker = List.filled(raw.length, false),
      styles = List.filled(raw.length, RichStyle.plain),
      equations = equationsIn(raw) {
    final open = <Match>[];
    Match? bold;
    Match? underline;
    for (final token in _token.allMatches(raw)) {
      // ما داخل المعادلة ليس تنسيقاً.
      if (equationAt(token.start) != null) continue;
      final text = token[0]!;
      if (text == '\n') {
        // الغامق والخط تحته لا يعبران السطر.
        bold = null;
        underline = null;
      } else if (text == '**') {
        if (bold != null && token.start > bold.end) {
          _apply(bold, token, (s) => s.withBold(true));
          bold = null;
        } else {
          bold = token;
        }
      } else if (text == '__') {
        // نقاط الفراغ «____» ليست علامة، لذلك يُشترط شرطتان بالضبط.
        if (underline != null && token.start > underline.end) {
          _apply(underline, token, (s) => s.withUnderline(true));
          underline = null;
        } else {
          underline = token;
        }
      } else if (text == ']]') {
        if (open.isEmpty) continue;
        final start = open.removeLast();
        final value = start[1]!;
        if (value.startsWith('#')) {
          final color = int.parse(value.substring(1), radix: 16);
          // الأعمق يغلب، لأنه أُغلق أولاً.
          _apply(start, token, (s) => s.color == null ? s.withColor(color) : s);
        } else if (value.startsWith('@')) {
          final font = PrintFont.values.byName(value.substring(1));
          _apply(start, token, (s) => s.font == null ? s.withFont(font) : s);
        } else {
          final size = double.parse(value).clamp(minTextSize, maxTextSize);
          _apply(start, token, (s) => s.size == null ? s.withSize(size) : s);
        }
      } else if (text.startsWith('[[')) {
        open.add(token);
      }
    }
  }

  final String raw;
  final List<bool> isMarker;
  final List<RichStyle> styles;
  final List<(int start, int end, String source)> equations;

  (int, int, String)? equationAt(int offset) {
    for (final e in equations) {
      if (offset >= e.$1 && offset < e.$2) return e;
    }
    return null;
  }

  void _apply(Match from, Match to, RichStyle Function(RichStyle) change) {
    for (final m in [from, to]) {
      isMarker.fillRange(m.start, m.end, true);
    }
    for (var i = from.end; i < to.start; i++) {
      styles[i] = change(styles[i]);
    }
  }

  /// مقاطع النص الظاهر، بلا علامات. كل معادلة تظهر [equationMark] واحدة،
  /// بترتيب [equations].
  List<(String text, RichStyle style)> get runs {
    final out = <(String, RichStyle)>[];
    final run = StringBuffer();
    var style = RichStyle.plain;
    for (var i = 0; i < raw.length; i++) {
      if (isMarker[i]) continue;
      final equation = equationAt(i);
      if (equation != null && i > equation.$1) continue;
      if (styles[i] != style && run.isNotEmpty) {
        out.add((run.toString(), style));
        run.clear();
      }
      style = styles[i];
      run.write(equation == null ? raw[i] : equationMark);
    }
    if (run.isNotEmpty) out.add((run.toString(), style));
    return out;
  }

  /// النص بلا علامات، والمعادلات بنصها الكامل.
  String get plain => [
    for (var i = 0; i < raw.length; i++)
      if (!isMarker[i]) raw[i],
  ].join();
}

/// نتيجة تنسيق: النص الجديد ومكان التحديد فيه.
typedef RichEdit = ({String text, int start, int end});

/// أنماط الحروف المحددة. بلا تحديد تُعاد أنماط النص كله.
Iterable<RichStyle> selectedStyles(String raw, int start, int end) sync* {
  final parse = RichParse(raw);
  final (from, to) = _range(parse, start, end);
  for (var i = from; i < to; i++) {
    if (!parse.isMarker[i] && raw[i].trim().isNotEmpty) yield parse.styles[i];
  }
}

(int, int) _range(RichParse parse, int start, int end) {
  // المعادلة لا تنقسم.
  for (final (from, to, _) in parse.equations) {
    if (start > from && start < to) start = from;
    if (end > from && end < to) end = to;
  }
  if (start < 0 || end <= start) return (0, parse.raw.length);
  // تحديد لا يضم إلا علامات أو مسافات يُعامل كأنه بلا تحديد.
  for (var i = start; i < end; i++) {
    if (!parse.isMarker[i] && parse.raw[i].trim().isNotEmpty) {
      return (start, end);
    }
  }
  return (0, parse.raw.length);
}

/// يطبّق [change] على التحديد، أو على النص كله إن لم يوجد تحديد.
RichEdit restyle(
  String raw,
  int start,
  int end,
  RichStyle Function(RichStyle) change,
) {
  final parse = RichParse(raw);
  final (from, to) = _range(parse, start, end);
  final text = StringBuffer();
  final styles = <RichStyle>[];
  var first = -1;
  var last = -1;
  var caret = 0;
  for (var i = 0; i < raw.length; i++) {
    if (parse.isMarker[i]) continue;
    if (i < start) caret = styles.length + 1;
    final inside = i >= from && i < to;
    if (inside) {
      if (first < 0) first = styles.length;
      last = styles.length;
    }
    text.write(raw[i]);
    styles.add(inside ? change(parse.styles[i]) : parse.styles[i]);
  }
  final (written, positions) = _write(text.toString(), styles);
  // إن اختلطت علامات كتبها المدرس بيده مع التنسيق نترك النص كما كان.
  final check = RichParse(written);
  if (check.plain != text.toString()) {
    return (text: raw, start: start, end: end);
  }
  if (start >= 0 && end > start && first >= 0 && (from, to) == (start, end)) {
    return (text: written, start: positions[first], end: positions[last] + 1);
  }
  final at = caret == 0
      ? 0
      : caret >= positions.length
      ? written.length
      : positions[caret];
  return (text: written, start: at, end: at);
}

/// يكتب العلامات متداخلة: نوع الخط ثم الحجم ثم اللون ثم الخط تحته ثم الغامق.
(String, List<int>) _write(String text, List<RichStyle> styles) {
  final out = StringBuffer();
  final positions = <int>[];

  void group<T>(
    int from,
    int to,
    T Function(RichStyle) key,
    (String, String)? Function(T) marks,
    void Function(int, int) inner,
  ) {
    for (var i = from; i < to;) {
      final value = key(styles[i]);
      var end = i;
      while (end < to && key(styles[end]) == value) {
        end++;
      }
      final pair = marks(value);
      if (pair != null) out.write(pair.$1);
      inner(i, end);
      if (pair != null) out.write(pair.$2);
      i = end;
    }
  }

  void letters(int from, int to) {
    for (var i = from; i < to; i++) {
      positions.add(out.length);
      out.write(text[i]);
    }
  }

  void sized(int from, int to) => group(
    from,
    to,
    (s) => s.size,
    (size) => size == null ? null : ('[[${_number(size)}:', ']]'),
    (a, b) => group(
      a,
      b,
      (s) => s.color,
      (color) => color == null
          ? null
          : (
              '[[#${color.toRadixString(16).padLeft(6, '0').toUpperCase()}:',
              ']]',
            ),
      (a, b) => group(
        a,
        b,
        (s) => s.underline,
        (on) => on ? ('__', '__') : null,
        (a, b) => group(
          a,
          b,
          (s) => s.bold,
          (on) => on ? ('**', '**') : null,
          letters,
        ),
      ),
    ),
  );

  void line(int from, int to) => group(
    from,
    to,
    (s) => s.font,
    (font) => font == null ? null : ('[[@${font.name}:', ']]'),
    sized,
  );

  var start = 0;
  while (true) {
    final end = text.indexOf('\n', start);
    line(start, end < 0 ? text.length : end);
    if (end < 0) break;
    letters(end, end + 1);
    start = end + 1;
  }
  return (out.toString(), positions);
}

String _number(double value) =>
    value == value.roundToDouble() ? '${value.toInt()}' : '$value';
