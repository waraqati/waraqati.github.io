import 'dart:math' as math;

import 'math_parser.dart';

/// يقيس عرض النص بالخط الذي سيُرسم به. لكل من الشاشة وPDF قياسه.
abstract class MathMeasure {
  double symbols(String text, double size);
  double words(String text, double size);
}

/// عنصر رسم، وإحداثياته من خط الكتابة: س لليمين وص للأعلى.
sealed class MathOp {
  const MathOp();
  MathOp shift(double dx, double dy);
}

class MathText extends MathOp {
  const MathText(this.text, this.x, this.y, this.size, {this.words = false});
  final String text;
  final double x;
  final double y;
  final double size;
  final bool words;

  @override
  MathOp shift(double dx, double dy) =>
      MathText(text, x + dx, y + dy, size, words: words);
}

class MathStroke extends MathOp {
  const MathStroke(this.points, this.width, {this.dashed = false});
  final List<(double, double)> points;
  final double width;
  final bool dashed;

  @override
  MathOp shift(double dx, double dy) => MathStroke(
    [for (final (x, y) in points) (x + dx, y + dy)],
    width,
    dashed: dashed,
  );
}

class MathBox {
  const MathBox(this.width, this.up, this.down, this.ops);

  static const MathBox empty = MathBox(0, 0, 0, []);

  final double width;

  /// الارتفاع فوق خط الكتابة والنزول تحته.
  final double up;
  final double down;
  final List<MathOp> ops;

  double get height => up + down;

  Iterable<MathOp> at(double dx, double dy) => ops.map((o) => o.shift(dx, dy));
}

class MathLayout {
  const MathLayout(this.measure, {this.showSlots = false});

  final MathMeasure measure;

  /// يرسم مربعاً مكان الخانة الفارغة، في محرر المعادلة فقط.
  final bool showSlots;

  /// ارتفاع محور المعادلة (خط الكسر وإشارة =) عن خط الكتابة.
  static const double _axis = 0.26;
  static const double _rule = 0.052;

  MathBox equation(String source, double size) =>
      _node(parseMath(source), size, 0);

  MathBox _node(MathNode node, double size, int depth) => switch (node) {
    MathSymbol(:final text) => _symbol(text, size),
    MathWords(:final text) => MathBox(
      measure.words(text, size),
      size * 0.85,
      size * 0.35,
      [MathText(text, 0, 0, size, words: true)],
    ),
    MathSpace() => MathBox(size * 0.24, 0, 0, const []),
    MathRow() => _row(node, size, depth),
    MathFraction() => _fraction(node, size, depth),
    MathRoot() => _root(node, size, depth),
    MathScript() => _script(node, size, depth),
    MathBig() => _big(node, size, depth),
    MathFence() => _fence(
      node.open,
      _node(node.body, size, depth),
      node.close,
      size,
    ),
    MathAccent() => _accent(node, size, depth),
    MathTable() => _table(node, size, depth),
  };

  static final RegExp _descends = RegExp(
    '[gjpqyQ()\\[\\]{}|/,;βγημρφψχζξ\uE020\uE023\uE029\uE02A\uE032\uE01F]',
  );
  static final RegExp _low = RegExp(
    '^[acemnorsuvwxz\\.,αεικνοπστυω+−=·\uE01A\uE01C\uE01E\uE026-\uE028\uE02B\uE02C\uE02E-\uE031]+\$',
  );

  MathBox _symbol(String text, double size) => MathBox(
    measure.symbols(text, size),
    size * (_low.hasMatch(text) ? 0.5 : 0.72),
    size * (_descends.hasMatch(text) ? 0.22 : 0.01),
    [MathText(text, 0, 0, size)],
  );

