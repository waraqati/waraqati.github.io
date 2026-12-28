import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../math/equations.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import 'branch_sheet.dart';
import 'equation_flow.dart';
import 'image_flow.dart';
import 'subject_look.dart';
import 'typing_bar.dart';

/// تبويبات الأسئلة: س1 س2 … ثم «+».
class QuestionTabs extends StatelessWidget {
  const QuestionTabs({super.key, required this.editor, required this.look});

  final PaperEditor editor;
  final SubjectLook look;

  @override
  Widget build(BuildContext context) {
    final labels = ExamLabels.of(editor.paper);
    final palette = AppColors.palette;
    final resting = palette.dark
        ? Color.lerp(look.color, Colors.black, 0.35)!
        : palette.calm
        ? Color.lerp(look.color, look.onColor, 0.1)!
        : Color.lerp(look.color, Colors.black, 0.22)!;
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        children: [
          for (var i = 0; i < editor.paper.questions.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: _Tab(
                key: ValueKey(editor.paper.questions[i].id),
                label: labels.question(i),
                name: '${say('السؤال', 'Question')} ${i + 1}',
                selected: i == editor.index,
                color: resting,
                onColor: look.onColor,
                onTap: () => editor.show(i),
              ),
            ),
          IconButton(
            tooltip: say('سؤال جديد', 'New question'),
            color: look.onColor,
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: editor.addQuestion,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.name,
    required this.selected,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  final String label;
  final String name;
  final bool selected;
  final Color color;
  final Color onColor;
  final VoidCallback onTap;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  @override
  void initState() {
    super.initState();
    if (widget.selected) _reveal();
  }

  @override
  void didUpdateWidget(_Tab old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.selected,
    label: widget.name,
    excludeSemantics: true,
    child: Material(
      color: widget.selected ? AppColors.surface : widget.color,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: widget.selected ? 92 : 58,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: widget.selected ? AppColors.ink : widget.onColor,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// الشريط السفلي: إدراج فرع، أو أدوات الكتابة.
class EditorBar extends StatelessWidget {
  const EditorBar({super.key, required this.editor});

  final PaperEditor editor;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: editor.active?.inSheet ?? true
        ? _InsertBar(editor: editor)
        // يمنع فقدان المؤشر عند ضغط أزرار الشريط.
        : TextFieldTapRegion(child: TypingBar(editor: editor)),
  );
}

class _InsertBar extends StatelessWidget {
  const _InsertBar({required this.editor});

  final PaperEditor editor;

  Future<void> _more(BuildContext context) async {
    const equation = 'equation';
    const verse = 'verse';
    const image = 'image';
    const shape = 'shape';
    final subject = editor.paper.subject;
    final value = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _MoreSheet([
        (BranchType.table, _iconOf(BranchType.table), BranchType.table.label),
        (shape, Icons.category_outlined, say('شكل هندسي', 'Shape')),
        (image, Icons.image_outlined, say('صورة', 'Image')),
        for (final type in kBasicTypes)
          if (type != BranchType.table) (type, _iconOf(type), type.label),
        // المواد التي لا تحتاجهما عادةً تجدهما هنا.
        if (!subject.usesQuran)
          (verse, Icons.menu_book_outlined, say('آية قرآنية', 'Quran verse')),
        if (!subject.usesMath)
          (equation, Icons.functions, say('معادلة رياضية', 'Equation')),
      ]),
    );
    if (value == BranchType.table && context.mounted) {
      await addTable(context, editor);
    } else if (value is BranchType) {
      editor.insertBranch(value);
    } else if (value == image && context.mounted) {
      await addImage(context, editor);
    } else if (value == shape && context.mounted) {
      await addShape(context, editor);
    } else if (value == equation && context.mounted) {
      await insertEquation(context, editor);
    } else if (value == verse && context.mounted) {
      await insertVerse(context, editor);
    }
  }

  @override
  Widget build(BuildContext context) {
    void add(BranchType type) => editor.insertBranch(type);
    return Align(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              if (editor.paper.subject.usesMath)
                _InsertButton(
                  icon: Icons.functions,
                  label: say('معادلة', 'Equation'),
                  onTap: () => insertEquation(context, editor),
                ),
              if (editor.paper.subject.usesQuran)
                _InsertButton(
                  icon: Icons.menu_book_outlined,
                  label: say('آية', 'Verse'),
                  onTap: () => insertVerse(context, editor),
                ),
              _InsertButton(
                icon: Icons.checklist_rtl,
                label: say('اختيار', 'Choice'),
                onTap: () => add(BranchType.choice),
              ),
              _InsertButton(
                icon: Icons.rule,
                label: say('صح وخطأ', 'True/False'),
                onTap: () => add(BranchType.trueFalse),
              ),
              _InsertButton(
                icon: Icons.more_horiz,
                label: say('فراغات', 'Blanks'),
                onTap: () => add(BranchType.fillBlank),
              ),
              _InsertButton(
                icon: Icons.question_mark,
                label: say('علّل', 'Reasons'),
                onTap: () => add(BranchType.explain),
              ),
              _InsertButton(
                icon: Icons.add,
                label: say('المزيد', 'More'),
                onTap: () => _more(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _iconOf(BranchType type) => switch (type) {
  BranchType.choice => Icons.checklist_rtl,
  BranchType.trueFalse => Icons.rule,
  BranchType.fillBlank => Icons.more_horiz,
  BranchType.explain => Icons.question_mark,
  BranchType.problem => Icons.calculate_outlined,
  BranchType.matching => Icons.compare_arrows,
  BranchType.table => Icons.table_chart_outlined,
  BranchType.poem => Icons.format_quote,
  BranchType.passage || BranchType.verse => Icons.article_outlined,
  BranchType.free => Icons.notes,
};

/// كل ما يُضاف، ظاهراً دفعة واحدة. يعيد القيمة المختارة.
class _MoreSheet extends StatelessWidget {
  const _MoreSheet(this.choices);

  final List<(Object value, IconData icon, String label)> choices;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text(
              say('إضافة', 'Add'),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: scale > 1.35 ? 2 : 3,
              mainAxisExtent: 44 + 44 * scale,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            children: [
              for (final (value, icon, label) in choices)
                Material(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 24, color: accentOf(context)),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InsertButton extends StatelessWidget {
  const _InsertButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: AppColors.tint,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 64,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 22, color: accentOf(context)),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
