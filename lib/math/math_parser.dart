/// قراءة المعادلة المكتوبة كنص، مثل `v = {d|t}` أو `√{b^{2} − 4ac}`.
///
/// القواعد:
/// - `{أ|ب}` كسر، و`√{}` و`∛{}` جذور، و`root{n|x}` جذر نوني.
/// - `^{}` أس و`_{}` دليل، ويكفي حرف واحد بلا أقواس.
/// - `∑ ∏ ∫ lim` تأخذ حدودها من `^` و`_`.
/// - `vec{} bar{} hat{} abs{}`، و`mat{a,b;c,d}` و`det{}` و`sys{}`.
/// - تبدأ معادلة الكيمياء بـ `c:`، وفيها تنزل الأعداد بعد الحروف وحدها.
///
/// القراءة لا تفشل أبداً: ما لا يُفهم يُعرض كما هو.
library;

const String equationOpen = '⟦';
const String equationClose = '⟧';
const String chemistryPrefix = 'c:';

final RegExp equationPattern = RegExp(
  '$equationOpen([^$equationOpen$equationClose]*)$equationClose',
);

sealed class MathNode {
  const MathNode();
}

enum SymbolKind { ordinary, operator, open, close, punctuation }

class MathSymbol extends MathNode {
  const MathSymbol(this.text, [this.kind = SymbolKind.ordinary]);
  final String text;
  final SymbolKind kind;
}

/// كلمات عربية داخل المعادلة، تُرسم بخط الورقة.
class MathWords extends MathNode {
  const MathWords(this.text);
  final String text;
}

class MathSpace extends MathNode {
  const MathSpace();
}

class MathRow extends MathNode {
  const MathRow(this.children);
  final List<MathNode> children;
  bool get isEmpty => children.every((c) => c is MathSpace);
}

class MathFraction extends MathNode {
  const MathFraction(this.top, this.bottom);
  final MathNode top;
  final MathNode bottom;
}

class MathRoot extends MathNode {
  const MathRoot(this.body, [this.index]);
  final MathNode body;
  final MathNode? index;
}

class MathScript extends MathNode {
  const MathScript(this.base, {this.sup, this.sub});
  final MathNode base;
  final MathNode? sup;
  final MathNode? sub;
}

/// رمز كبير بحدود: مجموع أو تكامل أو نهاية أو سهم تفاعل.
class MathBig extends MathNode {
  const MathBig(this.symbol, {this.sup, this.sub});
  final String symbol;
  final MathNode? sup;
  final MathNode? sub;
}

class MathFence extends MathNode {
  const MathFence(this.open, this.body, this.close);
  final String open;
  final MathNode body;
  final String close;
}

enum MathMark { vector, bar, hat }

class MathAccent extends MathNode {
  const MathAccent(this.mark, this.body);
  final MathMark mark;
  final MathNode body;
}

class MathTable extends MathNode {
  const MathTable(this.open, this.rows, this.close);
  final String open;
  final List<List<MathNode>> rows;
  final String close;
}

MathNode parseMath(String source) {
  // رموز متشابهة شكلاً تكتبها بعض لوحات المفاتيح.
  source = source
      .replaceAll('\u2206', '\u0394')
      .replaceAll('\u2126', '\u03A9')
      .replaceAll('\u00B5', '\u03BC');
  final chemistry = source.startsWith(chemistryPrefix);
  final text = _normalize(
    chemistry ? source.substring(chemistryPrefix.length) : source,
    chemistry,
  );
  final parser = _Parser(
    String.fromCharCodes(text.runes).runes.map(String.fromCharCode).toList(),
    chemistry,
  );
  return parser.whole();
}

String _normalize(String text, bool chemistry) => text
    .replaceAll('<=>', chemistry ? '⇌' : '⇔')
    .replaceAll('->', '→')
    .replaceAll('=>', '⇒')
    .replaceAll('<=', '≤')
    .replaceAll('>=', '≥')
    .replaceAll('!=', '≠')
    .replaceAll('*', '×')
    .replaceAll("''", '″')
    .replaceAll("'", '′')
    .replaceAll('-', '−');

const Set<String> _operators = {
  '+', '−', '×', '÷', '±', '∓', '·', '⋅', '=', '≠', '≈', '≡', '≅', '∼', '<', //
  '>', '≤', '≥', '∝', '⊥', '∥', '∈', '∉', '⊂', '⊆', '⊃', '⊇', '∪', '∩', '∧',
  '∨', '⊕', '→', '←', '↔', '⇒', '⇔', '⇌', '∴', '∵',
};
const Set<String> _big = {'∑', '∏', '∫', '∬', '∮'};
const Set<String> _arrows = {'→', '⇌', '←', '↔'};
const Set<String> _functions = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'log', 'ln', 'exp', 'max', 'min', //
  'mod', 'gcd', 'AND', 'OR', 'NOT', 'XOR', 'NAND', 'NOR',
};
const Set<String> _units = {
  'kg', 'gm', 'cm', 'mm', 'km', 'nm', 'Hz', 'kHz', 'MHz', 'Pa', 'kPa', //
  'eV', 'kW', 'mol', 'ms', 'rad', 'kJ', 'cal', 'atm', 'mL', 'Wb', 'mA', 'kV',
};

