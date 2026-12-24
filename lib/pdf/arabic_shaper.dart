/// وصل الحروف العربية وترتيب الاتجاهين (UAX #9 بلا رموز التضمين).
///
/// حزمة pdf ترسم الحروف كما هي من اليسار، فنسلّمها النص موصولاً ومرتّباً
/// بصرياً. التشكيل يبقى مع حرفه في [Cluster.marks] ليوضع بنقاط الارتكاز.
library;

class Cluster {
  Cluster(this.original, {this.style = 0}) : rune = original;

  /// الحرف كما كُتب، ومنه يُعرف اتجاهه.
  final int original;

  /// رقم نمط المقطع الذي جاء منه الحرف.
  final int style;

  /// الشكل المرسوم بعد الوصل.
  int rune;
  int level = 0;

  /// التشكيل، ومع كل علامة رقم الجزء في «لا» (0 للام و1 للألف).
  final List<(int mark, int component)> marks = [];

  /// رقم المعادلة إن كان الحرف مكان معادلة.
  int? equation;

  bool get isSpace => original == 0x20 || original == 0x09;
}

const int _shadda = 0x651;

bool isMark(int r) => (r >= 0x64B && r <= 0x655) || r == 0x670;

final Map<int, List<int>> _forms = () {
  final forms = <int, List<int>>{};
  var code = 0xFE80;
  const counts = {
    0x621: 1, 0x622: 2, 0x623: 2, 0x624: 2, 0x625: 2, 0x626: 4, //
    0x627: 2, 0x628: 4, 0x629: 2, 0x62A: 4, 0x62B: 4, 0x62C: 4,
    0x62D: 4, 0x62E: 4, 0x62F: 2, 0x630: 2, 0x631: 2, 0x632: 2,
    0x633: 4, 0x634: 4, 0x635: 4, 0x636: 4, 0x637: 4, 0x638: 4,
    0x639: 4, 0x63A: 4, 0x641: 4, 0x642: 4, 0x643: 4, 0x644: 4,
    0x645: 4, 0x646: 4, 0x647: 4, 0x648: 2, 0x649: 2, 0x64A: 4,
  };
  counts.forEach((letter, count) {
    forms[letter] = [for (var i = 0; i < count; i++) code + i];
    code += count;
  });
  const extra = {
    0x67E: (0xFB56, 4), 0x686: (0xFB7A, 4), 0x698: (0xFB8A, 2), //
    0x6A4: (0xFB6A, 4), 0x6A9: (0xFB8E, 4), 0x6AF: (0xFB92, 4),
    0x6CC: (0xFBFC, 4),
  };
  extra.forEach((letter, form) {
    forms[letter] = [for (var i = 0; i < form.$2; i++) form.$1 + i];
  });
  return forms;
}();

const Map<int, int> _lamAlef = {
  0x622: 0xFEF5,
  0x623: 0xFEF7,
  0x625: 0xFEF9,
  0x627: 0xFEFB,
};

/// يصل مقاطع نص متتابعة، ولكل مقطع رقم نمط.
List<Cluster> shape(List<(String text, int style)> runs) {
  final raw = <Cluster>[];
  final breaks = <int>{}; // مواضع يمنع عندها فاصل ZWNJ الوصل
  for (final (text, style) in runs) {
    for (final rune in text.runes) {
      if (rune == 0x200C) {
        breaks.add(raw.length);
        continue;
      }
      if ((rune >= 0x200B && rune <= 0x200F) ||
          (rune >= 0x202A && rune <= 0x202E) ||
          (rune >= 0x2066 && rune <= 0x2069) ||
          rune == 0xFEFF ||
          (rune < 0x20 && rune != 0x09)) {
        continue;
      }
      if (isMark(rune) && raw.isNotEmpty && !raw.last.isSpace) {
        final marks = raw.last.marks;
        // الشدّة أولاً دائماً، لأن الحركة تُبنى فوقها.
        rune == _shadda ? marks.insert(0, (rune, 0)) : marks.add((rune, 0));
        continue;
      }
      raw.add(Cluster(rune == 0xA0 ? 0x20 : rune, style: style));
    }
  }

  bool joinsForward(int i) =>
      raw[i].original == 0x640 || _forms[raw[i].original]?.length == 4;
  bool joinsBackward(int i) =>
      raw[i].original == 0x640 || (_forms[raw[i].original]?.length ?? 1) > 1;
  bool linked(int i) =>
      i > 0 &&
      i < raw.length &&
      !breaks.contains(i) &&
      joinsForward(i - 1) &&
      joinsBackward(i);

  final out = <Cluster>[];
  for (var i = 0; i < raw.length; i++) {
    final c = raw[i];
    if (c.original == 0x644 && linked(i + 1)) {
      final ligature = _lamAlef[raw[i + 1].original];
      if (ligature != null) {
        c.rune = ligature + (linked(i) ? 1 : 0);
        c.marks.addAll([for (final (mark, _) in raw[i + 1].marks) (mark, 1)]);
        out.add(c);
        i++;
        continue;
      }
    }
    final forms = _forms[c.original];
    if (forms != null) {
      final before = linked(i);
      final after = linked(i + 1);
      c.rune =
          forms[before && after
              ? 3
              : after
              ? 2
              : before
              ? 1
              : 0];
    }
    out.add(c);
  }
  return out;
}

