import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../models/mark_scheme.dart';
import '../../models/print_style.dart';
import '../../models/subject.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/pickers.dart';

enum PaperSection { header, font, footer, advanced }

/// ألوان نص الورقة كلها داكنة بما يكفي للطباعة.
const List<(int?, String)> _inks = [
  (null, 'أسود'),
  (0x1F2A44, 'كحلي'),
  (0x1565C0, 'أزرق'),
  (0x2E5E3E, 'أخضر داكن'),
  (0x5D2E2E, 'بني'),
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
  if (style.boldAll) 'غامق',
  _inkName(style.color),
  if (style.basmala) 'بسملة',
  if (style.border) 'إطار',
  if (style.signatures) 'تواقيع',
].join('، ');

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
    appBar: AppBar(title: const Text('إعدادات الورقة')),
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
                    label: const Text('معاينة الورقة'),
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
      return filled.isEmpty ? none : filled.join('، ');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
          PaperSection.header,
          Icons.vertical_align_top,
          'معلومات الورقة والترويسة',
          list([
            _paper.subject.label,
            _paper.grade,
            _paper.school,
            if (_paper.total != null) totalLabel(_paper.total),
            if (_paper.form.isNotEmpty) 'نموذج ${_paper.form}',
            if (!style.header) 'الترويسة مخفية',
          ], ''),
          _header,
        ),
        _section(
          PaperSection.font,
          Icons.text_fields,
          'خط الأسئلة',
          '${style.font.label}، $size، ${style.boldAll ? 'غامق' : 'عادي'}'
              '، ${_inkName(style.color)}',
          _font,
        ),
        _section(
          PaperSection.footer,
          Icons.vertical_align_bottom,
          'التذييل',
          list([
            _paper.teacher,
            style.footerText,
            if (style.signatures) 'التواقيع',
            if (style.pageNumbers) 'أرقام الصفحات',
          ], 'بلا تذييل'),
          _footer,
        ),
        _section(
          PaperSection.advanced,
          Icons.tune,
          'خيارات متقدمة',
          list([
            if (style.shadedTitles) 'تظليل',
            if (style.separators) 'فاصل',
            if (style.border) 'إطار',
          ], 'الترقيم والإطار والفواصل'),
          _advanced,
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Text(
            'الخط والترويسة والتذييل تنتقل تلقائياً إلى ورقتك التالية.',
            style: TextStyle(fontSize: 13, height: 1.7, color: AppColors.muted),
          ),
        ),
      ],
    );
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
      'نوع الخط',
      _style.font,
      PrintFont.values,
      (font) => font.label,
      (v) => _style.font = v,
    ),
    _pick<double>(
      'حجم الخط',
      _paper.fontSize,
      {
        for (var s = ExamDraft.minFontSize; s <= ExamDraft.maxFontSize; s++) s,
        _paper.fontSize,
      }.toList()..sort(),
      formatNumber,
      (v) => _paper.fontSize = v,
    ),
    _pick<(int?, String)>(
      'لون النص',
      (_style.color, _inkName(_style.color)),
      _inks,
      (ink) => ink.$2,
      (v) => _style.color = v.$1,
    ),
    _flag('غامق لكل النص', _style.boldAll, (v) => _style.boldAll = v),
    _flag(
      'صفحة واحدة',
      _paper.onePage,
      (v) => _paper.onePage = v,
      note: 'يصغّر الخط حتى تتسع الورقة في صفحة',
    ),
    if (_paper.onePage)
      _pick<double>(
        'أصغر خط عند التصغير',
        _style.minFontSize,
        const [8, 9, 10, 11, 12, 13, 14],
        formatNumber,
        (v) => _style.minFontSize = v,
      ),
  ];

  List<Widget> _header() {
    final shown = _style.header;
    return [
      _field(
        'اسم الورقة في «أوراقي»',
        _paper.title,
        'title',
        (v) => _paper.title = v,
      ),
      if (shown) ...[
        _field(
          'اسم المدرسة',
          _paper.school,
          'school',
          (v) => _paper.school = v,
          hint: 'مثل: ثانوية البصرة للبنين',
        ),
        _field(
          'الزمن',
          _paper.duration,
          'duration',
          (v) => _paper.duration = v,
          hint: 'مثل: ساعة واحدة',
        ),
      ],
      _pick<Subject>(
        'المادة',
        _paper.subject,
        Subject.values,
        (subject) => subject.fullName,
        (v) => _paper.subject = v,
      ),
      _row('الصف', _paper.grade.isEmpty ? 'اختر الصف' : _paper.grade, () async {
        final value = await pickGrade(context, _paper.grade);
        if (value != null && mounted) {
          _editor.edit(() => _paper.grade = value);
        }
      }),
      _pick<PaperKind>(
        'نوع الورقة',
        _paper.kind,
        PaperKind.values,
        (kind) => kind.label,
        (v) => _paper.kind = v,
      ),
      const _Head('الدرجة والنموذج'),
      _row('درجة الامتحان', totalLabel(_paper.total), () async {
        final value = await pickTotal(context, _paper.total);
        if (value != null && mounted) {
          _editor.edit(() => _paper.total = value == 0 ? null : value);
        }
      }),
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
      const _Head('شكل الترويسة'),
      _flag('إظهار الترويسة', shown, (v) => _style.header = v),
      _flag('البسملة', _style.basmala, (v) => _style.basmala = v),
      if (shown) ...[
        _flag(
          'سطر اسم الطالب',
          _style.studentLine,
          (v) => _style.studentLine = v,
          note: 'الاسم والشعبة والتاريخ',
        ),
        const SizedBox(height: 8),
        _field(
          'عنوان الامتحان وسط الترويسة',
          _paper.heading,
          'heading',
          (v) => _paper.heading = v,
          hint: ExamLabels.of(_paper).kind(_paper.kind),
        ),
        _field(
          'الجهة فوق اسم المدرسة',
          _style.authority,
          'authority',
          (v) => _style.authority = v,
          hint: 'مثل: مديرية تربية البصرة',
        ),
      ],
      if (shown || _style.basmala) ...[
        const _Head('خط الترويسة'),
        ..._zoneFont(
          () => _style.headerFont,
          bold: _style.boldAll,
          note: 'العنوان غامق دائماً',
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
    (PrintFont?, String) font(PrintFont? f) => (f, f?.label ?? 'مثل الأسئلة');
    (double?, String) size(double? s) =>
        (s, s == null ? 'تلقائي' : formatNumber(s));
    const same = (null, 'مثل الأسئلة');
    // الأسود هنا قيمة صريحة، فالأسئلة قد تكون بلون آخر.
    final inks = [for (final (color, name) in _inks) (color ?? 0, name)];
    return [
      _pick<(PrintFont?, String)>(
        'نوع الخط',
        font(now.font),
        [font(null), for (final f in PrintFont.values) font(f)],
        (f) => f.$2,
        (v) => zone().font = v.$1,
      ),
      _pick<(double?, String)>(
        'حجم الخط',
        size(now.size),
        [
          size(null),
          for (var s = ZoneFont.minSize; s <= ZoneFont.maxSize; s++) size(s),
        ],
        (s) => s.$2,
        (v) => zone().size = v.$1,
      ),
      _pick<(int?, String)>(
        'لون النص',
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
      _flag('غامق', now.bold ?? bold, (v) => zone().bold = v, note: note),
    ];
  }

  List<Widget> _footer() => [
    _field('اسم المدرّس', _paper.teacher, 'teacher', (v) => _paper.teacher = v),
    _field(
      'عبارة في آخر الورقة',
      _style.footerText,
      'footer',
      (v) => _style.footerText = v,
      hint: 'مثل: مع تمنياتي لكم بالنجاح',
    ),
    _flag(
      'توقيع المدرّس والمدير',
      _style.signatures,
      (v) => _style.signatures = v,
    ),
    if (_style.signatures) ...[
      const SizedBox(height: 8),
      _field(
        'اسم المدير',
        _style.principal,
        'principal',
        (v) => _style.principal = v,
      ),
    ],
    _flag(
      'أرقام الصفحات',
      _style.pageNumbers,
      (v) => _style.pageNumbers = v,
      note: 'تظهر إن زادت الورقة على صفحة',
    ),
    const _Head('خط التذييل'),
    ..._zoneFont(() => _style.footerFont, bold: true),
  ];

  List<Widget> _advanced() {
    final english = ExamLabels.of(_paper).english;
    return [
      _pick<QuestionNumbering>(
        'ترقيم الأسئلة',
        _style.numbering,
        QuestionNumbering.values,
        (n) => english
            ? (n == QuestionNumbering.short ? 'Q1' : 'Question 1')
            : n.label,
        (v) => _style.numbering = v,
      ),
      if (!english)
        _flag(
          'أرقام عربية ١٢٣',
          _style.arabicDigits,
          (v) => _style.arabicDigits = v,
          note: 'للترقيم والدرجات، ولا تغيّر ما كتبته في الأسئلة',
        ),
      _flag(
        'تظليل عناوين الأسئلة',
        _style.shadedTitles,
        (v) => _style.shadedTitles = v,
      ),
      _flag(
        'خط فاصل بين الأسئلة',
        _style.separators,
        (v) => _style.separators = v,
      ),
      _flag('إطار حول الصفحة', _style.border, (v) => _style.border = v),
    ];
  }

  // ---- الصفوف ----

  Widget _requiredPicker() {
    final count = _paper.questions.length;
    final need = MarkScheme.neededQuestions(_paper, all: true);
    return _pick<int>(
      'الترك بين الأسئلة',
      need ?? count,
      [for (var n = count; n >= 1; n--) n],
      (n) => n == count ? 'يجيب عن الكل' : 'يجيب عن $n من $count',
      (n) => _paper.required = n == count ? null : n,
    );
  }

  Widget _formPicker() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('رمز النموذج', style: TextStyle(fontSize: 16)),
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
                label: Text(form.isEmpty ? 'بدون' : form),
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