bool _isLatin(String c) => RegExp(r'^[A-Za-z]$').hasMatch(c);
bool _isDigit(String c) => RegExp(r'^[0-9٠-٩]$').hasMatch(c);
bool _isArabic(String c) {
  final r = c.runes.first;
  return (r >= 0x620 && r <= 0x65F) || (r >= 0x670 && r <= 0x6D3);
}

/// الحرف المائل في خط المعادلات.
String italic(String letter) {
  final c = letter.codeUnitAt(0);
  if (c >= 0x41 && c <= 0x5A) return String.fromCharCode(0xE000 + c - 0x41);
  if (c >= 0x61 && c <= 0x7A) {
    return String.fromCharCode(0xE000 + 26 + c - 0x61);
  }
  return letter;
}

class _Parser {
  _Parser(this.s, this.chemistry);

  final List<String> s;
  final bool chemistry;
  int i = 0;
  bool _inTable = false;

  bool get _done => i >= s.length;

  MathNode whole() {
    final parts = <MathNode>[];
    while (!_done) {
      parts.addAll(_row(const {}).children);
      // قوس إغلاق بلا فتح يُعرض كما هو.
      if (!_done) parts.add(MathSymbol(s[i++]));
    }
    return MathRow(parts);
  }

  MathRow _row(Set<String> stops) {
    final out = <MathNode>[];
    var unit = false;
    while (!_done) {
      final c = s[i];
      if (stops.contains(c) || c == '}') break;
      if (c == '^' || c == '_') {
        i++;
        _attach(out, sup: c == '^');
        continue;
      }
      if (c.trim().isEmpty) {
        i++;
        if (out.isNotEmpty && out.last is! MathSpace) {
          out.add(const MathSpace());
        }
        continue;
      }
      if (_isLatin(c)) {
        final previous = out.where((n) => n is! MathSpace).lastOrNull;
        final spaced = out.isNotEmpty && out.last is MathSpace;
        // «20 N» و«m/s»: حرف بعد عدد ومسافة وحدة قياس، لا متغير.
        final afterNumber =
            spaced && previous is MathSymbol && _isDigit(previous.text[0]);
        final afterSlash =
            unit && previous is MathSymbol && previous.text == '/';
        unit = afterNumber || afterSlash;
        out.addAll(_word(unit));
        continue;
      }
      if (c != '/') unit = false;
      out.add(_atom(stops));
    }
    return MathRow(out);
  }

  void _attach(List<MathNode> out, {required bool sup}) {
    final MathNode value;
    if (chemistry && sup && !_done && s[i] != '{') {
      // شحنة مثل ^2− أو ^+.
      final start = i;
      while (!_done && _isDigit(s[i])) {
        i++;
      }
      if (!_done && (s[i] == '+' || s[i] == '−')) i++;
      if (i == start) i++;
      value = MathSymbol(s.sublist(start, i.clamp(0, s.length)).join());
    } else {
      value = _argument();
    }
    while (out.isNotEmpty && out.last is MathSpace) {
      out.removeLast();
    }
    final base = out.isEmpty ? const MathRow([]) : out.removeLast();
    out.add(switch (base) {
      MathBig() => MathBig(
        base.symbol,
        sup: sup ? value : base.sup,
        sub: sup ? base.sub : value,
      ),
      MathSymbol(:final text) when _arrows.contains(text) => MathBig(
        text,
        sup: sup ? value : null,
        sub: sup ? null : value,
      ),
      MathScript(:final base, sup: final oldSup, sub: final oldSub)
          when (sup ? oldSup : oldSub) == null =>
        MathScript(base, sup: sup ? value : oldSup, sub: sup ? oldSub : value),
      _ => MathScript(base, sup: sup ? value : null, sub: sup ? null : value),
    });
  }

  /// ما بين قوسين، أو الرمز التالي وحده.
  MathNode _argument() {
    while (!_done && s[i].trim().isEmpty) {
      i++;
    }
    if (_done) return const MathRow([]);
    if (s[i] == '{') return _braces();
    if (s[i] == '}' || s[i] == '|') return const MathRow([]);
    if (_isLatin(s[i])) return MathSymbol(_letter(s[i++], false));
    return _atom(const {});
  }

