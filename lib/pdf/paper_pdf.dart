import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:pdf/pdf.dart';

import '../models/exam.dart';
import '../models/exam_labels.dart';
import '../models/print_style.dart';
import 'pdf_fonts.dart';
import 'text_layout.dart';

class PaperPdf {
  const PaperPdf({
    required this.bytes,
    required this.pages,
    required this.fontSize,
    required this.missing,
    this.spots = const [],
  });

  /// مواضع النصوص على الصفحات، لنمط الورقة.
  final List<PaperSpot> spots;

  final Uint8List bytes;
  final int pages;

  /// الحجم المستعمل فعلاً بعد التصغير التلقائي.
  final double fontSize;

  /// رموز لا يدعمها خط الطباعة.
  final Set<String> missing;
}

/// مكان نص على الصفحة. الأبعاد نسبة من عرض الصفحة وارتفاعها.
class PaperSpot {
  const PaperSpot(this.page, this.id, this.area);

  static const String header = 'header';
  static const String footer = 'footer';
  static String title(ExamQuestion q) => '${q.id}.title';
  static String prompt(Branch b) => '${b.id}.prompt';
  static String words(Branch b) => '${b.id}.words';
  static String option(Question item, int i) => '${item.id}.option$i';

  final int page;

  /// معرّف الفقرة نفسها، أو ما تعطيه الدوال أعلاه.
  final String id;
  final Rect area;
}

/// يخرج الورقة بصيغة PDF بحجم A4.
///
/// [draft] للشاشة لا للطباعة: يُظهر الأماكن الفارغة بنص رمادي ليُكتب فيها.
Future<PaperPdf> buildPaperPdf(
  ExamDraft paper,
  PdfFontFiles files, {
  bool draft = false,
}) async {
  final document = PdfDocument();
  final fonts = files.attach(document);
  final (size, pages) = _fit(paper, fonts, draft: draft);
  PdfInfo(document, title: paper.displayTitle, creator: 'ورقتي');
  final spots = <PaperSpot>[];
  for (var i = 0; i < pages.length; i++) {
    final page = PdfPage(document, pageFormat: PdfPageFormat.a4);
    final canvas = page.getGraphics();
    var top = PdfPageFormat.a4.height - _margin;
    for (final band in pages[i]) {
      band.paint?.call(canvas, top);
      for (final (id, left, width) in band.spots) {
        const sheet = PdfPageFormat.a4;
        final area = Rect.fromLTWH(
          left / sheet.width,
          1 - top / sheet.height,
          width / sheet.width,
          band.height / sheet.height,
        );
        // أسطر النص الواحد مكان واحد.
        final at = spots.lastIndexWhere((s) => s.id == id);
        if (at >= 0 && spots[at].page == i) {
          spots[at] = PaperSpot(i, id, spots[at].area.expandToInclude(area));
        } else {
          spots.add(PaperSpot(i, id, area));
        }
      }
      top -= band.height;
    }
    if (paper.style.border) {
      const inset = _margin - 12;
      canvas
        ..setStrokeColor(PdfColors.black)
        ..setLineWidth(1.2)
        ..drawRect(
          inset,
          inset,
          PdfPageFormat.a4.width - inset * 2,
          PdfPageFormat.a4.height - inset * 2,
        )
        ..strokePath();
    }
    if (pages.length > 1 && paper.style.pageNumbers) {
      final text = TextLayout(
        fonts,
        rtl: false,
      ).line('${i + 1} / ${pages.length}', const TextSpec(9));
      canvas.setFillColor(PdfColors.black);
      text.draw(
        canvas,
        (PdfPageFormat.a4.width - text.width) / 2,
        // تحت الإطار إن وُجد.
        paper.style.border ? 10 : _margin - 16,
      );
    }
  }
  return PaperPdf(
    bytes: await document.save(),
    pages: pages.length,
    fontSize: size,
    spots: spots,
    missing: {for (final rune in fonts.missing) String.fromCharCode(rune)},
  );
}

