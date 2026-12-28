import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../images/stored_image.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../screens/table_screen.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../../widgets/rich_label.dart';
import 'branch_sheet.dart';
import 'image_flow.dart';
import 'item_strip.dart';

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
    final marks = editor.scheme.question(question);
    return Directionality(
      textDirection: labels.english ? TextDirection.ltr : TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                // لا يختفي الحقل تحت يد من مسح العنوان ليكتب غيره.
                child:
                    question.isFree &&
                        editor.active?.id != '${question.id}.title'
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
                        decoration: bareDecoration(
                          say(
                            'عنوان السؤال (اختياري)',
                            'Question title (optional)',
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onMarks,
                child: Text(
                  marks == null
                      ? say('الدرجة', 'Marks')
                      : ExamLabels.of(editor.paper).marks(marks),
                ),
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
        // «-» تعني بلا صيغة مطبوعة، فيُعرض النوع.
        : branch.prompt.trim() == '-'
        ? branch.type.label
        : branch.prompt.trim();
    final marks = letter == null ? null : editor.scheme.branch(branch);
    final notes = [
      if (marks != null) ('', ExamLabels.of(editor.paper).marks(marks)),
      if (branch.type == BranchType.fillBlank &&
          branch.givenWords.trim().isNotEmpty)
        (say('الكلمات: ', 'Words: '), branch.givenWords.trim()),
      if (branch.type == BranchType.matching && branch.mix != 0)
        (
          '',
          say(
            'العمود الثاني يُخلط عند الطباعة',
            'Column B is shuffled when printed',
          ),
        ),
      // بقية الأنواع يظهر العدد تحت كل فقرة.
      if (branch.answerLines > 0 && branch.type == BranchType.poem)
        (say('أسطر الإجابة: ', 'Answer lines: '), '${branch.answerLines}'),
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
          if (branch.type == BranchType.table)
            _TableView(editor: editor, labels: labels, branch: branch)
          else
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
                label: Text(branch.type.addLabel),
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
    // كما يُطبع: النص الحر الأول هو السؤال، وما بعده نقاط مرقّمة.
    final question = editor.question;
    final stem =
        type == BranchType.free &&
        (question.branches.length > 1 || question.title.trim().isEmpty);
    final number = type == BranchType.passage
        ? 0
        : stem
        ? index
        : index + 1;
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
                  if (number > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: 6,
                        end: 10,
                      ),
                      child: Text(
                        '$number',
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
              if (type == BranchType.poem || type == BranchType.matching)
                _OptionView(
                  key: ValueKey('${item.id}.second'),
                  editor: editor,
                  item: item,
                  index: 0,
                  hint: type == BranchType.poem
                      ? say('العجز (الشطر الثاني)', 'Second half of the line')
                      : say(
                          'ما يطابقه في العمود الثاني',
                          'Its match in column B',
                        ),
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
              if (item.image case final image? when type.allowsImage)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Tooltip(
                      message: say('خيارات الصورة', 'Image options'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => showImageSheet(context, editor, item.id),
                        child: StoredImage(image, maxHeight: 130),
                      ),
                    ),
                  ),
                ),
              if (item.table case final table? when type.allowsImage)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Tooltip(
                    message: say('تعديل الجدول', 'Edit table'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => addTable(context, editor, itemId: item.id),
                      child: TablePreview(table),
                    ),
                  ),
                ),
              if (active)
                ItemStrip(editor: editor, branch: branch, item: item)
              else if (branch.linesOf(item) > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${say('أسطر الإجابة', 'Answer lines')}: ${branch.linesOf(item)}',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _hint(BranchType type) => switch (type) {
    BranchType.free => say('اكتب السؤال هنا…', 'Type the question here…'),
    BranchType.choice => say('نص السؤال', 'Question text'),
    BranchType.trueFalse => say('العبارة', 'Statement'),
    BranchType.fillBlank => say(
      'الجملة، وزر «فراغ» يضيف النقاط',
      'Sentence; "Blank" adds the dots',
    ),
    BranchType.problem => say('نص المسألة', 'Problem text'),
    BranchType.poem => say('الصدر (الشطر الأول)', 'First half of the line'),
    BranchType.matching => say('من العمود الأول', 'From column A'),
    BranchType.passage => say('اكتب النص أو القطعة', 'Type the passage'),
    _ => say('اكتب الفقرة', 'Type the item'),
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
            decoration: bareDecoration(
              hint ?? '${say('الخيار', 'Choice')} ${index + 1}',
            ),
          ),
        ),
      ],
    ),
  );
}

/// الجدول كما هو، وكل خلية حقل. الخلية الأولى نص الفقرة، والبقية خياراتها.
class _TableView extends StatelessWidget {
  const _TableView({
    required this.editor,
    required this.labels,
    required this.branch,
  });

  final PaperEditor editor;
  final ExamLabels labels;
  final Branch branch;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = branch.optionCount;
      // أضيق من ذلك لا يُكتب فيه، فيُمرَّر الجدول أفقياً.
      final cell = ((box.maxWidth - 2) / columns).clamp(112.0, 400.0);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Table(
            border: TableBorder.all(
              color: AppColors.line,
              width: 1.4,
              borderRadius: BorderRadius.circular(14),
            ),
            defaultColumnWidth: FixedColumnWidth(cell),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              for (final (row, item) in branch.items.indexed)
                TableRow(
                  key: ValueKey(item.id),
                  decoration: BoxDecoration(
                    color: editor.active?.id == item.id
                        ? AppColors.tint
                        : row == 0 && branch.headerRow
                        ? Color.lerp(AppColors.surface, accentOf(context), 0.14)
                        : AppColors.surface,
                  ),
                  children: [
                    for (var c = 0; c < columns; c++) _cell(item, row, c),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _cell(Question item, int row, int column) {
    void write(String v) => column == 0
        ? editor.edit(field: item.id, () => item.text = v)
        : editor.setOption(item, column - 1, v);
    final value = column == 0
        ? item.text
        : column - 1 < item.options.length
        ? item.options[column - 1]
        : '';
    final title = row == 0 && branch.headerRow;
    return Padding(
      key: ValueKey('${item.id}.cell$column'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: BoundField(
        value: value,
        multiline: true,
        rich: true,
        textDirection: labels.english ? TextDirection.ltr : TextDirection.rtl,
        requestFocus: column == 0 && editor.focusRequest == item.id,
        onFocus: (text, focused) => editor.setActive(
          ActiveField(item.id, text, write),
          focused: focused,
        ),
        onChanged: write,
        style: TextStyle(
          fontSize: 16,
          height: 1.5,
          fontWeight: title ? FontWeight.w700 : null,
          color: AppColors.ink,
        ),
        decoration: bareDecoration(title ? say('عنوان', 'Heading') : ''),
      ),
    );
  }
}