enum _Dir { l, r, en, an, es, cs, et, on }

_Dir _classOf(int r) {
  if (r >= 0x30 && r <= 0x39) return _Dir.en;
  if (r == 0xB2 || r == 0xB3 || r == 0xB9) return _Dir.en;
  if (r >= 0x2070 && r <= 0x2089) return _Dir.en;
  if (r >= 0x660 && r <= 0x669) return _Dir.an;
  if (r == 0x66B || r == 0x66C) return _Dir.an;
  if (r == 0x2B || r == 0x2D || r == 0x2212) return _Dir.es;
  if (r == 0x2C || r == 0x2E || r == 0x2F || r == 0x3A || r == 0x60C) {
    return _Dir.cs;
  }
  if (r == 0x25 || r == 0x23 || r == 0x24 || r == 0xB0 || r == 0x66A) {
    return _Dir.et;
  }
  if (r == 0x61B || r == 0x61F) return _Dir.r;
  if ((r >= 0x590 && r <= 0x8FF) ||
      (r >= 0xFB1D && r <= 0xFDFF) ||
      (r >= 0xFE70 && r <= 0xFEFE)) {
    return _Dir.r;
  }
  // المعادلة كتلة من اليسار.
  if (r == 0xFFFC) return _Dir.l;
  if ((r >= 0x41 && r <= 0x5A) ||
      (r >= 0x61 && r <= 0x7A) ||
      (r >= 0xC0 && r <= 0x24F && r != 0xD7 && r != 0xF7) ||
      (r >= 0x370 && r <= 0x52F) ||
      (r >= 0x2100 && r <= 0x214F)) {
    return _Dir.l;
  }
  return _Dir.on;
}

const Map<int, int> _brackets = {0x28: 0x29, 0x5B: 0x5D, 0x7B: 0x7D};

final Map<int, int> _mirrors = () {
  const pairs = ['()', '[]', '{}', '<>', '«»', '≤≥', '‹›', '⟨⟩'];
  return {
    for (final p in pairs) ...{
      p.codeUnitAt(0): p.codeUnitAt(1),
      p.codeUnitAt(1): p.codeUnitAt(0),
    },
  };
}();