  MathBox _slot(double size) {
    if (!showSlots) return MathBox(size * 0.4, size * 0.5, 0, const []);
    final w = size * 0.5;
    final h = size * 0.62;
    return MathBox(w + size * 0.12, h, size * 0.06, [
      MathStroke(
        [
          (size * 0.06, 0),
          (size * 0.06 + w, 0),
          (size * 0.06 + w, h),
          (size * 0.06, h),
          (size * 0.06, 0),
        ],
        size * 0.04,
        dashed: true,
      ),
    ]);
  }

  static bool _any(MathNode node, bool Function(MathNode) test) =>
      test(node) ||
      switch (node) {
        MathRow(:final children) => children.any((c) => _any(c, test)),
        MathFraction(:final top, :final bottom) =>
          _any(top, test) || _any(bottom, test),
        MathRoot(:final body) => _any(body, test),
        MathScript(:final base) => _any(base, test),
        MathFence(:final body) => _any(body, test),
        MathAccent(:final body) => _any(body, test),
        _ => false,
      };

  static bool _latin(MathNode node) =>
      node is MathSymbol &&
      RegExp('[A-Za-zα-ω\uE000-\uE033]').hasMatch(node.text);

  MathBox _row(MathRow row, double size, int depth) {
    if (row.isEmpty) return _slot(size);
    final nodes = [for (final n in row.children) n];
    while (nodes.isNotEmpty && nodes.last is MathSpace) {
      nodes.removeLast();
    }
    final boxes = <MathBox>[];
    MathNode? previous;
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final operator =
          (node is MathSymbol && node.kind == SymbolKind.operator) ||
          (node is MathBig && !'∑∏∫∬∮lim'.contains(node.symbol));
      if (node is MathSpace) {
        // المسافة حول العملية محسوبة أصلاً.
        final next = i + 1 < nodes.length ? nodes[i + 1] : null;
        if (_isOperator(previous) || _isOperator(next)) continue;
      }
      if (operator) {
        final unary =
            previous == null ||
            _isOperator(previous) ||
            (previous is MathSymbol &&
                (previous.kind == SymbolKind.open ||
                    previous.kind == SymbolKind.punctuation));
        final gap = size * (depth > 1 ? 0.1 : 0.22);
        final signed =
            unary && node is MathSymbol && '+−±∓'.contains(node.text);
        if (!signed && boxes.isNotEmpty) {
          boxes.add(MathBox(gap, 0, 0, const []));
        }
        boxes.add(_node(node, size, depth));
        if (!signed) boxes.add(MathBox(gap, 0, 0, const []));
      } else {
        boxes.add(_node(node, size, depth));
        if (node is MathSymbol && node.kind == SymbolKind.punctuation) {
          boxes.add(MathBox(size * 0.18, 0, 0, const []));
        }
      }
      if (node is! MathSpace) previous = node;
    }
    // «القوة = الكتلة × التعجيل» تُقرأ من اليمين، ما لم يكن فيها رمز لاتيني.
    final rtl = _any(row, (n) => n is MathWords) && !_any(row, _latin);
    return _join(rtl ? boxes.reversed.toList() : boxes);
  }

  static bool _isOperator(MathNode? n) =>
      (n is MathSymbol && n.kind == SymbolKind.operator) ||
      (n is MathBig && '→⇌←↔'.contains(n.symbol));

  MathBox _join(List<MathBox> boxes) {
    var x = 0.0;
    var up = 0.0;
    var down = 0.0;
    final ops = <MathOp>[];
    for (final box in boxes) {
      ops.addAll(box.at(x, 0));
      x += box.width;
      up = math.max(up, box.up);
      down = math.max(down, box.down);
    }
    return MathBox(x, up, down, ops);
  }

  MathBox _fraction(MathFraction f, double size, int depth) {
    final inner = size * (depth == 0 ? 0.92 : 0.8);
    final top = _node(f.top, inner, depth + 1);
    final bottom = _node(f.bottom, inner, depth + 1);
    final pad = size * 0.12;
    final width = math.max(top.width, bottom.width) + pad * 2;
    final axis = size * _axis;
    final gap = size * 0.15;
    final topY = axis + gap + top.down;
    final bottomY = axis - gap - bottom.up;
    final side = size * 0.06;
    return MathBox(width + side * 2, topY + top.up, bottom.down - bottomY, [
      ...top.at(side + (width - top.width) / 2, topY),
      ...bottom.at(side + (width - bottom.width) / 2, bottomY),
      MathStroke([(side, axis), (side + width, axis)], size * _rule),
    ]);
  }

  MathBox _root(MathRoot r, double size, int depth) {
    final body = _node(r.body, size, depth);
    final gap = size * 0.14;
    final top = math.max(body.up, size * 0.6) + gap;
    final bottom = math.max(body.down, size * 0.04);
    final index = r.index == null
        ? null
        : _node(r.index!, size * 0.58, depth + 2);
    final hook = size * 0.5;
    final lead = math.max(0.0, (index?.width ?? 0) - hook * 0.45);
    final height = top + bottom;
    final x = lead;
    return MathBox(
      x + hook + body.width + size * 0.12,
      math.max(
        top + size * 0.06,
        index == null ? 0 : -bottom + height * 0.55 + index.height,
      ),
      bottom + size * 0.04,
      [
        MathStroke([
          (x + hook * 0.06, -bottom + height * 0.42),
          (x + hook * 0.26, -bottom + height * 0.5),
          (x + hook * 0.52, -bottom),
          (x + hook * 0.9, top),
          (x + hook + body.width + size * 0.08, top),
        ], size * _rule),
        ...body.at(x + hook, 0),
        if (index != null)
          ...index.at(
            math.max(0, x + hook * 0.4 - index.width),
            -bottom + height * 0.55 + index.down,
          ),
      ],
    );
  }

  MathBox _script(MathScript s, double size, int depth) {
    final emptyBase = s.base is MathRow && (s.base as MathRow).isEmpty;
    final base = emptyBase && !showSlots
        ? MathBox(0, size * 0.7, 0, const [])
        : _node(s.base, size, depth);
    final small = size * (depth > 1 ? 0.8 : 0.68);
    final sup = s.sup == null ? null : _node(s.sup!, small, depth + 2);
    final sub = s.sub == null ? null : _node(s.sub!, small, depth + 2);
    var supY = math.max(size * 0.38, base.up - size * 0.32);
    if (sup != null) supY = math.max(supY, sup.down + size * 0.24);
    var subY = -math.max(size * 0.16, base.down - size * 0.06);
    if (sub != null && sup != null) {
      final overlap = (subY + sub.up) - (supY - sup.down) + size * 0.08;
      if (overlap > 0) subY -= overlap;
    }
    final x = base.width + size * 0.03;
    return MathBox(
      x + math.max(sup?.width ?? 0, sub?.width ?? 0) + size * 0.04,
      math.max(base.up, sup == null ? 0 : supY + sup.up),
      math.max(base.down, sub == null ? 0 : sub.down - subY),
      [
        ...base.ops,
        if (sup != null) ...sup.at(x, supY),
        if (sub != null) ...sub.at(x, subY),
      ],
    );
  }

  MathBox _big(MathBig b, double size, int depth) {
    final word = b.symbol == 'lim';
    final arrow = '→⇌←↔'.contains(b.symbol);
    final integral = '∫∬∮'.contains(b.symbol);
    final small = size * 0.64;
    final sup = b.sup == null ? null : _node(b.sup!, small, depth + 2);
    final sub = b.sub == null ? null : _node(b.sub!, small, depth + 2);
    if (arrow) {
      final width = math.max(
        size * 1.3,
        math.max(sup?.width ?? 0, sub?.width ?? 0) + size * 0.5,
      );
      return _limits(_arrow(b.symbol, width, size), sup, sub, size);
    }
    final big = size * (word ? 1 : 1.45);
    final advance = measure.symbols(b.symbol, big);
    // مركز الرمز على محور المعادلة.
    final y = word ? 0.0 : size * _axis - big * _axis;
    final symbol = MathBox(
      advance,
      y + big * (word ? 0.72 : 0.78),
      word ? 0 : big * 0.26 - y,
      [MathText(b.symbol, 0, y, big)],
    );
    if (!integral) return _limits(symbol, sup, sub, size);
    final x = symbol.width + size * 0.04;
    final supY = symbol.up - size * 0.3;
    final subY = -symbol.down + size * 0.04;
    return MathBox(
      x + math.max(sup?.width ?? 0, sub?.width ?? 0) + size * 0.1,
      math.max(symbol.up, sup == null ? 0 : supY + sup.up),
      math.max(symbol.down, sub == null ? 0 : sub.down - subY),
      [
        ...symbol.ops,
        if (sup != null) ...sup.at(x, supY),
        if (sub != null) ...sub.at(x - size * 0.12, subY),
      ],
    );
  }

  MathBox _limits(MathBox core, MathBox? sup, MathBox? sub, double size) {
    final width = [
      core.width,
      sup?.width ?? 0,
      sub?.width ?? 0,
    ].reduce(math.max);
    final gap = size * 0.12;
    final supY = core.up + gap + (sup?.down ?? 0);
    final subY = -core.down - gap - (sub?.up ?? 0);
    return MathBox(
      width + size * 0.1,
      sup == null ? core.up : supY + sup.up,
      sub == null ? core.down : sub.down - subY,
      [
        ...core.at((width - core.width) / 2, 0),
        if (sup != null) ...sup.at((width - sup.width) / 2, supY),
        if (sub != null) ...sub.at((width - sub.width) / 2, subY),
      ],
    );
  }

  /// سهم يتمدد ليتسع لما فوقه، مثل شروط التفاعل.
  MathBox _arrow(String symbol, double width, double size) {
    final y = size * _axis;
    final t = size * _rule;
    final h = size * 0.13;
    List<MathOp> line(double y, {required bool right, bool half = false}) {
      final tip = right ? width : 0.0;
      final back = right ? width - h * 1.4 : h * 1.4;
      return [
        MathStroke([(0, y), (width, y)], t),
        MathStroke(
          half
              ? [(back, right ? y + h : y - h), (tip, y)]
              : [(back, y + h), (tip, y), (back, y - h)],
          t,
        ),
      ];
    }

    return MathBox(width, y + h * 2, 0, switch (symbol) {
      '⇌' => [
        ...line(y + size * 0.07, right: true, half: true),
        ...line(y - size * 0.07, right: false, half: true),
      ],
      '←' => line(y, right: false),
      '↔' => [...line(y, right: true), ...line(y, right: false)],
      _ => line(y, right: true),
    });
  }

  MathBox _fence(String open, MathBox body, String close, double size) {
    final axis = size * _axis;
    // نصف الارتفاع حول المحور، ليبقى القوس متمركزاً.
    final half = math.max(body.up - axis, body.down + axis);
    final tall = half > size * 0.62;
    if (!tall && open != '{') {
      return _join([
        if (open.isNotEmpty) _symbol(open, size),
        body,
        if (close.isNotEmpty) _symbol(close, size),
      ]);
    }
    final reach = half + size * 0.08;
    final left = _side(open, axis, reach, size, true);
    final right = _side(close, axis, reach, size, false);
    final joined = _join([left, body, right]);
    return MathBox(
      joined.width,
      math.max(joined.up, axis + reach),
      math.max(joined.down, reach - axis),
      joined.ops,
    );
  }

  /// قوس طويل مرسوم بخط، فيبقى سمكه ثابتاً مهما طال.
  MathBox _side(String c, double axis, double reach, double size, bool left) {
    if (c.isEmpty) return MathBox.empty;
    final top = axis + reach;
    final bottom = axis - reach;
    final w = size * 0.3;
    final t = size * _rule;
    double flip(double x) => left ? x : w - x;
    final points = <(double, double)>[];
    switch (c) {
      case '|':
        points.addAll([(w / 2, top), (w / 2, bottom)]);
      case '[' || ']':
        points.addAll([
          (flip(w * 0.85), top),
          (flip(w * 0.3), top),
          (flip(w * 0.3), bottom),
          (flip(w * 0.85), bottom),
        ]);
      case '{':
        for (var i = 0; i <= 32; i++) {
          final v = i / 32; // من الأعلى إلى الأسفل
          final half = v <= 0.5 ? v * 2 : (1 - v) * 2;
          // انحناءة عند الطرف وأخرى عند الوسط.
          final edge = math.pow(1 - math.min(1, half * 5), 2).toDouble();
          final centre = math.pow(math.max(0, half * 5 - 4), 2).toDouble();
          final x = 0.5 + 0.45 * edge - 0.45 * centre;
          points.add((w * x, top - v * (top - bottom)));
        }
      default:
        for (var i = 0; i <= 24; i++) {
          final v = i / 24 * 2 - 1;
          points.add((flip(w * (0.18 + 0.7 * v * v)), axis - v * reach));
        }
    }
    return MathBox(w, top, -bottom, [MathStroke(points, t)]);
  }

  MathBox _accent(MathAccent a, double size, int depth) {
    final body = _node(a.body, size, depth);
    final y = body.up + size * 0.12;
    final t = size * _rule * 0.9;
    final h = size * 0.09;
    final w = math.max(body.width, size * 0.4);
    final left = (body.width - w) / 2;
    final right = left + w;
    return MathBox(body.width, y + size * 0.14, body.down, [
      ...body.ops,
      if (a.mark == MathMark.hat)
        MathStroke([
          (left + w * 0.2, y),
          (left + w / 2, y + h * 1.6),
          (right - w * 0.2, y),
        ], t)
      else
        MathStroke([(left, y), (right, y)], t),
      if (a.mark == MathMark.vector)
        MathStroke([
          (right - h * 1.5, y + h),
          (right, y),
          (right - h * 1.5, y - h),
        ], t),
    ]);
  }

  MathBox _table(MathTable table, double size, int depth) {
    final cells = [
      for (final row in table.rows)
        [for (final cell in row) _node(cell, size * 0.95, depth + 1)],
    ];
    final columns = cells.map((r) => r.length).reduce(math.max);
    final widths = [
      for (var c = 0; c < columns; c++)
        cells.map((r) => c < r.length ? r[c].width : 0.0).reduce(math.max),
    ];
    final gapX = size * 0.6;
    final gapY = size * 0.28;
    final ups = [
      for (final r in cells)
        r.map((b) => math.max(b.up, size * 0.6)).reduce(math.max),
    ];
    final downs = [
      for (final r in cells)
        r.map((b) => math.max(b.down, size * 0.12)).reduce(math.max),
    ];
    final total =
        ups.fold(0.0, (a, b) => a + b) +
        downs.fold(0.0, (a, b) => a + b) +
        gapY * (cells.length - 1);
    final axis = size * _axis;
    var y = axis + total / 2;
    final ops = <MathOp>[];
    final system = table.open == '{';
    for (var r = 0; r < cells.length; r++) {
      y -= ups[r];
      var x = size * 0.1;
      for (var c = 0; c < cells[r].length; c++) {
        final box = cells[r][c];
        ops.addAll(box.at(system ? x : x + (widths[c] - box.width) / 2, y));
        x += widths[c] + gapX;
      }
      y -= downs[r] + gapY;
    }
    final width =
        widths.fold(0.0, (a, b) => a + b) + gapX * (columns - 1) + size * 0.2;
    return _fence(
      table.open,
      MathBox(width, axis + total / 2, total / 2 - axis, ops),
      table.close,
      size,
    );
  }
}
