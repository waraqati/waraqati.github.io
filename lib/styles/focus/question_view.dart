import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../../widgets/rich_label.dart';
import 'branch_sheet.dart';

/// السؤال الظاهر: عنوان اختياري، ثم الفروع وفقراتها.
class QuestionView extends StatelessWidget {
  const QuestionView({
    super.key,
    required this.editor,
    required this.onMarks,
    required this.menu,
  });

  final PaperEditor editor;
  final VoidCallback onMarks;
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    final question = editor.question;
    final labels = ExamLabels.of(editor.paper);
    final marks = question.marks;
    return Directionality(
      textDirection: labels.english ? TextDirection.ltr : TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: question.isFree
                    ? const SizedBox(height: 48)
                    : BoundField(
                        key: ValueKey('${question.id}.title'),
                        value: question.title,
                        multiline: true,
                        rich: true,
                        textDirection: labels.english
                            ? TextDirection.ltr
                            : null,
                        onFocus: (text, focused) => editor.setActive(
                          ActiveField(
                            '${question.id}.title',
                            text,
                            (v) => editor.edit(
                              field: '${question.id}.title',
                              () => question.title = v,
                            ),
                          ),
                          focused: focused,
                        ),
                        onChanged: (v) => editor.edit(
                          field: '${question.id}.title',
                          () => question.title = v,
                        ),
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                        decoration: bareDecoration('عنوان السؤال (اختياري)'),
                      ),
              ),
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onMarks,
                child: Text(marks == null ? 'الدرجة' : marksCount(marks)),
              ),
              menu,
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < question.branches.length; i++)
            _BranchView(
              key: ValueKey(question.branches[i].id),
              editor: editor,
              labels: labels,
              branch: question.branches[i],
              letter: question.branches.length > 1 ? labels.letter(i) : null,
            ),
        ],
      ),
    );
  }
}

class _BranchView extends StatelessWidget {
  const _BranchView({
    super.key,
    required this.editor,
    required this.labels,
    required this.branch,
    required this.letter,
  });

  final PaperEditor editor;
  final ExamLabels labels;
  final Branch branch;
  final String? letter;

  @override
  Widget build(BuildContext context) {
    final free = branch.type == BranchType.free;
    final prompt = free
        ? BranchType.free.label
        : branch.prompt.trim().isEmpty
        ? labels.defaultPrompt(branch.type)
        : branch.prompt.trim();
    final notes = [
      if (letter != null && branch.marks != null)
        ('', marksCount(branch.marks!)),
      if (branch.type == BranchType.fillBlank &&
          branch.givenWords.trim().isNotEmpty)
        ('الكلمات: ', branch.givenWords.trim()),
      if (branch.answerLines > 0 &&
          branch.type != BranchType.choice &&
          branch.type != BranchType.trueFalse)
        ('أسطر الإجابة: ', '${branch.answerLines}'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showBranchSheet(context, editor, branch.id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  if (letter != null) ...[
                    Text(
                      '$letter)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: accentOf(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichLabel(
                          prompt,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: free
                                ? FontWeight.w400
                                : FontWeight.w600,
                            color: free ? AppColors.muted : AppColors.ink,
                          ),
                        ),
                        for (final (lead, note) in notes)
                          RichLabel(
                            note,
                            lead: lead,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.6,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more, color: AppColors.muted),
                ],
              ),
            ),
          ),
          for (var i = 0; i < branch.items.length; i++)
            _ItemView(
              key: ValueKey(branch.items[i].id),
              editor: editor,
              labels: labels,
              branch: branch,
              index: i,
            ),
          // أثناء الكتابة يكون الزر نفسه في الشريط السفلي.
          if (editor.active == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => editor.addItem(branch),
                icon: const Icon(Icons.add),
                label: const Text('فقرة'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemView extends StatelessWidget {
  const _ItemView({
    super.key,
    required this.editor,
    required this.labels,
    required this.branch,
    required this.index,
  });

  final PaperEditor editor;
  final ExamLabels labels;
  final Branch branch;
  final int index;

  @override
  Widget build(BuildContext context) {
    final item = branch.items[index];
    final type = branch.type;
    final direction = labels.english ? TextDirection.ltr : TextDirection.rtl;
    final active = editor.active?.id == item.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.tint,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            width: 2,
            color: active ? accentOf(context) : AppColors.tint,
          ),
        ),
        child: Directionality(
          textDirection: direction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (type != BranchType.free)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: 6,
                        end: 10,
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.6,
                          fontWeight: FontWeight.w700,
                          color: accentOf(context),
                        ),
                      ),
                    ),
                  Expanded(
                    child: BoundField(
                      value: item.text,
                      multiline: true,
                      rich: true,
                      requestFocus: editor.focusRequest == item.id,
                      onFocus: (text, focused) => editor.setActive(
                        ActiveField(
                          item.id,
                          text,
                          (v) =>
                              editor.edit(field: item.id, () => item.text = v),
                        ),
                        focused: focused,
                      ),
                      onChanged: (v) =>
                          editor.edit(field: item.id, () => item.text = v),
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.6,
                        color: AppColors.ink,
                      ),
                      decoration: bareDecoration(_hint(type)),
                    ),
                  ),
                  if (type == BranchType.trueFalse)
                    Padding(
                      padding: EdgeInsetsDirectional.only(top: 6, start: 8),
                      child: ExcludeSemantics(
                        child: Text(
                          '(      )',
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.6,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (type == BranchType.poem)
                _OptionView(
                  key: ValueKey('${item.id}.second'),
                  editor: editor,
                  item: item,
                  index: 0,
                  hint: 'العجز (الشطر الثاني)',
                ),
              if (type == BranchType.choice)
                for (var i = 0; i < branch.optionCount; i++)
                  _OptionView(
                    key: ValueKey('${item.id}.$i'),
                    editor: editor,
                    item: item,
                    index: i,
                    letter: labels.letter(i),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  String _hint(BranchType type) => switch (type) {
    BranchType.free => 'اكتب السؤال هنا…',
    BranchType.choice => 'نص السؤال',
    BranchType.trueFalse => 'العبارة',
    BranchType.fillBlank => 'الجملة، وزر «فراغ» يضيف النقاط',
    BranchType.problem => 'نص المسألة',
    BranchType.poem => 'الصدر (الشطر الأول)',
    _ => 'اكتب الفقرة',
  };
}

class _OptionView extends StatelessWidget {
  const _OptionView({
    super.key,
    required this.editor,
    required this.item,
    required this.index,
    this.letter,
    this.hint,
  });

  final PaperEditor editor;
  final Question item;
  final int index;

  /// null لعجز البيت.
  final String? letter;
  final String? hint;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (letter != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 6, end: 8),
            child: Text(
              '$letter)',
              style: TextStyle(
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
          ),
        Expanded(
          child: BoundField(
            value: index < item.options.length ? item.options[index] : '',
            multiline: true,
            rich: true,
            // المؤشر داخل خيار يُبقي أدوات الفقرة نفسها ظاهرة.
            onFocus: (text, focused) => editor.setActive(
              ActiveField(
                item.id,
                text,
                (v) => editor.setOption(item, index, v),
              ),
              focused: focused,
            ),
            onChanged: (v) => editor.setOption(item, index, v),
            style: TextStyle(fontSize: 16, height: 1.6, color: AppColors.ink),
            decoration: bareDecoration(hint ?? 'الخيار ${index + 1}'),
          ),
        ),
      ],
    ),
  );
}