const double _margin = 34;

/// أكبر خط يعطي أقل عدد صفحات، بين حجم المدرس والحد الأدنى.
///
/// إن لم تتسع الورقة في صفحة حتى بأصغر خط، فلا فائدة من تصغير لا يوفّر صفحة.
(double, List<List<_Band>>) _fit(
  ExamDraft paper,
  PdfFonts fonts, {
  required bool draft,
}) {
  List<List<_Band>> at(double size) =>
      _paginate(_PaperBuilder(paper, fonts, size, draft: draft).build());
  final wanted = at(paper.fontSize);
  if (!paper.onePage || wanted.length == 1) return (paper.fontSize, wanted);
  final least = math.min(paper.style.minFontSize, paper.fontSize);
  final target = at(least).length;
  for (var size = paper.fontSize; size > least; size -= 0.5) {
    final pages = at(size);
    if (pages.length <= target) return (size, pages);
  }
  return (least, at(least));
}

/// شريط أفقي لا ينقسم بين صفحتين.
class _Band {
  _Band(this.height, [this.paint, this.spots = const []]);

  /// النصوص القابلة للتعديل فيه: المعرّف والبداية من اليسار والعرض.
  final List<(String, double, double)> spots;

  final double height;
  final void Function(PdfGraphics canvas, double top)? paint;
}

List<List<_Band>> _paginate(List<List<_Band>> groups) {
  const available = 841.8897637795276 - _margin * 2;
  final pages = <List<_Band>>[[]];
  var used = 0.0;
  void next() {
    pages.add([]);
    used = 0;
  }

  for (final group in groups) {
    final height = group.fold(0.0, (sum, b) => sum + b.height);
    // المجموعة تبقى معاً ما لم تكن أطول من ثلثي الصفحة.
    if (used > 0 &&
        used + height > available + 0.01 &&
        height < available * 2 / 3) {
      next();
    }
    for (final band in group) {
      final blank = band.paint == null;
      if (used + band.height > available + 0.01 && used > 0) {
        if (blank) continue;
        next();
      }
      if (blank && used == 0) continue;
      pages.last.add(band);
      used += band.height;
    }
  }
  if (pages.length > 1 && pages.last.isEmpty) pages.removeLast();
  return pages;
}

class _PaperBuilder {
  _PaperBuilder(this.paper, PdfFonts fonts, this.size, {required this.draft})
    : labels = ExamLabels.of(paper),
      layout = TextLayout(
        fonts,
        rtl: !ExamLabels.of(paper).english,
        scale: size / paper.fontSize,
        boldAll: paper.style.boldAll,
        color: _ink(paper.style),
      );

  static PdfColor _ink(PrintStyle style) => style.color == null
      ? PdfColors.black
      : PdfColor.fromInt(0xFF000000 | style.color!);

  final bool draft;

  /// نص رمادي مكان الفارغ أثناء الكتابة. فارغ عند الطباعة.
  String _hint(String ar, String en) =>
      draft ? '[[#8A9691:${labels.english ? en : ar}]]' : '';

  static List<(String, double, double)> _whole(String? id) =>
      id == null ? const [] : [(id, _margin, _width)];

  /// يجعل الأشرطة كلها مكاناً واحداً.
  static List<_Band> _tagged(String id, List<_Band> bands) => [
    for (final b in bands) _Band(b.height, b.paint, _whole(id)),
  ];

  final ExamDraft paper;
  final ExamLabels labels;
  final TextLayout layout;
  final double size;

  late final TextSpec body = TextSpec(size);
  late final TextSpec strong = TextSpec(size, bold: true);

  static const double _width = 595.275590551181 - _margin * 2;

  bool get _rtl => !labels.english;
  PrintStyle get _style => paper.style;

