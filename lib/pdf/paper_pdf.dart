import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:pdf/pdf.dart';

import '../images/paper_images.dart';
import '../models/exam.dart';
import '../models/exam_labels.dart';
import '../models/mark_scheme.dart';
import '../models/print_style.dart';
import '../models/subject.dart';
import 'pdf_fonts.dart';
import 'text_layout.dart';

class PaperPdf {
  const PaperPdf({
    required this.bytes,
    required this.pages,
    required this.fontSize,
    required this.missing,
    this.spots = const [],
    this.lostImages = 0,
  });

  /// صور في الورقة لم توجد على هذا الجهاز.
  final int lostImages;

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
  static String image(Question item) => '${item.id}$_image';
  static const String _image = '.image';
  static String table(Question item) => '${item.id}$_table';
  static const String _table = '.table';

  /// معرّف الفقرة صاحبة الجدول، أو null لغير الجداول.
  static String? itemOfTable(String id) =>
      id.endsWith(_table) ? id.substring(0, id.length - _table.length) : null;

  /// معرّف الفقرة صاحبة الصورة، أو null لغير الصور.
  static String? itemOfImage(String id) =>
      id.endsWith(_image) ? id.substring(0, id.length - _image.length) : null;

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
  final images = <String, PdfImage>{};
  final wanted = paper.imageIds;
  for (final id in wanted) {
    final bytes = await PaperImages.load(id);
    if (bytes != null) images[id] = PdfImage.jpeg(document, image: bytes);
  }
  final (size, pages) = _fit(paper, fonts, images, draft: draft);
  PdfInfo(document, title: paper.displayTitle, creator: 'ورقتي');
  final spots = <PaperSpot>[];
  for (var i = 0; i < pages.length; i++) {
    final page = PdfPage(document, pageFormat: PdfPageFormat.a4);
    final canvas = page.getGraphics();
    var top = PdfPageFormat.a4.height - _margin;
    void mark(_Band band, double top) {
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
      for (final (drop, part) in band.parts) {
        mark(part, top - drop);
      }
    }

    for (final band in pages[i]) {
      band.draw(canvas, top);
      mark(band, top);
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
    lostImages: wanted.length - images.length,
    missing: {for (final rune in fonts.missing) String.fromCharCode(rune)},
  );
}

const double _margin = 34;

/// أكبر خط يعطي أقل عدد صفحات، بين حجم المدرس والحد الأدنى.
///
/// إن لم تتسع الورقة في صفحة حتى بأصغر خط، فلا فائدة من تصغير لا يوفّر صفحة.
(double, List<List<_Band>>) _fit(
  ExamDraft paper,
  PdfFonts fonts,
  Map<String, PdfImage> images, {
  required bool draft,
}) {
  List<List<_Band>> at(double size) => _paginate(
    _PaperBuilder(paper, fonts, images, size, draft: draft).build(),
  );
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
  _Band(
    this.height, [
    this.paint,
    this.spots = const [],
    this.parts = const [],
  ]);

  /// أشرطة داخله، مع بعد كل منها عن أعلاه: نص بجانب صورة.
  final List<(double, _Band)> parts;

  bool get isBlank => paint == null && parts.isEmpty;

  void draw(PdfGraphics canvas, double top) {
    paint?.call(canvas, top);
    for (final (drop, part) in parts) {
      part.draw(canvas, top - drop);
    }
  }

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
      final blank = band.isBlank;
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
  _PaperBuilder(
    this.paper,
    PdfFonts fonts,
    this.images,
    this.size, {
    required this.draft,
  }) : labels = ExamLabels.of(paper),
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

  /// تخطيط الترويسة أو التذييل بخطه ولونه، وما لم يُحدد فمن خط الأسئلة.
  TextLayout _zone(ZoneFont zone) => TextLayout(
    layout.fonts,
    rtl: _rtl,
    scale: layout.scale,
    font: zone.font,
    color: zone.color == null
        ? layout.color
        : PdfColor.fromInt(0xFF000000 | zone.color!),
  );

  late final TextLayout _headerLayout = _zone(_style.headerFont);
  late final TextLayout _footerLayout = _zone(_style.footerFont);
  late final double _footerSize = _style.footerFont.size ?? size;
  late final TextSpec _footerStrong = TextSpec(
    _footerSize,
    bold: _style.footerFont.bold ?? true,
  );

  final Map<String, PdfImage> images;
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
  late final MarkScheme _marks = MarkScheme(paper, all: draft);
  final ExamLabels labels;
  final TextLayout layout;
  final double size;

  late final TextSpec body = TextSpec(size, tight: _slash && !_rtl);
  late final TextSpec strong = body.weight(bold: true);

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
    final footer = [
      if (_style.footerText.trim().isNotEmpty)
        ..._centered(_style.footerText, _footerStrong, _footerLayout),
      // التواقيع فيها اسم المدرس، فلا يُكرر.
      if (!_style.signatures) ..._teacher(),
    ];
    if (footer.isNotEmpty) {
      groups.add([_gap(0.9), ..._tagged(PaperSpot.footer, footer)]);
    }
    if (_style.signatures) {
      groups.add(_tagged(PaperSpot.footer, _signatures()));
    }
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

  List<_Band> _centered(String text, TextSpec spec, TextLayout zone) => [
    for (final line in zone.lines(text, spec, _width))
      _Band(
        line.height,
        (canvas, top) => _text(canvas, line, (_width - line.width) / 2, top),
      ),
  ];

  List<_Band> _basmala() => _centered(
    'بسم الله الرحمن الرحيم',
    TextSpec(
      _style.headerFont.size == null
          ? math.min(size + 1, 16)
          : _style.headerFont.size! + 1,
      bold: true,
    ),
    _headerLayout,
  );

  /// «مدرّس المادة: الاسم» في نهاية السطر (يسار الورقة العربية).
  List<_Band> _teacher() {
    final name = paper.teacher.trim();
    if (name.isEmpty) return const [];
    final label = labels.english ? 'Subject teacher' : 'مدرّس المادة';
    return [
      for (final line in _footerLayout.lines(
        '$label: $name',
        _footerStrong,
        _width,
      ))
        _Band(
          line.height,
          (canvas, top) => _text(canvas, line, _width - line.width, top),
        ),
    ];
  }

  List<_Band> _signatures() {
    final names = TextSpec(
      _footerSize,
      bold: _style.footerFont.bold ?? _style.boldAll,
    );
    final teacher = _footerLayout.line(
      labels.english ? 'Subject teacher' : 'مدرّس المادة',
      _footerStrong,
    );
    final head = _footerLayout.line(
      labels.english ? 'School principal' : 'مدير المدرسة',
      _footerStrong,
    );
    TextLine? named(String name) =>
        name.trim().isEmpty ? null : _footerLayout.line(name, names);
    final name = named(paper.teacher);
    final principal = named(_style.principal);
    void centre(PdfGraphics canvas, TextLine line, double at, double top) =>
        _text(canvas, line, at - line.width / 2, top);
    const first = _width * 0.2;
    const last = _width * 0.8;
    return [
      _gap(1.4),
      _Band(_footerStrong.lineHeight, (canvas, top) {
        centre(canvas, teacher, first, top);
        centre(canvas, head, last, top);
      }),
      _Band(_footerSize * 2.4, (canvas, top) {
        if (name != null) centre(canvas, name, first, top);
        if (principal != null) centre(canvas, principal, last, top);
      }),
    ];
  }

  // ---- الترويسة ----

  List<_Band> _header() {
    final own = _style.headerFont.size;
    final small = TextSpec(
      own ?? math.min(size, 13),
      bold: _style.headerFont.bold ?? _style.boldAll,
    );
    final title = TextSpec(
      own == null ? math.min(size + 3, 18) : own + 3,
      bold: true,
    );
    String field(String ar, String en, String value) => ar.isEmpty
        ? value.trim()
        : '${labels.english ? en : ar}: ${value.trim()}';
    final total = _marks.printed;
    const side = _width * 0.33;
    List<TextLine> column(List<(String, String, String)> rows) => [
      for (final (ar, en, value) in rows)
        if (value.trim().isNotEmpty)
          ..._headerLayout.lines(field(ar, en, value), small, side),
    ];
    final first = column([
      ('', '', _style.authority),
      (
        'المدرسة',
        'School',
        paper.school.trim().isEmpty
            ? _hint('اسم المدرسة', 'School name')
            : paper.school,
      ),
      ('الصف', 'Class', labels.grade(paper.grade)),
    ]);
    final last = column([
      ('المادة', 'Subject', labels.subject(paper.subject)),
      ('الزمن', 'Time', paper.duration),
      if (total > 0 && _style.scoreLook != ScoreLook.ovalsTotal)
        ('الدرجة', 'Marks', _digits(formatNumber(total))),
    ]);
    final middle = _headerLayout.lines(
      paper.heading.trim().isEmpty ? labels.kind(paper.kind) : paper.heading,
      title,
      _width * 0.32,
    );
    double height(List<TextLine> lines) =>
        lines.fold(0, (sum, l) => sum + l.height);
    if (_style.headerLook == HeaderLook.strip) {
      return _strip(small, title);
    }
    // رمز النموذج داخل مربع تحت العنوان، ليُميَّز من بعيد عند التوزيع.
    final form = paper.form.isEmpty
        ? null
        : _headerLayout.line(paper.form, TextSpec(title.size + 2, bold: true));
    final box = form == null ? 0.0 : form.height;
    final middleHeight = height(middle) + (form == null ? 0 : box + 3);
    final tallest = [
      height(first),
      middleHeight,
      height(last),
    ].reduce(math.max);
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
      _headerLayout.line(labels.english ? 'Name:' : 'الاسم:', small),
      _headerLayout.line(labels.english ? 'Section:' : 'الشعبة:', small),
      _headerLayout.line(labels.english ? 'Date:' : 'التاريخ:', small),
    ];
    final date = paper.date.trim().isEmpty
        ? null
        : _headerLayout.line(_digits(paper.date.trim()), small);
    return [
      _Band(tallest, (canvas, top) {
        stack(canvas, first, top, (_) => 0);
        final middleTop = top - (tallest - middleHeight) / 2;
        stack(canvas, middle, middleTop, (l) => (_width - l.width) / 2);
        if (form != null) {
          final boxTop = middleTop - height(middle) - 3;
          canvas
            ..setStrokeColor(PdfColors.black)
            ..setLineWidth(1.2)
            ..drawRect(_left((_width - box) / 2, box), boxTop - box, box, box)
            ..strokePath();
          _text(canvas, form, (_width - form.width) / 2, boxTop);
        }
        stack(canvas, last, top, (_) => _width - lastWidth);
      }),
      if (_style.studentLine)
        _Band(small.lineHeight * 1.25, (canvas, top) {
          const starts = [0.0, _width * 0.54, _width * 0.76, _width + 10];
          for (var i = 0; i < 3; i++) {
            _text(canvas, names[i], starts[i], top - small.size * 0.3);
            if (i == 2 && date != null) {
              _text(
                canvas,
                date,
                starts[i] + names[i].width + 4,
                top - small.size * 0.3,
                beside: names[i],
              );
              continue;
            }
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
      if (MarkScheme.neededQuestions(paper, all: draft) case final count?)
        ..._centered(
          _digits(labels.answerQuestions(count)),
          TextSpec(own ?? size, bold: true),
          _headerLayout,
        ),
    ];
  }

  PdfColor get _frame => _style.frameColor == null
      ? PdfColors.black
      : PdfColor.fromInt(0xFF000000 | _style.frameColor!);

  /// سطر واحد: الصف، والعنوان، والتاريخ، ثم مربع اسم الطالب.
  List<_Band> _strip(TextSpec small, TextSpec title) {
    final english = labels.english;
    final strongSmall = TextSpec(small.size, bold: true);
    TextLine? line(String text, [TextSpec? spec]) => text.trim().isEmpty
        ? null
        : _headerLayout.line(text, spec ?? strongSmall);
    // المادة تُذكر مع العنوان، إلا العامة والإنكليزي فاللغة تدل عليه.
    final heading = paper.heading.trim().isNotEmpty
        ? paper.heading.trim()
        : paper.subject == Subject.general ||
              english && paper.subject == Subject.english
        ? labels.kind(paper.kind)
        : '${labels.kind(paper.kind)}${english ? ', ' : '، '}'
              '${labels.subject(paper.subject)}';
    final total = _marks.printed;
    final first = [
      line(_style.authority),
      line(paper.school),
      line(labels.grade(paper.grade)),
    ].nonNulls.toList();
    final last = [
      line(
        paper.date.trim().isEmpty
            ? '${english ? 'Date' : 'التاريخ'}:    /    /        '
            : _digits(paper.date.trim()),
      ),
      if (paper.duration.trim().isNotEmpty)
        line('${english ? 'Time' : 'الزمن'}: ${paper.duration.trim()}'),
      if (total > 0 && !_ovals)
        line(
          '${english ? 'Marks' : 'الدرجة'}: ${_digits(formatNumber(total))}',
        ),
    ].nonNulls.toList();
    final middle = _headerLayout.lines(
      paper.form.isEmpty ? heading : '$heading (${paper.form})',
      title,
      _width * 0.42,
    );
    final tallest = [
      _heightOf(first),
      _heightOf(middle),
      _heightOf(last),
    ].reduce(math.max);
    final name = line(english ? 'Name:' : 'الاسم:')!;
    final other = _style.bothNames
        // باتجاه لغته، لتقع النقطتان في مكانهما.
        ? TextLayout(
            layout.fonts,
            rtl: english,
            scale: layout.scale,
            font: _style.headerFont.font,
            color: _headerLayout.color,
          ).line(english ? 'الاسم:' : 'Name:', strongSmall)
        : line(english ? 'Section:              ' : 'الشعبة:              ');
    final box = small.lineHeight * 1.2;
    return [
      _Band(tallest, (canvas, top) {
        void column(List<TextLine> lines, double Function(TextLine) start) {
          var y = top;
          for (final l in lines) {
            _text(canvas, l, start(l), y);
            y -= l.height;
          }
        }

        column(first, (_) => 3);
        column(middle, (l) => (_width - l.width) / 2);
        column(last, (l) => _width - l.width - 3);
      }),
      if (_style.studentLine)
        _Band(box + size * 0.5, (canvas, top) {
          final y = top - size * 0.2;
          canvas
            ..setStrokeColor(_frame)
            ..setLineWidth(1.6)
            ..drawRect(_margin + 2, y - box, _width - 4, box)
            ..strokePath();
          final text = y - (box - name.height) / 2;
          _text(canvas, name, 10, text, beside: other);
          if (other != null) {
            _text(canvas, other, _width - other.width - 10, text, beside: name);
          }
        })
      else
        _gap(0.5),
      if (MarkScheme.neededQuestions(paper, all: draft) case final count?)
        ..._centered(
          _digits(labels.answerQuestions(count)),
          TextSpec(small.size, bold: true),
          _headerLayout,
        ),
    ];
  }

  // ---- دوائر الدرجات ----

  bool get _slash => _style.numbering == QuestionNumbering.slash;
  bool get _ovals => _style.scoreLook != ScoreLook.text;
  late final double _ovalWidth = size * 3;
  late final double _ovalHeight = size * 4.6;

  /// ما بقي من ارتفاع دائرة السؤال الحالي، وعرض ما تأخذه من السطر.
  double _ovalLeft = 0;
  double _ovalRoom = 0;
  double get _side => _ovalLeft > 0 ? _ovalRoom : 0;

  /// ينقص ما مر بجانب الدائرة.
  List<_Band> _past(List<_Band> bands) {
    if (_ovalLeft > 0) {
      _ovalLeft -= bands.fold(0.0, (sum, b) => sum + b.height);
    }
    return bands;
  }

  /// فراغ حتى تنتهي الدائرة، قبل ما يأخذ عرض الورقة كله.
  List<_Band> _clear() {
    if (_ovalLeft <= 0) return const [];
    final rest = _ovalLeft;
    _ovalLeft = 0;
    // شريط مرسوم، فلا يُحذف مع الفراغات في أول الصفحة.
    return [_Band(rest, (_, _) {})];
  }

  /// دوائر [marks] من نهاية السطر، ترسم إلى الأسفل بجانب ما بعدها.
  _Band _ovalBand(List<double> marks) {
    _ovalRoom = marks.length * (_ovalWidth + size * 0.5) + size * 0.3;
    _ovalLeft = _ovalHeight + size * 0.3;
    return _Band(0, (canvas, top) {
      for (final (i, mark) in marks.indexed) {
        final start = _width - (i + 1) * (_ovalWidth + size * 0.5);
        final left = _left(start, _ovalWidth);
        final middle = top - _ovalHeight / 2;
        canvas
          ..setStrokeColor(_frame)
          ..setLineWidth(1.6)
          ..drawEllipse(
            left + _ovalWidth / 2,
            middle,
            _ovalWidth / 2,
            _ovalHeight / 2 - 1,
          )
          ..strokePath()
          ..setStrokeColor(PdfColors.black)
          ..setLineWidth(1)
          ..drawLine(
            left + _ovalWidth * 0.24,
            middle + size * 0.25,
            left + _ovalWidth * 0.76,
            middle + size * 0.25,
          )
          ..strokePath();
        final text = layout.line(
          _digits(formatNumber(mark)),
          TextSpec(size * 0.9),
        );
        _text(
          canvas,
          text,
          start + (_ovalWidth - text.width) / 2,
          middle - size * 0.2,
        );
      }
    });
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
    if (free && title.isEmpty) {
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
    } else if (title.isEmpty && (single != null || _slash)) {
      // «س1/ أ/ الصيغة» في سطر واحد حين يكون الترقيم بالشرطة.
      final single = branches.first;
      title = _prompt(single);
      titleId = PaperSpot.prompt(single);
      usedPrompt = true;
    }

    if (MarkScheme.needed(question, all: draft) case final count?) {
      final note = labels.answerOnly(
        count,
        branches: branches.length > 1,
        short: _slash,
      );
      title = title.isEmpty ? note : '$title ($note)';
    }

    // «اقرأ النص ثم أجب»: القطعة بلا صيغة ليست فرعاً مرقّماً.
    final parts = [
      for (final b in branches)
        if (b.type != BranchType.passage || b.prompt.trim() != '-') b,
    ];
    final alone = parts.length <= 1;
    final lettered = single == null && usedPrompt && !alone;
    // الجدول والقطعة والأعمدة بعرض الورقة، فالدائرة بجانب أول فرع غيرها.
    final mark = _marks.question(question);
    final beside = _ovals && mark != null
        ? branches.indexWhere((b) => !_wide.contains(b.type))
        : -1;
    final ovals = [
      if (beside >= 0) ...[
        mark!,
        if (number == 0 && _style.scoreLook == ScoreLook.ovalsTotal)
          _marks.printed,
      ],
    ];
    _ovalLeft = 0;
    final groups = <List<_Band>>[];
    // ما بجانب الدائرة يبقى معها في صفحة واحدة.
    List<_Band>? joined;
    for (var i = 0; i < branches.length; i++) {
      if (i == beside) {
        joined = [_ovalBand(ovals)];
        groups.add(joined);
      }
      final at = parts.indexOf(branches[i]);
      final groupsOf = _branch(
        branches[i],
        letter: alone || at < 0 || (lettered && i == 0)
            ? null
            : labels.letter(at),
        skipItem: usedItem,
        showPrompt: !usedPrompt || (single == null && i > 0),
      );
      if (joined != null) {
        var room = _ovalHeight - joined.fold(0.0, (sum, b) => sum + b.height);
        while (groupsOf.isNotEmpty && room > 0) {
          final part = groupsOf.removeAt(0);
          joined.addAll(part);
          room -= part.fold(0.0, (sum, b) => sum + b.height);
        }
      }
      groups.addAll(groupsOf);
    }
    if (_ovalLeft > 0) groups.last.addAll(_clear());
    final bar = [
      _gap(0.35),
      ..._tagged(
        titleId,
        _titleBar(
          title,
          ovals.isEmpty ? mark : null,
          number,
          letter: lettered ? labels.letter(0) : null,
        ),
      ),
      _gap(0.3),
    ];
    // العنوان لا يبقى وحيداً في آخر الصفحة.
    if (groups.isEmpty) return [bar];
    groups.first.insertAll(0, bar);
    return groups;
  }

  static const Set<BranchType> _wide = {
    BranchType.passage,
    BranchType.table,
    BranchType.matching,
    BranchType.poem,
  };

  List<_Band> _titleBar(
    String title,
    double? marks,
    int number, {
    String? letter,
  }) {
    final pad = _slash && !_style.shadedTitles ? 3.0 : 8.0;
    final label = layout.line(
      '${_digits(labels.printedQuestion(number, _style.numbering))}'
      '${_slash ? '/' : ':'}${letter == null ? '' : '$letter/'} ',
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
    final marks = _marks.branch(branch);
    final prompt = showPrompt ? _prompt(branch) : '';
    // الفرع الحر المرقّم: الحرف يسبق نصه الأول مباشرة.
    final letterOnItem = letter != null && prompt.isEmpty;
    if (!letterOnItem && (prompt.isNotEmpty || letter != null)) {
      head.addAll(
        _paragraph(
          prompt,
          strong,
          marker: letter == null ? null : _lettered(letter),
          end: marks == null || marks == 0 || letter == null || _ovals
              ? null
              : _digits('(${labels.marks(marks)})'),
          spot: PaperSpot.prompt(branch),
        ),
      );
      _past(head);
    }
    if (branch.type == BranchType.fillBlank &&
        branch.givenWords.trim().isNotEmpty) {
      final room = _width - _side;
      final words = layout.lines(
        _slash ? branch.givenWords.trim() : '( ${branch.givenWords.trim()} )',
        strong,
        room - 20,
      );
      final widest = words.fold(0.0, (w, l) => math.max(w, l.width)) + 14;
      final tall = _heightOf(words);
      if (_slash) {
        head.add(
          _Band(0, (canvas, top) {
            canvas
              ..setStrokeColor(PdfColors.black)
              ..setLineWidth(0.9)
              ..drawRect(
                _left((room - widest) / 2, widest),
                top - tall,
                widest,
                tall,
              )
              ..strokePath();
          }),
        );
      }
      for (final line in words) {
        head.add(
          _Band(
            line.height,
            (canvas, top) => _text(canvas, line, (room - line.width) / 2, top),
            _whole(PaperSpot.words(branch)),
          ),
        );
      }
      if (_slash) head.add(_gap(0.3));
      _past([for (final line in words) _Band(line.height)]);
    }

    final columns = switch (branch.type) {
      BranchType.poem => _poem(branch),
      BranchType.matching => _matching(branch),
      BranchType.table => _table(branch),
      _ => null,
    };
    if (columns != null) {
      head.addAll(_clear());
      groups.addAll(columns);
      if (groups.isEmpty) return head.isEmpty ? [] : [head];
      groups.first.insertAll(0, head);
      return groups;
    }

    // القطعة نص متصل، فلا تُرقَّم. وفي النص الحر الأول هو السؤال، وما بعده
    // نقاط مرقّمة تحته.
    final plain = branch.type == BranchType.passage;
    final stem = free && letterOnItem;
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
      var bands = <_Band>[];
      final image = _imageOf(item);
      // صورة بجانب النص تضيّق سطره.
      final side =
          image != null &&
              item.image!.place == ImagePlace.beside &&
              !identical(item, skipItem)
          ? math.min(image.$1, _width * 0.6)
          : null;
      final narrow = (side == null ? 0.0 : side + 12) + _side;
      // عرض الدائرة لهذه الفقرة كلها، وإن انتهت الدائرة في وسطها.
      final edge = _side;
      if (identical(item, skipItem)) {
        // طُبع نصه في عنوان السؤال.
      } else if (text.isEmpty && options.isEmpty) {
        if (image == null && item.table == null) continue;
      } else {
        final firstWithLetter = letterOnItem && number == 0;
        bands.addAll(
          _paragraph(
            text,
            body,
            marker: firstWithLetter && stem
                ? _lettered(letter)
                : plain
                ? null
                : _digits('${stem ? number : number + 1}${_slash ? '.' : '-'}'),
            hang: free && letter != null,
            end: firstWithLetter && marks != null && marks > 0 && !_ovals
                ? _digits('(${labels.marks(marks)})')
                : branch.type == BranchType.trueFalse
                ? '(          )'
                : null,
            spot: item.id,
            narrow: narrow,
          ),
        );
        number++;
        bands.addAll(_options(options, narrow: narrow));
      }
      if (side != null) {
        final height = side * image!.$2 / image.$1;
        final parts = <(double, _Band)>[];
        var drop = 0.0;
        for (final band in bands) {
          parts.add((drop, band));
          drop += band.height;
        }
        bands = [
          _Band(
            math.max(drop, height + 6),
            (canvas, top) => _drawImage(
              canvas,
              image.$3,
              _width - side - edge,
              top - 3,
              side,
              height,
            ),
            const [],
            [
              ...parts,
              (
                3,
                _Band(height, null, [
                  (
                    PaperSpot.image(item),
                    _left(_width - side - edge, side),
                    side,
                  ),
                ]),
              ),
            ],
          ),
        ];
      } else if (image != null) {
        _past(bands);
        final clear = _clear();
        bands
          ..addAll(clear)
          ..add(_imageBand(item, image));
      }
      if (item.table case final table?) {
        if (image == null) _past(bands);
        final clear = _clear();
        bands
          ..addAll(clear)
          ..add(_gap(0.3))
          ..addAll(
            _grid(
              table.cells,
              headerRow: table.headerRow,
              spot: (_, _) => PaperSpot.table(item),
            ).expand((row) => row),
          );
      }
      if (branch.linesOf(item) case final count when count > 0) {
        for (var i = 0; i < count; i++) {
          bands.add(
            _Band(
              _slash ? body.lineHeight : size * 1.9,
              (canvas, top) => _slash
                  ? _text(canvas, layout.line('-', strong), 4, top)
                  : _dots(canvas, 4, _width - 4 - edge, top - size * 1.6),
            ),
          );
        }
      }
      if (bands.isEmpty) continue;
      if (!_slash) bands.add(_gap(0.22));
      _past(bands);
      groups.add(bands);
    }
    if (groups.isEmpty) return head.isEmpty ? [] : [head];
    groups.first.insertAll(0, head);
    return groups;
  }

  /// عرض صورة الفقرة وارتفاعها بالنقاط. المفقودة تُعلَّم أثناء الكتابة فقط.
  (double, double, PdfImage?)? _imageOf(Question item) {
    final image = item.image;
    if (image == null) return null;
    final file = images[image.id];
    if (file == null && !draft) return null;
    var width = _width * image.width;
    var height = width * image.ratio;
    // صورة طويلة لا تأخذ الصفحة كلها.
    const tallest = 480.0;
    if (height > tallest) {
      width *= tallest / height;
      height = tallest;
    }
    return (width, height, file);
  }

  /// [start] من بداية السطر (اليمين في العربي)، و[top] أعلى الصورة.
  void _drawImage(
    PdfGraphics canvas,
    PdfImage? file,
    double start,
    double top,
    double width,
    double height,
  ) {
    final left = _left(start, width);
    if (file != null) {
      canvas.drawImage(file, left, top - height, width, height);
      return;
    }
    canvas
      ..setStrokeColor(PdfColors.grey500)
      ..setLineWidth(0.8)
      ..setLineDashPattern(const [4, 3])
      ..drawRect(left, top - height, width, height)
      ..strokePath()
      ..setLineDashPattern();
    final note = layout.line(_hint('صورة مفقودة', 'Missing image'), body);
    if (note.width < width && note.height < height) {
      _text(
        canvas,
        note,
        start + (width - note.width) / 2,
        top - (height - note.height) / 2,
      );
    }
  }

  _Band _imageBand(Question item, (double, double, PdfImage?) image) {
    final (width, height, file) = image;
    // يمين ويسار الورقة نفسها، لا بداية السطر.
    final left = switch (item.image!.place) {
      ImagePlace.right => _margin + _width - width,
      ImagePlace.left => _margin,
      _ => _margin + (_width - width) / 2,
    };
    final start = _rtl ? _margin + _width - left - width : left - _margin;
    return _Band(
      height + size * 0.7,
      (canvas, top) =>
          _drawImage(canvas, file, start, top - size * 0.35, width, height),
      [(PaperSpot.image(item), left, width)],
    );
  }

  /// أسطر [lines] تحت بعضها، تبدأ عند [start].
  void _stack(
    PdfGraphics canvas,
    List<TextLine> lines,
    double start,
    double top, {
    double? centredIn,
  }) {
    var y = top;
    for (final line in lines) {
      _text(
        canvas,
        line,
        centredIn == null ? start : start + (centredIn - line.width) / 2,
        y,
      );
      y -= line.height;
    }
  }

  static double _heightOf(List<TextLine> lines) =>
      lines.fold(0, (sum, l) => sum + l.height);

  /// عمودان: الأول مرقّم والثاني بحروف، وترتيب الثاني من [Branch.mixed].
  List<List<_Band>> _matching(Branch branch) {
    final hang = size * (_slash ? 1.6 : 1.75);
    const column = _width * 0.46;
    const other = _width - column;
    final room = column - hang - 4;
    final first = [
      for (final item in branch.items)
        if (item.text.trim().isNotEmpty || draft)
          (
            item.id,
            layout.lines(
              item.text.trim().isEmpty
                  ? _hint('العمود الأول', 'First column')
                  : item.text.trim(),
              body,
              room,
            ),
          ),
    ];
    final second = [
      for (final i in branch.mixed)
        if (branch.items[i] case final item
            when (item.options.firstOrNull ?? '').trim().isNotEmpty || draft)
          (
            PaperSpot.option(item, 0),
            layout.lines(
              (item.options.firstOrNull ?? '').trim().isEmpty
                  ? _hint('العمود الثاني', 'Second column')
                  : item.options.first.trim(),
              body,
              room,
            ),
          ),
    ];
    final rows = math.max(first.length, second.length);
    if (rows == 0) return const [];
    final heads = [
      layout.line(
        _slash && !_rtl
            ? 'List A'
            : labels.english
            ? 'Column A'
            : 'العمود الأول',
        strong,
      ),
      layout.line(
        _slash && !_rtl
            ? 'List B'
            : labels.english
            ? 'Column B'
            : 'العمود الثاني',
        strong,
      ),
    ];
    final groups = <List<_Band>>[
      for (var i = 0; i < rows; i++)
        [
          _Band(
            math.max(
                  i < first.length ? _heightOf(first[i].$2) : 0,
                  i < second.length ? _heightOf(second[i].$2) : 0,
                ) +
                size * 0.3,
            (canvas, top) {
              void side(List<TextLine> lines, String marker, double start) {
                final mark = layout.line(marker, strong);
                _text(canvas, mark, start + 4, top, beside: lines.first);
                _stack(canvas, lines, start + hang, top);
              }

              if (i < first.length) {
                side(first[i].$2, _digits('${i + 1}${_slash ? '.' : '-'}'), 0);
              }
              if (i < second.length) {
                side(second[i].$2, '${labels.letter(i)})', other);
              }
            },
            [
              if (i < first.length) (first[i].$1, _left(0, column), column),
              if (i < second.length)
                (second[i].$1, _left(other, column), column),
            ],
          ),
        ],
    ];
    groups.first.insert(
      0,
      _Band(strong.lineHeight, (canvas, top) {
        _text(canvas, heads[0], hang, top);
        _text(canvas, heads[1], other + hang, top);
      }),
    );
    groups.last.add(_gap(0.2));
    return groups;
  }

  List<List<_Band>> _table(Branch branch) {
    final columns = branch.optionCount;
    String cell(Question item, int c) => c == 0
        ? item.text.trim()
        : (item.options.elementAtOrNull(c - 1) ?? '').trim();
    final rows = [
      // الصفوف الفارغة تُطبع: الطالب يملؤها.
      for (final item in branch.items)
        [for (var c = 0; c < columns; c++) cell(item, c)],
    ];
    if (branch.items.every((q) => q.isBlank) && !draft) return const [];
    return _grid(
      rows,
      headerRow: branch.headerRow,
      spot: (r, c) => c == 0
          ? branch.items[r].id
          : PaperSpot.option(branch.items[r], c - 1),
    );
  }

  /// صفوف جدول، كل صف مجموعة لا تنقسم. عرض كل عمود بقدر أطول ما فيه،
  /// ضمن حدود معقولة. [spot] معرّف كل خانة عند اللمس.
  List<List<_Band>> _grid(
    List<List<String>> cells, {
    required bool headerRow,
    required String Function(int row, int column) spot,
  }) {
    const pad = 5.0;
    final columns = cells.first.length;
    final rows = [
      for (final row in cells) [for (final cell in row) cell.trim()],
    ];
    TextSpec spec(int row) => row == 0 && headerRow ? strong : body;
    final natural = [
      for (var c = 0; c < columns; c++)
        [
              for (var r = 0; r < rows.length; r++)
                if (rows[r][c].isNotEmpty)
                  layout
                      .lines(rows[r][c], spec(r), 10000)
                      .fold(0.0, (w, l) => math.max(w, l.width)),
            ].fold(size * 3, math.max).clamp(size * 3, _width * 0.45) +
            pad * 2,
    ];
    final total = natural.fold(0.0, (a, b) => a + b);
    final widths = [for (final w in natural) w * _width / total];
    final starts = <double>[0];
    for (final w in widths) {
      starts.add(starts.last + w);
    }
    return [
      for (var r = 0; r < rows.length; r++)
        [
          () {
            final cells = [
              for (var c = 0; c < columns; c++)
                rows[r][c].isEmpty
                    ? <TextLine>[]
                    : layout.lines(rows[r][c], spec(r), widths[c] - pad * 2),
            ];
            final height =
                cells.map(_heightOf).fold(body.lineHeight, math.max) + pad;
            return _Band(
              height,
              (canvas, top) {
                if (r == 0 && headerRow) {
                  canvas
                    ..setFillColor(const PdfColor(0.93, 0.93, 0.94))
                    ..drawRect(_margin, top - height, _width, height)
                    ..fillPath();
                }
                canvas
                  ..setStrokeColor(PdfColors.black)
                  ..setLineWidth(0.8);
                for (var c = 0; c < columns; c++) {
                  canvas.drawRect(
                    _left(starts[c], widths[c]),
                    top - height,
                    widths[c],
                    height,
                  );
                }
                canvas.strokePath();
                for (var c = 0; c < columns; c++) {
                  _stack(
                    canvas,
                    cells[c],
                    starts[c],
                    top - (height - _heightOf(cells[c])) / 2,
                    centredIn: widths[c],
                  );
                }
              },
              [
                for (var c = 0; c < columns; c++)
                  (spot(r, c), _left(starts[c], widths[c]), widths[c]),
              ],
            );
          }(),
          if (r == rows.length - 1) _gap(0.4),
        ],
    ];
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

  /// حرف الفرع: «أ)» أو «أ/».
  String _lettered(String letter) => '$letter${_slash ? '/' : ')'}';

  late final double _hang = size * (_slash ? 1.35 : 1.75);

  /// فقرة بعلامة في أولها (رقم أو حرف)، ونص في آخر سطرها الأول.
  List<_Band> _paragraph(
    String text,
    TextSpec spec, {
    String? marker,
    String? end,
    bool hang = false,
    String? spot,
    double? narrow,
  }) {
    final width = _width - (narrow ?? _side);
    final mark = marker == null
        ? null
        : layout.line(
            marker,
            // رقم الفقرة عادي في أوراق الشرطة، والحرف مع صيغته غامق.
            spec.weight(bold: spec.bold || !_slash || !marker.endsWith('.')),
          );
    final start = mark != null || hang
        ? math.max(_hang, (mark?.width ?? 0) + 4 + size * 0.4)
        : 4.0;
    final tail = end == null ? null : layout.line(end, spec);
    final lines = layout.lines(
      text,
      spec,
      width - start - (tail == null ? 0 : tail.width + 10),
    );
    return [
      for (var i = 0; i < lines.length; i++)
        _Band(lines[i].height, (canvas, top) {
          if (i == 0 && mark != null) {
            _text(canvas, mark, 4, top, beside: lines[i]);
          }
          if (i == 0 && tail != null) {
            _text(canvas, tail, width - tail.width, top, beside: lines[i]);
          }
          _text(canvas, lines[i], start, top);
        }, spot == null ? const [] : [(spot, _left(0, width), width)]),
    ];
  }

  TextLine _tallest(Iterable<TextLine> lines) =>
      lines.reduce((a, b) => a.height >= b.height ? a : b);

  /// الخيارات في سطر واحد إن اتسعت، وإلا في عمودين، وإلا تحت بعضها.
  List<_Band> _options(List<(String, String)> options, {double narrow = 0}) {
    if (options.isEmpty) return const [];
    final whole = [
      for (var i = 0; i < options.length; i++)
        layout.line('${labels.letter(i)}) ${options[i].$1}', body),
    ];
    final room = _width - _hang - narrow;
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
      final lines = layout.lines(options[i].$1, body, _width - narrow - start);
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
