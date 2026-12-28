import 'package:material_ui/material_ui.dart';

import '../app/ui_lang.dart';
import '../app/theme.dart';
import '../models/exam.dart';
import '../models/exam_labels.dart';

const List<String> kGrades = [
  'الأول الابتدائي',
  'الثاني الابتدائي',
  'الثالث الابتدائي',
  'الرابع الابتدائي',
  'الخامس الابتدائي',
  'السادس الابتدائي',
  'الأول المتوسط',
  'الثاني المتوسط',
  'الثالث المتوسط',
  'الرابع العلمي',
  'الخامس العلمي',
  'السادس العلمي',
  'الرابع الأدبي',
  'الخامس الأدبي',
  'السادس الأدبي',
];

/// لوحة سفلية لاختيار قيمة واحدة. تُغلق بالسحب أو الرجوع دون تغيير.
Future<T?> pickOne<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) label,
  required T current,
  Widget Function(BuildContext)? footer,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    constraints: BoxConstraints(
      maxWidth: 560,
      maxHeight: MediaQuery.sizeOf(context).height * 0.75,
    ),
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        Flexible(
          // لون السطر المختار لا يخرج فوق العنوان عند السحب.
          child: Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.hardEdge,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
              children: [
                for (final value in values)
                  ListTile(
                    minTileHeight: 52,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    selected: value == current,
                    selectedTileColor: AppColors.tint,
                    selectedColor: accentOf(context),
                    title: Text(label(value)),
                    trailing: value == current ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.of(sheet).pop(value),
                  ),
                if (footer != null) footer(sheet),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// درجة الامتحان: من 10 إلى 100، وصفر يعني بلا درجة.
Future<double?> pickTotal(BuildContext context, double? current) =>
    pickOne<double>(
      context,
      title: say('درجة الامتحان', 'Exam total'),
      values: [
        for (final v in {
          0.0,
          for (var v = ExamDraft.maxTotal; v >= ExamDraft.minTotal; v -= 5) v,
          ?current,
        })
          v,
      ],
      label: totalLabel,
      current: current ?? 0,
    );

String totalLabel(double? value) => value == null || value == 0
    ? say('بلا درجة', 'No total')
    : '${say('من', 'Out of')} ${formatNumber(value)}';

Future<String?> pickGrade(BuildContext context, String current) async {
  const other = '\u0000';
  final picked = await pickOne<String>(
    context,
    title: say('الصف', 'Class'),
    values: [
      if (current.isNotEmpty && !kGrades.contains(current)) current,
      ...kGrades,
    ],
    label: gradeName,
    current: current,
    footer: (sheet) => ListTile(
      minTileHeight: 52,
      leading: Icon(Icons.edit_outlined, color: accentOf(context)),
      title: Text(say('صف آخر…', 'Another class…')),
      onTap: () => Navigator.of(sheet).pop(other),
    ),
  );
  if (picked != other || !context.mounted) return picked;
  return showDialog<String>(
    context: context,
    builder: (_) => const _GradeDialog(),
  );
}

class _GradeDialog extends StatefulWidget {
  const _GradeDialog();

  @override
  State<_GradeDialog> createState() => _GradeDialogState();
}

class _GradeDialogState extends State<_GradeDialog> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final value = _text.text.trim();
    Navigator.of(context).pop(value.isEmpty ? null : value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(say('اسم الصف', 'Class name')),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 40,
      onSubmitted: (_) => _done(),
      decoration: InputDecoration(
        hintText: say('مثل: الخامس العلمي أ', 'e.g. Fifth Scientific A'),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(say('إلغاء', 'Cancel')),
      ),
      FilledButton(onPressed: _done, child: Text(say('تم', 'Done'))),
    ],
  );
}