  /// أرقام الترقيم والدرجات بالشكل الذي اختاره المدرس.
  String _digits(String text) {
    if (!_style.arabicDigits || labels.english) return text;
    return String.fromCharCodes([
      for (final c in text.codeUnits)
        c >= 0x30 && c <= 0x39
            ? c - 0x30 + 0x660
            : c == 0x2E
            ? 0x66B
            : c,
    ]);
  }

  /// يحوّل البعد عن بداية السطر (اليمين في العربي) إلى إحداثي أفقي.
  double _left(double start, double width) =>
      _rtl ? _margin + _width - start - width : _margin + start;

  /// [beside] سطر آخر على الصف نفسه، ليقف النصان على خط كتابة واحد.
  void _text(
    PdfGraphics canvas,
    TextLine line,
    double start,
    double top, {
    TextLine? beside,
  }) {
    final baseline = math.max(line.baseline, beside?.baseline ?? 0);
    line.draw(canvas, _left(start, line.width), top - baseline);
  }

  void _dots(PdfGraphics canvas, double start, double end, double y) {
    final a = _left(start, 0);
    final b = _left(end, 0);
    canvas
      ..setStrokeColor(PdfColors.grey700)
      ..setLineWidth(0.7)
      ..setLineDashPattern(const [1, 2.2])
      ..drawLine(math.min(a, b), y, math.max(a, b), y)
      ..strokePath()
      ..setLineDashPattern();
  }

  _Band _gap(double factor) => _Band(size * factor);

  List<List<_Band>> build() {
    final groups = <List<_Band>>[
      if (_style.basmala) _basmala(),
      if (_style.header) _tagged(PaperSpot.header, _header()),
    ];
    var number = 0;
    for (final question in paper.questions) {
      if (question.isBlank && !draft) continue;
      if (_style.separators && number > 0) groups.add([_rule()]);
      groups.addAll(_question(question, number++));
    }
    if (_style.footerText.trim().isNotEmpty) {
      groups.add([
        _gap(0.9),
        ..._tagged(PaperSpot.footer, _centered(_style.footerText, strong)),
      ]);
    }
    if (_style.signatures) groups.add(_signatures());
    return groups;
  }

  _Band _rule() => _Band(size * 0.7, (canvas, top) {
    canvas
      ..setStrokeColor(PdfColors.grey600)
      ..setLineWidth(0.6)
      ..drawLine(
        _margin,
        top - size * 0.45,
        _margin + _width,
        top - size * 0.45,
      )
      ..strokePath();
  });

  List<_Band> _centered(String text, TextSpec spec) => [
    for (final line in layout.lines(text, spec, _width))
      _Band(
        line.height,
        (canvas, top) => _text(canvas, line, (_width - line.width) / 2, top),
      ),
  ];

  List<_Band> _basmala() => _centered(
    'بسم الله الرحمن الرحيم',
    TextSpec(math.min(size + 1, 16), bold: true),
  );

  List<_Band> _signatures() {
    final teacher = layout.line(
      labels.english ? 'Subject teacher' : 'مدرّس المادة',
      strong,
    );
    final head = layout.line(
      labels.english ? 'School principal' : 'مدير المدرسة',
      strong,
    );
    TextLine? named(String name) =>
        name.trim().isEmpty ? null : layout.line(name, body);
    final name = named(paper.teacher);
    final principal = named(_style.principal);
    void centre(PdfGraphics canvas, TextLine line, double at, double top) =>
        _text(canvas, line, at - line.width / 2, top);
    const first = _width * 0.2;
    const last = _width * 0.8;
    return [
      _gap(1.4),
      _Band(strong.lineHeight, (canvas, top) {
        centre(canvas, teacher, first, top);
        centre(canvas, head, last, top);
      }),
      _Band(size * 2.4, (canvas, top) {
        if (name != null) centre(canvas, name, first, top);
        if (principal != null) centre(canvas, principal, last, top);
      }),
    ];
  }

  // ---- الترويسة ----

