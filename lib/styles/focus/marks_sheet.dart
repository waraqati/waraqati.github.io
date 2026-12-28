import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../models/exam_labels.dart';
import '../../models/mark_scheme.dart';
import '../../state/paper_editor.dart';
import 'branch_sheet.dart';

/// درجة السؤال من داخله: يدوية أو تلقائية، ودرجات فروعه، والترك.
Future<void> showMarksSheet(BuildContext context, PaperEditor editor) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _MarksSheet(editor: editor),
  );
}

class _MarksSheet extends StatefulWidget {
  const _MarksSheet({required this.editor});

  final PaperEditor editor;

  @override
  State<_MarksSheet> createState() => _MarksSheetState();
}

class _MarksSheetState extends State<_MarksSheet> {
  /// يُنشئ الحقول من جديد بعد مسحها بالزر.
  int _cleared = 0;

  PaperEditor get _editor => widget.editor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _editor,
    builder: (context, _) {
      final question = _editor.question;
      final scheme = _editor.scheme;
      final labels = ExamLabels.of(_editor.paper);
      final branches = question.branches;
      final dividing = scheme.total != null;
      final manual =
          question.marks != null || branches.any((b) => b.marks != null);
      final choices = MarkScheme.choices(question, all: true);
      final need = MarkScheme.needed(question, all: true);
      final byBranch = branches.length > 1;
      final problem = scheme.problemIn(question) ?? scheme.problem;

      String hint(double? value) => dividing
          ? '${say('تلقائي', 'Automatic')}${value == null ? '' : ': ${formatNumber(value)}'}'
          : say('مثل: 20', 'e.g. 20');

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    say('درجة السؤال', 'Question marks'),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(say('تم', 'Done')),
                ),
              ],
            ),
            Text(
              dividing
                  ? say(
                      'درجة الامتحان ${formatNumber(scheme.total!)}. اترك الخانة '
                          'فارغة ليقسمها التطبيق، أو اكتب الدرجة بنفسك.',
                      'Exam total ${formatNumber(scheme.total!)}. Leave empty to divide automatically, or type the marks yourself.',
                    )
                  : say(
                      'اختر درجة الامتحان من إعدادات الورقة ليقسمها التطبيق على '
                          'الأسئلة والفروع تلقائياً.',
                      'Choose the exam total in paper settings to divide it over questions and branches.',
                    ),
              style: TextStyle(
                fontSize: 14,
                height: 1.7,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            MarksField(
              key: ValueKey('${question.id}.$_cleared'),
              label: say('الدرجة', 'Marks'),
              value: question.marks,
              hint: hint(scheme.question(question)),
              onDone: () => Navigator.of(context).pop(),
              onChanged: (v) => _editor.edit(
                field: '${question.id}.marks',
                () => _editor.question.marks = v,
              ),
            ),
            if (byBranch)
              for (final (i, branch) in branches.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: MarksField(
                    key: ValueKey('${branch.id}.$_cleared'),
                    label: '${say('الفرع', 'Branch')} ${labels.letter(i)}',
                    value: branch.marks,
                    hint: hint(scheme.branch(branch)),
                    onChanged: (v) => _editor.edit(
                      field: '${branch.id}.marks',
                      () => _editor.branch(branch.id)?.marks = v,
                    ),
                  ),
                ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  problem,
                  style: TextStyle(height: 1.6, color: AppColors.danger),
                ),
              ),
            if (dividing && manual)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () {
                    _editor.edit(() {
                      _editor.question.marks = null;
                      for (final branch in _editor.question.branches) {
                        branch.marks = null;
                      }
                    });
                    setState(() => _cleared++);
                  },
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: Text(say('توزيع تلقائي', 'Divide automatically')),
                ),
              ),
            if (choices > 1) ...[
              const SizedBox(height: 16),
              Text(
                byBranch
                    ? say(
                        'الترك: يجيب الطالب عن كم فرع؟',
                        'Choice: how many branches to answer?',
                      )
                    : say(
                        'الترك: يجيب الطالب عن كم نقطة؟',
                        'Choice: how many points to answer?',
                      ),
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (var n = choices; n >= 1; n--)
                    ChoiceChip(
                      label: Text(
                        n == choices
                            ? say('الكل', 'All')
                            : say('$n من $choices', '$n of $choices'),
                      ),
                      selected: n == (need ?? choices),
                      showCheckmark: false,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      selectedColor: accentOf(context),
                      labelStyle: TextStyle(
                        fontFamily: 'Alexandria',
                        color: n == (need ?? choices)
                            ? AppColors.onPrimary
                            : AppColors.ink,
                      ),
                      onSelected: (_) => _editor.edit(
                        () => _editor.question.answer = n == choices ? null : n,
                      ),
                    ),
                ],
              ),
              if (need != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${say('يُطبع مع السؤال', 'Printed with the question')}: '
                    '${labels.answerOnly(need, branches: byBranch)}',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: AppColors.muted,
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}
