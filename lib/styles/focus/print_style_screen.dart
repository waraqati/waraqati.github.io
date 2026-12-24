import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam_labels.dart';
import '../../models/print_style.dart';
import '../../state/paper_editor.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/pickers.dart';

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

/// القيم الحالية في سطر واحد.
String printStyleSummary(PrintStyle style) => [
  style.font.label,
  if (style.boldAll) 'غامق',
  _inkName(style.color),
  if (style.basmala) 'بسملة',
  if (style.border) 'إطار',
  if (style.signatures) 'تواقيع',
].join('، ');

/// شكل الورقة المطبوعة. كل صف يعرض قيمته، والأقل استعمالاً مطوي.
class PrintStyleScreen extends StatelessWidget {
  const PrintStyleScreen({super.key, required this.editor});

  final PaperEditor editor;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('شكل الورقة')),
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
            listenable: editor,
            builder: (context, _) => _content(context),
          ),
        ),
      ],
    ),
  );

  Widget _content(BuildContext context) {
    // تُقرأ كل مرة، لأن التراجع يستبدل كائن الورقة.
    final style = editor.paper.style;
    final english = ExamLabels.of(editor.paper).english;

    Widget flag(
      String title,
      bool value,
      void Function(PrintStyle style, bool value) set, {
      String? note,
    }) => SwitchListTile(
      title: Text(title),
      subtitle: note == null
          ? null
          : Text(note, style: const TextStyle(color: AppColors.muted)),
      value: value,
      onChanged: (v) => editor.edit(() => set(editor.paper.style, v)),
    );

    Widget pick<T>(
      String title,
      T current,
      List<T> values,
      String Function(T) label,
      void Function(PrintStyle style, T value) set,
    ) => ListTile(
      minTileHeight: 60,
      title: Text(title),
      subtitle: Text(
        label(current),
        style: const TextStyle(color: AppColors.primary),
      ),
      trailing: const Icon(Icons.expand_more, color: AppColors.muted),
      onTap: () async {
        final value = await pickOne<T>(
          context,
          title: title,
          values: values,
          label: label,
          current: current,
        );
        if (value != null) editor.edit(() => set(editor.paper.style, value));
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Group(
          title: 'الخط',
          children: [
            pick<PrintFont>(
              'نوع الخط',
              style.font,
              PrintFont.values,
              (font) => font.label,
              (s, v) => s.font = v,
            ),
            pick<(int?, String)>(
              'لون النص',
              (style.color, _inkName(style.color)),
              _inks,
              (ink) => ink.$2,
              (s, v) => s.color = v.$1,
            ),
            flag('غامق لكل النص', style.boldAll, (s, v) => s.boldAll = v),
          ],
        ),
        _Group(
          title: 'أجزاء الورقة',
          children: [
            flag('البسملة', style.basmala, (s, v) => s.basmala = v),
            flag(
              'الترويسة',
              style.header,
              (s, v) => s.header = v,
              note: 'المدرسة والمادة والصف والدرجة',
            ),
            if (style.header)
              flag(
                'سطر اسم الطالب',
                style.studentLine,
                (s, v) => s.studentLine = v,
                note: 'الاسم والشعبة والتاريخ',
              ),
            flag(
              'توقيع المدرّس والمدير',
              style.signatures,
              (s, v) => s.signatures = v,
            ),
          ],
        ),
        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.line),
          ),
          child: ExpansionTile(
            title: const Text(
              'خيارات متقدمة',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            shape: const Border(),
            children: [
              pick<QuestionNumbering>(
                'ترقيم الأسئلة',
                style.numbering,
                QuestionNumbering.values,
                (n) => english
                    ? (n == QuestionNumbering.short ? 'Q1' : 'Question 1')
                    : n.label,
                (s, v) => s.numbering = v,
              ),
              pick<double>(
                'أصغر خط عند التصغير التلقائي',
                style.minFontSize,
                const [8, 9, 10, 11, 12, 13, 14],
                formatNumber,
                (s, v) => s.minFontSize = v,
              ),
              if (!english)
                flag(
                  'أرقام عربية ١٢٣',
                  style.arabicDigits,
                  (s, v) => s.arabicDigits = v,
                  note: 'للترقيم والدرجات، ولا تغيّر ما كتبته في الأسئلة',
                ),
              flag(
                'تظليل عناوين الأسئلة',
                style.shadedTitles,
                (s, v) => s.shadedTitles = v,
              ),
              flag(
                'خط فاصل بين الأسئلة',
                style.separators,
                (s, v) => s.separators = v,
              ),
              flag('إطار حول الصفحة', style.border, (s, v) => s.border = v),
              flag(
                'أرقام الصفحات',
                style.pageNumbers,
                (s, v) => s.pageNumbers = v,
                note: 'تظهر إن زادت الورقة على صفحة',
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 14, 8, 0),
          child: Text(
            'يُستعمل هذا الشكل تلقائياً في ورقتك التالية.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.line),
          ),
          child: Column(children: children),
        ),
      ],
    ),
  );
}