  List<_Band> _header() {
    final small = TextSpec(math.min(size, 13));
    final title = TextSpec(math.min(size + 3, 18), bold: true);
    String field(String ar, String en, String value) => ar.isEmpty
        ? value.trim()
        : '${labels.english ? en : ar}: ${value.trim()}';
    final total = paper.questions.fold(0.0, (s, q) => s + (q.marks ?? 0));
    const side = _width * 0.33;
    List<TextLine> column(List<(String, String, String)> rows) => [
      for (final (ar, en, value) in rows)
        if (value.trim().isNotEmpty)
          ...layout.lines(field(ar, en, value), small, side),
    ];
    final first = column([
      ('', '', _style.authority),
      ('المدرسة', 'School', paper.school),
      ('المدرّس', 'Teacher', paper.teacher),
      ('الصف', 'Class', paper.grade),
    ]);
    final last = column([
      ('المادة', 'Subject', labels.subject(paper.subject)),
      ('الزمن', 'Time', paper.duration),
      if (total > 0) ('الدرجة', 'Marks', _digits(formatNumber(total))),
    ]);
    final middle = layout.lines(
      paper.heading.trim().isEmpty ? labels.kind(paper.kind) : paper.heading,
      title,
      _width * 0.32,
    );
    double height(List<TextLine> lines) =>
        lines.fold(0, (sum, l) => sum + l.height);
    final tallest = [first, middle, last].map(height).reduce(math.max);
    final lastWidth = last.fold(0.0, (w, l) => math.max(w, l.width));

    void stack(
      PdfGraphics canvas,
      List<TextLine> lines,
      double top,
      double Function(TextLine) start,
    ) {
      var y = top;
      for (final line in lines) {
        _text(canvas, line, start(line), y);
        y -= line.height;
      }
    }

    final names = [
      layout.line(labels.english ? 'Name:' : 'الاسم:', small),
      layout.line(labels.english ? 'Section:' : 'الشعبة:', small),
      layout.line(labels.english ? 'Date:' : 'التاريخ:', small),
    ];
    return [
      _Band(tallest, (canvas, top) {
        stack(canvas, first, top, (_) => 0);
        stack(
          canvas,
          middle,
          top - (tallest - height(middle)) / 2,
          (l) => (_width - l.width) / 2,
        );
        stack(canvas, last, top, (_) => _width - lastWidth);
      }),
      if (_style.studentLine)
        _Band(small.lineHeight * 1.25, (canvas, top) {
          const starts = [0.0, _width * 0.54, _width * 0.76, _width + 10];
          for (var i = 0; i < 3; i++) {
            _text(canvas, names[i], starts[i], top - small.size * 0.3);
            _dots(
              canvas,
              starts[i] + names[i].width + 4,
              starts[i + 1] - 10,
              top - small.size * 0.3 - names[i].baseline - 1.5,
            );
          }
        }),
      _Band(size * 0.9, (canvas, top) {
        canvas
          ..setStrokeColor(PdfColors.black)
          ..setLineWidth(1.4)
          ..drawLine(_margin, top - 5, _margin + _width, top - 5)
          ..strokePath();
      }),
    ];
  }

  // ---- الأسئلة ----

