import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../math/equations.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import '../../widgets/pickers.dart';
import 'branch_sheet.dart';
import 'equation_flow.dart';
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
        : Color.lerp(
            look.color,
            look.color == AppColors.deepInk ? Colors.white : AppColors.deepInk,
            0.16,
          )!;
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
                name: 'السؤال ${i + 1}',
                selected: i == editor.index,
                color: resting,
                onColor: look.onColor,
                onTap: () => editor.show(i),
              ),
            ),
          IconButton(
            tooltip: 'سؤال جديد',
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
    // المواد التي لا تحتاج المعادلات عادةً تجدها هنا.
    const equation = 'equation';
    final value = await pickOne<Object>(
      context,
      title: 'إضافة',
      values: [...kBasicTypes, if (!editor.paper.subject.usesMath) equation],
      label: (v) => v is BranchType ? v.label : 'معادلة رياضية',
      current: '',
    );
    if (value is BranchType) {
      editor.insertBranch(value);
    } else if (value == equation && context.mounted) {
      await insertEquation(context, editor);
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
                  color: const Color(0xFF93CBFF),
                  icon: Icons.functions,
                  label: 'معادلة',
                  onTap: () => insertEquation(context, editor),
                ),
              _InsertButton(
                color: const Color(0xFFFFC02E),
                icon: Icons.checklist_rtl,
                label: 'اختيار',
                onTap: () => add(BranchType.choice),
              ),
              _InsertButton(
                color: const Color(0xFFC9EA52),
                icon: Icons.rule,
                label: 'صح وخطأ',
                onTap: () => add(BranchType.trueFalse),
              ),
              _InsertButton(
                color: const Color(0xFFF9B4DC),
                icon: Icons.more_horiz,
                label: 'فراغات',
                onTap: () => add(BranchType.fillBlank),
              ),
              _InsertButton(
                color: const Color(0xFFFF7A59),
                icon: Icons.question_mark,
                label: 'علّل',
                onTap: () => add(BranchType.explain),
              ),
              _InsertButton(
                icon: Icons.add,
                label: 'المزيد',
                onTap: () => _more(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InsertButton extends StatelessWidget {
  const _InsertButton({
    this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  /// null للزر المحايد.
  final Color? color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = color == null
        ? (AppColors.tint, AppColors.ink)
        : AppColors.palette.tone(color!, AppColors.deepInk);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: fill,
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
                    Icon(icon, size: 22, color: ink),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ink,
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
