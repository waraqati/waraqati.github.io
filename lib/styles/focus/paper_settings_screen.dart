import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../models/paper_look.dart';
import '../../models/mark_scheme.dart';
import '../../models/print_style.dart';
import '../../models/subject.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/pickers.dart';
import 'looks_screen.dart';

enum PaperSection { header, font, footer, advanced }

/// ألوان نص الورقة كلها داكنة بما يكفي للطباعة.
List<(int?, String)> get _inks => [
  (null, say('أسود', 'Black')),
  (0x1F2A44, say('كحلي', 'Navy')),
  (0x1565C0, say('أزرق', 'Blue')),
  (0x2E5E3E, say('أخضر داكن', 'Dark green')),
  (0x5D2E2E, say('بني', 'Brown')),
];

/// ألوان الإطارات أفتح من ألوان النص، فهي خطوط لا تُقرأ.
List<(int?, String)> get _frames => [
  (null, say('أسود', 'Black')),
  (0x2E75B6, say('أزرق', 'Blue')),
  (0x2E8B57, say('أخضر', 'Green')),
  (0xD9782D, say('برتقالي', 'Orange')),
  (0xB23A48, say('أحمر', 'Red')),
];

String _inkName(int? color) => _inks
    .firstWhere(
      (ink) => ink.$1 == color,
      orElse: () => (
        color,
        '#${(color ?? 0).toRadixString(16).padLeft(6, '0').toUpperCase()}',
      ),
    )
    .$2;

/// الشكل الحالي في سطر واحد.
String printStyleSummary(PrintStyle style) => [
  style.font.label,
  if (style.boldAll) say('غامق', 'Bold'),
  _inkName(style.color),
  if (style.basmala) say('بسملة', 'Basmala'),
  if (style.border) say('إطار', 'Border'),
  if (style.signatures) say('تواقيع', 'Signatures'),
].join(say('، ', ', '));

/// كل ما يخص الورقة في مكان واحد: الترويسة ومعلوماتها، والخط، والتذييل.
///
/// كل قسم يعرض قيمته وهو مطوي. التعديل يدخل في التراجع والحفظ التلقائي.
class PaperSettingsScreen extends StatefulWidget {
  const PaperSettingsScreen({
    super.key,
    required this.editor,
    this.open = PaperSection.header,
    this.onPreview,
  });

  final PaperEditor editor;
  final PaperSection open;

  /// زر المعاينة يظهر حين لا تكون المعاينة هي التي فتحت الشاشة.
  final VoidCallback? onPreview;

  @override
  State<PaperSettingsScreen> createState() => _PaperSettingsScreenState();
}

class _PaperSettingsScreenState extends State<PaperSettingsScreen> {
  late PaperSection? _open = widget.open;

  PaperEditor get _editor => widget.editor;