  List<List<_Band>> _question(ExamQuestion question, int number) {
    final branches = question.branches
        .where((b) => draft || !b.isBlank)
        .toList();
    final single = branches.length <= 1 ? branches.firstOrNull : null;
    var title = question.title.trim();
    var titleId = PaperSpot.title(question);
    Question? usedItem;
    var usedPrompt = false;
    // الفروع الفارغة لا تُطبع، فلا تغيّر شكل السؤال الحر.
    final free = branches.every((b) => b.type == BranchType.free);
    if (free && (title.isEmpty || question.isFree)) {
      // السؤال الحر: نصه الأول هو العنوان ولا يتكرر تحته.
      final items = single?.items ?? const <Question>[];
      usedItem =
          items.where((q) => q.text.trim().isNotEmpty).firstOrNull ??
          (draft ? items.firstOrNull : null);
      if (usedItem != null) {
        title = usedItem.text.trim();
        titleId = usedItem.id;
        if (title.isEmpty) title = _hint('اكتب السؤال هنا', 'Write here');
      } else {
        title = '';
      }
    } else if (title.isEmpty && single != null) {
      title = _prompt(single);
      titleId = PaperSpot.prompt(single);
      usedPrompt = true;
    }

    final groups = <List<_Band>>[];
    for (var i = 0; i < branches.length; i++) {
      groups.addAll(
        _branch(
          branches[i],
          letter: single == null ? labels.letter(i) : null,
          skipItem: usedItem,
          showPrompt: !usedPrompt,
        ),
      );
    }
    final bar = [
      _gap(0.35),
      ..._tagged(titleId, _titleBar(title, question.marks, number)),
      _gap(0.3),
    ];
    // العنوان لا يبقى وحيداً في آخر الصفحة.
    if (groups.isEmpty) return [bar];
    groups.first.insertAll(0, bar);
    return groups;
  }

  List<_Band> _titleBar(String title, double? marks, int number) {
    const pad = 8.0;
    final label = layout.line(
      '${_digits(labels.printedQuestion(number, _style.numbering))}: ',
      strong,
    );
    final labelWidth = label.width + size * 0.35;
    final end = marks == null
        ? null
        : layout.line(_digits('(${labels.marks(marks)})'), strong);
    final room =
        _width - pad * 2 - labelWidth - (end == null ? 0 : end.width + 10);
    final lines = title.isEmpty
        ? <TextLine>[]
        : layout.lines(title, strong, room);
    final count = math.max(1, lines.length);
    double row(int i) => i < lines.length
        ? math.max(strong.lineHeight, lines[i].height)
        : strong.lineHeight;
    return [
      for (var i = 0; i < count; i++)
        _Band(row(i), (canvas, top) {
          if (_style.shadedTitles) {
            canvas
              ..setFillColor(const PdfColor(0.93, 0.93, 0.94))
              ..drawRect(
                _margin,
                top - row(i),
                _width,
                row(i) + (i > 0 ? 0.3 : 0),
              )
              ..fillPath();
          }
          if (i == 0) {
            _text(canvas, label, pad, top, beside: lines.firstOrNull);
            if (end != null) {
              _text(
                canvas,
                end,
                _width - pad - end.width,
                top,
                beside: lines.firstOrNull,
              );
            }
          }
          if (i < lines.length) {
            _text(canvas, lines[i], pad + labelWidth, top);
          }
        }),
    ];
  }

  /// كتابة «-» وحدها في الصيغة تخفيها.
  String _prompt(Branch branch) {
    final own = branch.prompt.trim();
    if (own == '-') return '';
    return own.isEmpty ? labels.defaultPrompt(branch.type) : own;
  }