  MathNode _braces() {
    i++;
    final first = _row(const {'|'});
    if (!_done && s[i] == '|') {
      i++;
      final second = _row(const {});
      if (!_done) i++;
      return MathFraction(first, second);
    }
    if (!_done) i++;
    return first;
  }

  String _letter(String c, bool upright) =>
      chemistry || upright ? c : italic(c);

  List<MathNode> _word(bool unit) {
    final start = i;
    while (!_done && _isLatin(s[i])) {
      i++;
    }
    final word = s.sublist(start, i).join();
    if (!_done && s[i] == '{') {
      // «mvec{a}»: متغير ملاصق لأمر.
      for (final name in const [
        'vec',
        'bar',
        'hat',
        'abs',
        'root',
        'mat',
        'det',
        'sys',
      ]) {
        if (!word.endsWith(name)) continue;
        final before = word.substring(0, word.length - name.length);
        return [
          for (final c in before.split(''))
            if (c.isNotEmpty) MathSymbol(_letter(c, false)),
          _command(name)!,
        ];
      }
    }
    if (word == 'lim') return const [MathBig('lim')];
    if (_functions.contains(word)) {
      return [MathSymbol(word), const MathSpace()];
    }
    if (unit || _units.contains(word)) return [MathSymbol(word)];
    if (chemistry) return _formula(word);
    return [for (final c in word.split('')) MathSymbol(italic(c))];
  }

  /// في الكيمياء: العدد بعد رمز العنصر دليل سفلي.
  List<MathNode> _formula(String word) {
    if (_done || !_isDigit(s[i])) return [MathSymbol(word)];
    return [MathScript(MathSymbol(word), sub: MathSymbol(_digits()))];
  }

  String _digits() {
    final start = i;
    while (!_done &&
        (_isDigit(s[i]) ||
            ((s[i] == '.' || (s[i] == ',' && !_inTable) || s[i] == '٫') &&
                i + 1 < s.length &&
                _isDigit(s[i + 1]) &&
                _isDigit(s[i - 1])))) {
      i++;
    }
    return s.sublist(start, i).join();
  }

  MathNode? _command(String word) {
    switch (word) {
      case 'vec':
        return MathAccent(MathMark.vector, _braces());
      case 'bar':
        return MathAccent(MathMark.bar, _braces());
      case 'hat':
        return MathAccent(MathMark.hat, _braces());
      case 'abs':
        return MathFence('|', _braces(), '|');
      case 'root':
        final both = _braces();
        return both is MathFraction
            ? MathRoot(both.bottom, both.top)
            : MathRoot(both);
      case 'mat':
        return MathTable('[', _cells(), ']');
      case 'det':
        return MathTable('|', _cells(), '|');
      case 'sys':
        return MathTable('{', _cells(), '');
    }
    return null;
  }

  List<List<MathNode>> _cells() {
    i++;
    final outer = _inTable;
    _inTable = true;
    final rows = <List<MathNode>>[[]];
    while (true) {
      rows.last.add(_row(const {',', ';'}));
      if (_done) break;
      final c = s[i++];
      if (c == '}') break;
      if (c == ';') rows.add([]);
    }
    _inTable = outer;
    return rows;
  }

  MathNode _atom(Set<String> stops) {
    final c = s[i];
    if (_isDigit(c)) return MathSymbol(_digits());
    if (_isArabic(c)) {
      final start = i;
      while (!_done &&
          (_isArabic(s[i]) ||
              (s[i] == ' ' && i + 1 < s.length && _isArabic(s[i + 1])))) {
        i++;
      }
      return MathWords(s.sublist(start, i).join());
    }
    i++;
    switch (c) {
      case '{':
        i--;
        return _braces();
      case '√':
        return MathRoot(_argument());
      case '∛':
        return MathRoot(_argument(), const MathSymbol('3'));
      case '∜':
        return MathRoot(_argument(), const MathSymbol('4'));
      case '(' || '[':
        final close = c == '(' ? ')' : ']';
        final from = i;
        final body = _row({...stops, close});
        if (!_done && s[i] == close) {
          i++;
          final fence = MathFence(c, body, close);
          if (chemistry && !_done && _isDigit(s[i])) {
            return MathScript(fence, sub: MathSymbol(_digits()));
          }
          return fence;
        }
        i = from;
        return MathSymbol(c, SymbolKind.open);
      case ')' || ']':
        return MathSymbol(c, SymbolKind.close);
      case ',' || ';' || ':' || '،' || '؛':
        return MathSymbol(c, SymbolKind.punctuation);
    }
    if (_big.contains(c)) return MathBig(c);
    return MathSymbol(
      c,
      _operators.contains(c) ? SymbolKind.operator : SymbolKind.ordinary,
    );
  }
}
