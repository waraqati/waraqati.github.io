import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import '../../widgets/pickers.dart';
import 'branch_sheet.dart';
import 'subject_look.dart';

/// تبويبات الأسئلة: س1 س2 … ثم «+».
class QuestionTabs extends StatelessWidget {
  const QuestionTabs({super.key, required this.editor, required this.look});

  final PaperEditor editor;
  final SubjectLook look;

  @override
  Widget build(BuildContext context) {
    final labels = ExamLabels.of(editor.paper);
    final light = look.onColor == Colors.white;
    final resting = Color.lerp(
      look.color,
      light && look.color == AppColors.ink ? Colors.white : AppColors.ink,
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
      color: widget.selected ? Colors.white : widget.color,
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

/// الشريط السفلي: إدراج فرع، أو أدوات الفقرة أثناء الكتابة.
class EditorBar extends StatelessWidget {
  const EditorBar({super.key, required this.editor});

  final PaperEditor editor;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: editor.active == null
        ? _InsertBar(editor: editor)
        // يمنع فقدان المؤشر عند ضغط أزرار الشريط.
        : TextFieldTapRegion(child: _TypingBar(editor: editor)),
  );
}

class _InsertBar extends StatelessWidget {
  const _InsertBar({required this.editor});

  final PaperEditor editor;

  Future<void> _more(BuildContext context) async {
    final type = await pickOne<BranchType?>(
      context,
      title: 'إضافة فرع',
      values: kBasicTypes,
      label: (t) => t?.label ?? '',
      current: null,
    );
    if (type != null) editor.insertBranch(type);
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
                color: AppColors.tint,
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
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: color,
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
                  Icon(icon, size: 22, color: AppColors.ink),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: const TextStyle(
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

class _TypingBar extends StatelessWidget {
  const _TypingBar({required this.editor});

  final PaperEditor editor;

  /// يدرج نقاط الفراغ مكان المؤشر.
  void _insertBlank(Question item) {
    final text = editor.active!.text;
    const dots = ' .............. ';
    final all = text.text;
    final at = text.selection.isValid
        ? text.selection
        : TextSelection.collapsed(offset: all.length);
    text.value = TextEditingValue(
      text: all.replaceRange(at.start, at.end, dots),
      selection: TextSelection.collapsed(offset: at.start + dots.length),
    );
    editor.edit(() => item.text = text.text);
  }

  @override
  Widget build(BuildContext context) {
    final found = editor.findItem(editor.active?.id);
    Widget tool(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      color: Colors.white,
      disabledColor: Colors.white38,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onTap,
      icon: Icon(icon),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      constraints: const BoxConstraints(maxWidth: 520, minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          if (found case (final branch, final i)) ...[
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () =>
                          editor.addItem(branch, afterId: branch.items[i].id),
                      icon: const Icon(Icons.add),
                      label: const Text(
                        'فقرة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (branch.type == BranchType.fillBlank)
                    Flexible(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => _insertBlank(branch.items[i]),
                        child: const Text('فراغ', maxLines: 1),
                      ),
                    ),
                ],
              ),
            ),
            if (branch.items.length > 1) ...[
              tool(
                Icons.arrow_upward,
                'نقل الفقرة لأعلى',
                i > 0 ? () => editor.moveItem(branch.items[i].id, -1) : null,
              ),
              tool(
                Icons.arrow_downward,
                'نقل الفقرة لأسفل',
                i < branch.items.length - 1
                    ? () => editor.moveItem(branch.items[i].id, 1)
                    : null,
              ),
            ],
            tool(
              Icons.delete_outline,
              'حذف الفقرة',
              () => editor.deleteItem(branch.items[i].id),
            ),
          ] else
            const Spacer(),
          tool(
            Icons.keyboard_hide_outlined,
            'إنهاء الكتابة',
            () => FocusManager.instance.primaryFocus?.unfocus(),
          ),
        ],
      ),
    );
  }
}