  List<List<_Band>> _branch(
    Branch branch, {
    required String? letter,
    required Question? skipItem,
    required bool showPrompt,
  }) {
    final groups = <List<_Band>>[];
    final head = <_Band>[];
    final free = branch.type == BranchType.free;
    final prompt = showPrompt ? _prompt(branch) : '';
    // الفرع الحر المرقّم: الحرف يسبق نصه الأول مباشرة.
    final letterOnItem = letter != null && prompt.isEmpty;
    if (!letterOnItem && (prompt.isNotEmpty || letter != null)) {
      head.addAll(
        _paragraph(
          prompt,
          strong,
          marker: letter == null ? null : '$letter)',
          end: branch.marks == null || letter == null
              ? null
              : _digits('(${labels.marks(branch.marks!)})'),
          spot: PaperSpot.prompt(branch),
        ),
      );
    }
    if (branch.type == BranchType.fillBlank &&
        branch.givenWords.trim().isNotEmpty) {
      final words = layout.lines(
        '( ${branch.givenWords.trim()} )',
        strong,
        _width - 20,
      );
      for (final line in words) {
        head.add(
          _Band(
            line.height,
            (canvas, top) =>
                _text(canvas, line, (_width - line.width) / 2, top),
            _whole(PaperSpot.words(branch)),
          ),
        );
      }
    }

    if (branch.type == BranchType.poem) {
      groups.addAll(_poem(branch));
      if (groups.isEmpty) return head.isEmpty ? [] : [head];
      groups.first.insertAll(0, head);
      return groups;
    }

    var number = 0;
    for (final item in branch.items) {
      final written = item.text.trim();
      final text = written.isEmpty
          ? _hint('اكتب الفقرة هنا', 'Write here')
          : written;
      final options = branch.type == BranchType.choice
          ? [
              for (var i = 0; i < branch.optionCount; i++)
                if (i < item.options.length && item.options[i].trim() != '')
                  (item.options[i].trim(), PaperSpot.option(item, i))
                else if (draft)
                  (_hint('خيار', 'option'), PaperSpot.option(item, i)),
            ]
          : <(String, String)>[];
      final bands = <_Band>[];
      if (identical(item, skipItem)) {
        // طُبع نصه في عنوان السؤال.
      } else if (text.isEmpty && options.isEmpty) {
        continue;
      } else {
        final firstWithLetter = letterOnItem && number == 0;
        bands.addAll(
          _paragraph(
            text,
            body,
            marker: firstWithLetter && free
                ? '$letter)'
                : free
                ? null
                : _digits('${++number}-'),
            hang: free && letter != null,
            end: firstWithLetter && branch.marks != null
                ? _digits('(${labels.marks(branch.marks!)})')
                : branch.type == BranchType.trueFalse
                ? '(          )'
                : null,
            spot: item.id,
          ),
        );
        if (free) number++;
        bands.addAll(_options(options));
      }
      if (branch.type != BranchType.choice &&
          branch.type != BranchType.trueFalse) {
        for (var i = 0; i < branch.answerLines; i++) {
          bands.add(
            _Band(
              size * 1.9,
              (canvas, top) => _dots(canvas, 4, _width - 4, top - size * 1.6),
            ),
          );
        }
      }
      if (bands.isEmpty) continue;
      bands.add(_gap(0.22));
      groups.add(bands);
    }
    if (groups.isEmpty) return head.isEmpty ? [] : [head];
    groups.first.insertAll(0, head);
    return groups;
  }

  /// الأبيات: الصدر في عمود والعجز في عمود مقابل. العمودان بعرض أطول شطر،
  /// فتصطف الأبيات تحت بعضها في وسط الورقة.
  List<List<_Band>> _poem(Branch branch) {
    const gap = 26.0;
    const room = (_width - gap) / 2;
    final verses = <(String, String, List<TextLine>, List<TextLine>)>[];
    for (final item in branch.items) {
      final first = item.text.trim();
      final second = (item.options.firstOrNull ?? '').trim();
      if (first.isEmpty && second.isEmpty && !draft) continue;
      verses.add((
        item.id,
        PaperSpot.option(item, 0),
        layout.lines(
          first.isEmpty ? _hint('الصدر', 'First half') : first,
          body,
          room,
        ),
        layout.lines(
          second.isEmpty ? _hint('العجز', 'Second half') : second,
          body,
          room,
        ),
      ));
    }
    final column = verses
        .expand((v) => [...v.$3, ...v.$4])
        .fold(size * 8, (w, l) => math.max(w, l.width));
    final start = (_width - column * 2 - gap) / 2;
    final other = start + column + gap;
    return [
      for (final (id, secondId, first, second) in verses)
        [
          for (var i = 0; i < math.max(first.length, second.length); i++)
            _Band(
              math.max(
                i < first.length ? first[i].height : 0,
                i < second.length ? second[i].height : 0,
              ),
              (canvas, top) {
                final a = i < first.length ? first[i] : null;
                final b = i < second.length ? second[i] : null;
                if (a != null) _text(canvas, a, start, top, beside: b);
                if (b != null) _text(canvas, b, other, top, beside: a);
              },
              [
                (id, _left(start, column), column),
                (secondId, _left(other, column), column),
              ],
            ),
          _gap(0.25),
        ],
      if (branch.answerLines > 0)
        [
          for (var i = 0; i < branch.answerLines; i++)
            _Band(
              size * 1.9,
              (canvas, top) => _dots(canvas, 4, _width - 4, top - size * 1.6),
            ),
        ],
    ];
  }