/// يحدّد مستوى الاتجاه لكل حرف في الفقرة.
void resolveDirections(List<Cluster> text, {required bool rtl}) {
  final n = text.length;
  final kind = [for (final c in text) _classOf(c.original)];
  final base = rtl ? _Dir.r : _Dir.l;
  final baseLevel = rtl ? 1 : 0;

  bool number(int i) =>
      i >= 0 && i < n && (kind[i] == _Dir.en || kind[i] == _Dir.an);

  // إشارة ملتصقة بالعدد مثل «-3» تبقى قبله، بخلاف «1-» في الترقيم.
  for (var i = 0; i < n; i++) {
    if (kind[i] == _Dir.es &&
        number(i + 1) &&
        (i == 0 ||
            text[i - 1].isSpace ||
            _classOf(text[i - 1].original) == _Dir.on)) {
      kind[i] = kind[i + 1];
    }
  }
  // العدد يلازم وحدته اللاتينية: «100 m» لا «m 100».
  for (var i = 0; i < n; i++) {
    if (kind[i] != _Dir.en || (i > 0 && kind[i - 1] == _Dir.en)) continue;
    var end = i;
    while (end < n &&
        (kind[end] == _Dir.en ||
            ((kind[end] == _Dir.cs || kind[end] == _Dir.et) &&
                (number(end + 1) || kind[end] == _Dir.et)))) {
      end++;
    }
    final unit = end < n && text[end].isSpace ? end + 1 : end;
    if (unit < n && kind[unit] == _Dir.l) kind.fillRange(i, end, _Dir.l);
  }
  // W2: رقم بعد حرف عربي يُعامل كرقم عربي (لا يغيّر الترتيب هنا إلا مع W7).
  var strong = base;
  final afterArabic = List.filled(n, false);
  for (var i = 0; i < n; i++) {
    if (kind[i] == _Dir.r || kind[i] == _Dir.l) strong = kind[i];
    afterArabic[i] = strong == _Dir.r;
  }
  // W4: فاصل واحد بين رقمين.
  for (var i = 1; i < n - 1; i++) {
    if ((kind[i] == _Dir.cs || kind[i] == _Dir.es) &&
        number(i - 1) &&
        kind[i - 1] == kind[i + 1] &&
        (kind[i] == _Dir.cs || !afterArabic[i])) {
      kind[i] = kind[i - 1];
    }
  }
  // W5: علامات مثل % و° الملاصقة للرقم.
  for (var i = 1; i < n; i++) {
    if (kind[i] == _Dir.et && kind[i - 1] == _Dir.en) kind[i] = _Dir.en;
  }
  for (var i = n - 2; i >= 0; i--) {
    if (kind[i] == _Dir.et && kind[i + 1] == _Dir.en) kind[i] = _Dir.en;
  }
  // W6 وW7.
  strong = base;
  for (var i = 0; i < n; i++) {
    switch (kind[i]) {
      case _Dir.es || _Dir.cs || _Dir.et:
        kind[i] = _Dir.on;
      case _Dir.l || _Dir.r:
        strong = kind[i];
      case _Dir.en when strong == _Dir.l:
        kind[i] = _Dir.l;
      default:
    }
  }

  _Dir? side(int i) => switch (kind[i]) {
    _Dir.l => _Dir.l,
    _Dir.r || _Dir.en || _Dir.an => _Dir.r,
    _ => null,
  };

  // N0: القوس يتبع ما بداخله، حتى لا ينفصل قوسا «(aq)».
  final open = <int>[];
  final pairs = <(int, int)>[];
  for (var i = 0; i < n; i++) {
    final r = text[i].original;
    if (_brackets.containsKey(r)) {
      open.add(i);
    } else if (_brackets.containsValue(r)) {
      final at = open.lastIndexWhere((o) => _brackets[text[o].original] == r);
      if (at >= 0) {
        pairs.add((open[at], i));
        open.removeRange(at, open.length);
      }
    }
  }
  pairs.sort((a, b) => a.$1.compareTo(b.$1));
  for (final (start, end) in pairs) {
    var same = false;
    var opposite = false;
    for (var i = start + 1; i < end; i++) {
      final s = side(i);
      if (s == base) same = true;
      if (s != null && s != base) opposite = true;
    }
    if (!same && !opposite) continue;
    var direction = base;
    if (!same) {
      var before = base;
      for (var i = start - 1; i >= 0; i--) {
        final s = side(i);
        if (s != null) {
          before = s;
          break;
        }
      }
      if (before != base) direction = before;
    }
    kind[start] = direction;
    kind[end] = direction;
  }

  // N1 وN2: المحايد بين اتجاهين متشابهين يتبعهما، وإلا يتبع الفقرة.
  for (var i = 0; i < n; i++) {
    if (kind[i] != _Dir.on) continue;
    var end = i;
    while (end < n && kind[end] == _Dir.on) {
      end++;
    }
    final before = i == 0 ? base : side(i - 1)!;
    final after = end == n ? base : side(end)!;
    kind.fillRange(i, end, before == after ? before : base);
    i = end;
  }

  for (var i = 0; i < n; i++) {
    text[i].level = switch (kind[i]) {
      _Dir.r => 1,
      _Dir.l => rtl ? 2 : 0,
      _Dir.en || _Dir.an => 2,
      _ => baseLevel,
    };
  }
}

/// الترتيب البصري من اليسار لسطر واحد (L2 وL4).
List<Cluster> visualOrder(List<Cluster> line) {
  final out = [...line];
  for (var level = 2; level >= 1; level--) {
    for (var i = 0; i < out.length; i++) {
      if (out[i].level < level) continue;
      var end = i;
      while (end < out.length && out[end].level >= level) {
        end++;
      }
      out.setRange(i, end, out.sublist(i, end).reversed.toList());
      i = end;
    }
  }
  return out;
}

/// الشكل المرسوم مع قلب الأقواس في السياق العربي.
int displayRune(Cluster c) =>
    c.level.isOdd ? (_mirrors[c.rune] ?? c.rune) : c.rune;