  // تُقرأ كل مرة، لأن التراجع يستبدل كائن الورقة.
  ExamDraft get _paper => _editor.paper;
  PrintStyle get _style => _paper.style;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(say('إعدادات الورقة', 'Paper settings'))),
    bottomNavigationBar: widget.onPreview == null
        ? null
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: CenteredBody(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: widget.onPreview,
                    icon: const Icon(Icons.print_outlined),
                    label: Text(say('معاينة الورقة', 'Preview paper')),
                  ),
                ),
              ),
            ),
          ),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        CenteredBody(
          child: ListenableBuilder(
            listenable: _editor,
            builder: (context, _) => _content(),
          ),
        ),
      ],
    ),
  );

  Widget _content() {
    final style = _style;
    final size = formatNumber(_paper.fontSize);
    String list(List<String> parts, String none) {
      final filled = parts.where((p) => p.trim().isNotEmpty);
      return filled.isEmpty ? none : filled.join(say('، ', ', '));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _lookTile(),
        _section(
          PaperSection.header,
          Icons.vertical_align_top,
          say('معلومات الورقة والترويسة', 'Paper details and header'),
          list([
            _paper.subject.label,
            gradeName(_paper.grade),
            _paper.school,
            if (_paper.total != null) totalLabel(_paper.total),
            if (_paper.form.isNotEmpty)
              '${say('نموذج', 'Form')} ${_paper.form}',
            if (!style.header) say('الترويسة مخفية', 'Header hidden'),
          ], ''),
          _header,
        ),
        _section(
          PaperSection.font,
          Icons.text_fields,
          say('خط الأسئلة', 'Question font'),
          [
            style.font.label,
            size,
            style.boldAll ? say('غامق', 'Bold') : say('عادي', 'Regular'),
            _inkName(style.color),
          ].join(say('، ', ', ')),
          _font,
        ),
        _section(
          PaperSection.footer,
          Icons.vertical_align_bottom,
          say('التذييل', 'Footer'),
          list([
            _paper.teacher,
            style.footerText,
            if (style.signatures) say('التواقيع', 'Signatures'),
            if (style.pageNumbers) say('أرقام الصفحات', 'Page numbers'),
          ], say('بلا تذييل', 'No footer')),
          _footer,
        ),
        _section(
          PaperSection.advanced,
          Icons.tune,
          say('خيارات متقدمة', 'Advanced'),
          list(
            [
              if (style.shadedTitles) say('تظليل', 'Shading'),
              if (style.separators) say('فاصل', 'Separator'),
              if (style.border) say('إطار', 'Border'),
            ],
            say('الترقيم والإطار والفواصل', 'Numbering, border and separators'),
          ),
          _advanced,
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Text(
            say(
              'الخط والترويسة والتذييل تنتقل تلقائياً إلى ورقتك التالية.',
              'Font, header and footer carry over to your next paper.',
            ),
            style: TextStyle(fontSize: 13, height: 1.7, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _lookTile() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.line),
      ),
      child: ListTile(
        minTileHeight: 68,
        leading: Icon(Icons.auto_awesome_outlined, color: accentOf(context)),
        title: Text(
          say('نمط الورقة', 'Paper style'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          PaperLook.of(_paper)?.label ??
              say('مخصص. اختر نمطاً جاهزاً', 'Custom. Pick a ready style'),
          style: TextStyle(color: AppColors.muted),
        ),
        trailing: Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: _chooseLook,
      ),
    ),
  );

  Future<void> _chooseLook() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final look = await Navigator.of(context).push(
      MaterialPageRoute<PaperLook>(
        builder: (_) => Theme(
          data: Theme.of(context),
          child: LooksScreen(current: PaperLook.of(_paper)),
        ),
      ),
    );
    if (look != null) _editor.edit(() => look.apply(_paper));
  }

  /// قسم مطوي يعرض قيمته. فتح قسم يطوي الآخر، فتبقى الشاشة قصيرة.
  Widget _section(
    PaperSection id,
    IconData icon,
    String title,
    String summary,
    List<Widget> Function() children,
  ) {
    final open = _open == id;
    final still = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: open ? accentOf(context) : AppColors.line),
        ),
        child: Column(
          children: [
            Semantics(
              expanded: open,
              child: ListTile(
                minTileHeight: 68,
                leading: Icon(icon, color: accentOf(context)),
                title: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: open || summary.isEmpty
                    ? null
                    : Text(
                        summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.muted),
                      ),
                trailing: Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.muted,
                ),
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() => _open = open ? null : id);
                },
              ),
            ),
            AnimatedSize(
              duration: Duration(milliseconds: still ? 0 : 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children(),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _font() => [
    _pick<PrintFont>(
      say('نوع الخط', 'Font'),
      _style.font,
      PrintFont.values,
      (font) => font.label,
      (v) => _style.font = v,
    ),
    _pick<double>(
      say('حجم الخط', 'Font size'),
      _paper.fontSize,
      {
        for (var s = ExamDraft.minFontSize; s <= ExamDraft.maxFontSize; s++) s,
        _paper.fontSize,
      }.toList()..sort(),
      formatNumber,
      (v) => _paper.fontSize = v,
    ),
    _pick<(int?, String)>(
      say('لون النص', 'Text colour'),
      (_style.color, _inkName(_style.color)),
      _inks,
      (ink) => ink.$2,
      (v) => _style.color = v.$1,
    ),
    if (_style.font == PrintFont.times)
      _flag(
        say('الغامق مائل', 'Slanted bold'),
        _style.italicBold,
        (v) => _style.italicBold = v,
        note: say('للحروف الإنكليزية', 'For Latin letters'),
      ),
    _flag(
      say('غامق لكل النص', 'All text bold'),
      _style.boldAll,
      (v) => _style.boldAll = v,
    ),
    _flag(
      say('صفحة واحدة', 'One page'),
      _paper.onePage,
      (v) => _paper.onePage = v,
      note: say(
        'يصغّر الخط حتى تتسع الورقة في صفحة',
        'Shrinks the font to fit one page',
      ),
    ),
    if (_paper.onePage)
      _pick<double>(
        say('أصغر خط عند التصغير', 'Smallest font when shrinking'),
        _style.minFontSize,
        const [8, 9, 10, 11, 12, 13, 14],
        formatNumber,
        (v) => _style.minFontSize = v,
      ),
  ];

  List<Widget> _header() {
    final shown = _style.header;
    return [
      _pick<String>(
        say('لغة الورقة', 'Paper language'),
        _paper.english ? 'en' : 'ar',
        const ['ar', 'en'],
        (v) => v == 'en' ? 'English' : say('العربية', 'Arabic'),
        (v) => _paper.retitle(() => _paper.language = v),
      ),
      _field(
        say('اسم الورقة في «أوراقي»', 'Paper name in My papers'),
        _paper.title,
        'title',
        (v) => _paper.title = v,
      ),
      if (shown) ...[
        _field(
          say('اسم المدرسة', 'School name'),
          _paper.school,
          'school',
          (v) => _paper.school = v,
          hint: say(
            'مثل: ثانوية البصرة للبنين',
            'e.g. Basra High School for Boys',
          ),
        ),
        _field(
          say('الزمن', 'Time'),
          _paper.duration,
          'duration',
          (v) => _paper.duration = v,
          hint: say('مثل: ساعة واحدة', 'e.g. One hour'),
        ),
      ],
      _pick<Subject>(
        say('المادة', 'Subject'),
        _paper.subject,
        Subject.values,
        (subject) => subject.fullName,
        (v) => _paper.retitle(() => _paper.subject = v),
      ),
      _row(
        say('الصف', 'Class'),
        _paper.grade.isEmpty
            ? say('اختر الصف', 'Choose the class')
            : gradeName(_paper.grade),
        () async {
          final value = await pickGrade(context, _paper.grade);
          if (value != null && mounted) {
            _editor.edit(() => _paper.grade = value);
          }
        },
      ),
      _pick<PaperKind>(
        say('نوع الورقة', 'Paper type'),
        _paper.kind,
        PaperKind.values,
        (kind) => kind.label,
        (v) => _paper.retitle(() => _paper.kind = v),
      ),
      _Head(say('الدرجة والنموذج', 'Marks and form')),
      _row(
        say('درجة الامتحان', 'Exam total'),
        totalLabel(_paper.total),
        () async {
          final value = await pickTotal(context, _paper.total);
          if (value != null && mounted) {
            _editor.edit(() => _paper.total = value == 0 ? null : value);
          }
        },
      ),
      if (_paper.questions.length > 1) _requiredPicker(),
      if (_editor.scheme.problem case final problem?)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            problem,
            style: TextStyle(height: 1.6, color: AppColors.danger),
          ),
        ),
      if (shown) _formPicker(),
      _Head(say('شكل الترويسة', 'Header layout')),
      _flag(
        say('إظهار الترويسة', 'Show header'),
        shown,
        (v) => _style.header = v,
      ),
      if (!_paper.english || _style.basmala)
        _flag(
          say('البسملة', 'Basmala'),
          _style.basmala,
          (v) => _style.basmala = v,
        ),
      if (shown) ...[
        _pick<HeaderLook>(
          say('شكل الترويسة', 'Header layout'),
          _style.headerLook,
          HeaderLook.values,
          (v) => v.label,
          (v) => _style.headerLook = v,
        ),
        _field(
          say('تاريخ الامتحان (اختياري)', 'Exam date (optional)'),
          _paper.date,
          'date',
          (v) => _paper.date = v,
          hint: '24/11/2026',
        ),
        if (_style.headerLook == HeaderLook.strip && _style.studentLine)
          _flag(
            say('الاسم بالعربي والإنكليزي', 'Name in both languages'),
            _style.bothNames,
            (v) => _style.bothNames = v,
          ),
        _flag(
          say('سطر اسم الطالب', 'Student name line'),
          _style.studentLine,
          (v) => _style.studentLine = v,
          note: say('الاسم والشعبة والتاريخ', 'Name, section and date'),
        ),
        const SizedBox(height: 8),
        _field(
          say('عنوان الامتحان وسط الترويسة', 'Exam title in the header'),
          _paper.heading,
          'heading',
          (v) => _paper.heading = v,
          hint: ExamLabels.of(_paper).kind(_paper.kind),
        ),
        _field(
          say('الجهة فوق اسم المدرسة', 'Authority above the school'),
          _style.authority,
          'authority',
          (v) => _style.authority = v,
          hint: say(
            'مثل: مديرية تربية البصرة',
            'e.g. Basra Directorate of Education',
          ),
        ),
      ],
      if (shown || _style.basmala) ...[
        _Head(say('خط الترويسة', 'Header font')),
        ..._zoneFont(
          () => _style.headerFont,
          bold: _style.boldAll,
          note: say('العنوان غامق دائماً', 'The title is always bold'),
        ),
      ],
    ];
  }

  /// خط الترويسة أو التذييل. ما لم يُغيَّر يتبع خط الأسئلة.
  List<Widget> _zoneFont(
    ZoneFont Function() zone, {
    required bool bold,
    String? note,
  }) {
    final now = zone();
    (PrintFont?, String) font(PrintFont? f) =>
        (f, f?.label ?? say('مثل الأسئلة', 'Same as questions'));
    (double?, String) size(double? s) =>
        (s, s == null ? say('تلقائي', 'Automatic') : formatNumber(s));
    final same = (null, say('مثل الأسئلة', 'Same as questions'));
    // الأسود هنا قيمة صريحة، فالأسئلة قد تكون بلون آخر.
    final inks = [for (final (color, name) in _inks) (color ?? 0, name)];
    return [
      _pick<(PrintFont?, String)>(
        say('نوع الخط', 'Font'),
        font(now.font),
        [font(null), for (final f in PrintFont.values) font(f)],
        (f) => f.$2,
        (v) => zone().font = v.$1,
      ),
      _pick<(double?, String)>(
        say('حجم الخط', 'Font size'),
        size(now.size),
        [
          size(null),
          for (var s = ZoneFont.minSize; s <= ZoneFont.maxSize; s++) size(s),
        ],
        (s) => s.$2,
        (v) => zone().size = v.$1,
      ),
      _pick<(int?, String)>(
        say('لون النص', 'Text colour'),
        now.color == null
            ? same
            : (
                now.color,
                inks.where((i) => i.$1 == now.color).firstOrNull?.$2 ??
                    _inkName(now.color),
              ),
        [same, ...inks],
        (ink) => ink.$2,
        (v) => zone().color = v.$1,
      ),
      _flag(
        say('غامق', 'Bold'),
        now.bold ?? bold,
        (v) => zone().bold = v,
        note: note,
      ),
    ];
  }

  List<Widget> _footer() => [
    _field(
      say('اسم المدرّس', 'Teacher name'),
      _paper.teacher,
      'teacher',
      (v) => _paper.teacher = v,
    ),
    _field(
      say('عبارة في آخر الورقة', 'Closing line'),
      _style.footerText,
      'footer',
      (v) => _style.footerText = v,
      hint: say('مثل: مع تمنياتي لكم بالنجاح', 'e.g. Good luck'),
    ),
    _flag(
      say('توقيع المدرّس والمدير', 'Teacher and principal signatures'),
      _style.signatures,
      (v) => _style.signatures = v,
    ),
    if (_style.signatures) ...[
      const SizedBox(height: 8),
      _field(
        say('اسم المدير', 'Principal name'),
        _style.principal,
        'principal',
        (v) => _style.principal = v,
      ),
    ],
    _flag(
      say('أرقام الصفحات', 'Page numbers'),
      _style.pageNumbers,
      (v) => _style.pageNumbers = v,
      note: say(
        'تظهر إن زادت الورقة على صفحة',
        'Shown when there is more than one page',
      ),
    ),
    _Head(say('خط التذييل', 'Footer font')),
    ..._zoneFont(() => _style.footerFont, bold: true),
  ];

  List<Widget> _advanced() {
    final english = ExamLabels.of(_paper).english;
    return [
      _pick<QuestionNumbering>(
        say('ترقيم الأسئلة', 'Question numbering'),
        _style.numbering,
        QuestionNumbering.values,
        (n) => english
            ? switch (n) {
                QuestionNumbering.short => 'Q1',
                QuestionNumbering.long => 'Question 1',
                QuestionNumbering.slash => 'Q1/',
              }
            : n.label,
        (v) => _style.numbering = v,
      ),
      if (!english)
        _flag(
          say('أرقام عربية ١٢٣', 'Arabic digits'),
          _style.arabicDigits,
          (v) => _style.arabicDigits = v,
          note: say(
            'للترقيم والدرجات، ولا تغيّر ما كتبته في الأسئلة',
            'For numbering and marks only',
          ),
        ),
      _pick<ScoreLook>(
        say('درجة السؤال', 'Question score'),
        _style.scoreLook,
        ScoreLook.values,
        (v) => v.label,
        (v) => _style.scoreLook = v,
      ),
      if (_style.scoreLook != ScoreLook.text ||
          _style.headerLook == HeaderLook.strip)
        _pick<(int?, String)>(
          say('لون الدوائر ومربع الاسم', 'Ovals and name box colour'),
          _frames.firstWhere(
            (f) => f.$1 == _style.frameColor,
            orElse: () => (_style.frameColor, say('خاص', 'Custom')),
          ),
          _frames,
          (v) => v.$2,
          (v) => _style.frameColor = v.$1,
        ),
      _flag(
        say('تظليل عناوين الأسئلة', 'Shade question titles'),
        _style.shadedTitles,
        (v) => _style.shadedTitles = v,
      ),
      _flag(
        say('خط فاصل بين الأسئلة', 'Line between questions'),
        _style.separators,
        (v) => _style.separators = v,
      ),
      _flag(
        say('إطار حول الصفحة', 'Page border'),
        _style.border,
        (v) => _style.border = v,
      ),
    ];
  }

  // ---- الصفوف ----

  Widget _requiredPicker() {
    final count = _paper.questions.length;
    final need = MarkScheme.neededQuestions(_paper, all: true);
    return _pick<int>(
      say('الترك بين الأسئلة', 'Choice of questions'),
      need ?? count,
      [for (var n = count; n >= 1; n--) n],
      (n) => n == count
          ? say('يجيب عن الكل', 'Answer all')
          : say('يجيب عن $n من $count', 'Answer $n of $count'),
      (n) => _paper.required = n == count ? null : n,
    );
  }

  Widget _formPicker() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(say('رمز النموذج', 'Form'), style: TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          segments: [
            for (final form in ExamDraft.forms)
              ButtonSegment(
                value: form,
                label: Text(form.isEmpty ? say('بدون', 'None') : form),
              ),
          ],
          selected: {_paper.form},
          onSelectionChanged: (chosen) =>
              _editor.edit(() => _paper.form = chosen.first),
        ),
      ],
    ),
  );

  Widget _field(
    String label,
    String value,
    String key,
    ValueChanged<String> set, {
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
    child: BoundField(
      key: ValueKey(key),
      value: value,
      onChanged: (v) => _editor.edit(field: 'info.$key', () => set(v)),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        // ما كتبه المدرس لا يُترجم آلياً، فنخبره أن يكتبه بالإنكليزية.
        helperText:
            _paper.english &&
                key != 'title' &&
                RegExp('[\u0621-\u064A]').hasMatch(value)
            ? 'Still in Arabic. Type it in English'
            : null,
        helperStyle: TextStyle(color: AppColors.danger),
        labelStyle: TextStyle(color: AppColors.muted),
        floatingLabelBehavior: hint == null
            ? FloatingLabelBehavior.auto
            : FloatingLabelBehavior.always,
      ),
    ),
  );

  Widget _flag(
    String title,
    bool value,
    ValueChanged<bool> set, {
    String? note,
  }) => SwitchListTile(
    title: Text(title),
    subtitle: note == null
        ? null
        : Text(note, style: TextStyle(color: AppColors.muted)),
    value: value,
    onChanged: (v) => _editor.edit(() => set(v)),
  );

  Widget _row(String title, String value, VoidCallback onTap) => ListTile(
    minTileHeight: 60,
    title: Text(title),
    subtitle: Text(value, style: TextStyle(color: accentOf(context))),
    trailing: Icon(Icons.expand_more, color: AppColors.muted),
    onTap: () {
      FocusManager.instance.primaryFocus?.unfocus();
      onTap();
    },
  );

  Widget _pick<T>(
    String title,
    T current,
    List<T> values,
    String Function(T) label,
    ValueChanged<T> set,
  ) => _row(title, label(current), () async {
    final value = await pickOne<T>(
      context,
      title: title,
      values: values,
      label: label,
      current: current,
    );
    if (value != null) _editor.edit(() => set(value));
  });
}

/// عنوان مجموعة داخل القسم.
class _Head extends StatelessWidget {
  const _Head(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: AppColors.line),
        const SizedBox(height: 16),
        Text(
          text,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: accentOf(context),
          ),
        ),
      ],
    ),
  );
}