  late final double _hang = size * 1.75;

  /// فقرة بعلامة في أولها (رقم أو حرف)، ونص في آخر سطرها الأول.
  List<_Band> _paragraph(
    String text,
    TextSpec spec, {
    String? marker,
    String? end,
    bool hang = false,
    String? spot,
  }) {
    final mark = marker == null
        ? null
        : layout.line(marker, TextSpec(spec.size, bold: true));
    final start = mark != null || hang
        ? math.max(_hang, (mark?.width ?? 0) + 4 + size * 0.4)
        : 4.0;
    final tail = end == null ? null : layout.line(end, spec);
    final lines = layout.lines(
      text,
      spec,
      _width - start - (tail == null ? 0 : tail.width + 10),
    );
    return [
      for (var i = 0; i < lines.length; i++)
        _Band(lines[i].height, (canvas, top) {
          if (i == 0 && mark != null) {
            _text(canvas, mark, 4, top, beside: lines[i]);
          }
          if (i == 0 && tail != null) {
            _text(canvas, tail, _width - tail.width, top, beside: lines[i]);
          }
          _text(canvas, lines[i], start, top);
        }, _whole(spot)),
    ];
  }

  TextLine _tallest(Iterable<TextLine> lines) =>
      lines.reduce((a, b) => a.height >= b.height ? a : b);

  /// الخيارات في سطر واحد إن اتسعت، وإلا في عمودين، وإلا تحت بعضها.
  List<_Band> _options(List<(String, String)> options) {
    if (options.isEmpty) return const [];
    final whole = [
      for (var i = 0; i < options.length; i++)
        layout.line('${labels.letter(i)}) ${options[i].$1}', body),
    ];
    final room = _width - _hang;
    final widest = whole.fold(0.0, (w, l) => math.max(w, l.width));
    final columns = [options.length, 2, 1].firstWhere(
      (n) => n <= options.length && widest + 12 <= room / n,
      orElse: () => 1,
    );
    if (columns > 1) {
      return [
        for (var i = 0; i < whole.length; i += columns)
          _Band(
            _tallest(whole.skip(i).take(columns)).height,
            (canvas, top) {
              final tallest = _tallest(whole.skip(i).take(columns));
              for (var c = 0; c < columns && i + c < whole.length; c++) {
                _text(
                  canvas,
                  whole[i + c],
                  _hang + c * room / columns,
                  top,
                  beside: tallest,
                );
              }
            },
            [
              for (var c = 0; c < columns && i + c < whole.length; c++)
                (
                  options[i + c].$2,
                  _left(_hang + c * room / columns, room / columns),
                  room / columns,
                ),
            ],
          ),
      ];
    }
    final bands = <_Band>[];
    for (var i = 0; i < options.length; i++) {
      final letter = layout.line('${labels.letter(i)})', body);
      final start = _hang + size * 1.5;
      final lines = layout.lines(options[i].$1, body, _width - start);
      for (var n = 0; n < lines.length; n++) {
        bands.add(
          _Band(lines[n].height, (canvas, top) {
            if (n == 0) _text(canvas, letter, _hang, top, beside: lines[n]);
            _text(canvas, lines[n], start, top);
          }, _whole(options[i].$2)),
        );
      }
    }
    return bands;
  }
}
