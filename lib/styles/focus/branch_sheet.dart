import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import 'typing_bar.dart';

/// أنواع الفروع المعروضة. الآيات تُدرج داخل أي نص، فلا نوع مستقلاً لها.
const List<BranchType> kBasicTypes = [
  BranchType.choice,
  BranchType.trueFalse,
  BranchType.fillBlank,
  BranchType.explain,
  BranchType.problem,
  BranchType.matching,
  BranchType.table,
  BranchType.poem,
  BranchType.passage,
  BranchType.free,
];

/// أدوات فرع واحد: نوعه وصيغته وأسطر الإجابة.
Future<void> showBranchSheet(
  BuildContext context,
  PaperEditor editor,
  String branchId,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheet) => ListenableBuilder(
      listenable: editor,
      builder: (sheet, _) {
        final branch = editor.branch(branchId);
        return branch == null
            ? const SizedBox.shrink()
            : _BranchTools(editor: editor, branch: branch);
      },
    ),
  );
}

class _BranchTools extends StatelessWidget {
  const _BranchTools({required this.editor, required this.branch});

  final PaperEditor editor;
  final Branch branch;

  Widget _field({
    required String name,
    required String value,
    required ValueChanged<String> write,
    required InputDecoration decoration,
    required TextDirection? direction,
    String? placeholder,
  }) {
    final id = '${branch.id}.$name';
    void save(String v) => editor.edit(field: id, () => write(v));
    return _Gap(
      key: ValueKey(id),
      child: BoundField(
        value: value,
        rich: true,
        textDirection: direction,
        requestFocus: editor.focusRequest == id,
        onFocus: (text, focused) => editor.setActive(
          ActiveField(id, text, save, inSheet: true, placeholder: placeholder),
          focused: focused,
        ),
        onChanged: save,
        decoration: decoration,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typing = editor.active?.inSheet ?? false;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ثابت، ليبقى زر الإنهاء ظاهراً مع الكيبورد.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _title(context),
          ),
          Flexible(child: _options(context)),
          // تنسيق صيغة السؤال من مكانها، بالأدوات نفسها.
          if (typing)
            SafeArea(
              top: false,
              child: TextFieldTapRegion(child: TypingBar(editor: editor)),
            ),
        ],
      ),
    );
  }

  Widget _title(BuildContext context) {
    final branches = editor.question.branches;
    final letter = ExamLabels.of(editor.paper).letter(branches.indexOf(branch));
    return Row(
      children: [
        Expanded(
          child: Text(
            branches.length > 1
                ? '${say('الفرع', 'Branch')} $letter'
                : say('خيارات السؤال', 'Question options'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(say('تم', 'Done')),
        ),
      ],
    );
  }

  Widget _options(BuildContext context) {
    final labels = ExamLabels.of(editor.paper);
    final branches = editor.question.branches;
    final index = branches.indexOf(branch);
    final type = branch.type;
    final direction = labels.english ? TextDirection.ltr : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in {...kBasicTypes, type})
                ChoiceChip(
                  label: Text(t.label),
                  selected: t == type,
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  selectedColor: accentOf(context),
                  labelStyle: TextStyle(
                    fontFamily: 'Alexandria',
                    color: t == type ? AppColors.onPrimary : AppColors.ink,
                  ),
                  onSelected: (_) => editor.edit(() => branch.type = t),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (type != BranchType.free)
            _field(
              name: 'prompt',
              value: branch.prompt,
              // يُطلب بالمعرّف لأن التراجع يستبدل كائنات الورقة.
              write: (v) => editor.branch(branch.id)?.prompt = v,
              direction: direction,
              placeholder: labels.defaultPrompt(type),
              decoration: InputDecoration(
                labelText: say('صيغة السؤال', 'Instruction'),
                hintText: labels.defaultPrompt(type),
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
          if (type == BranchType.fillBlank)
            _field(
              name: 'words',
              value: branch.givenWords,
              write: (v) => editor.branch(branch.id)?.givenWords = v,
              direction: direction,
              decoration: InputDecoration(
                labelText: say(
                  'كلمات معطاة (اختياري)',
                  'Given words (optional)',
                ),
              ),
            ),
          if (type == BranchType.choice)
            _Stepper(
              label: say('عدد الخيارات', 'Number of choices'),
              value: branch.optionCount,
              min: 2,
              max: Branch.maxOptions,
              onChanged: (v) => editor.edit(() => branch.optionCount = v),
            ),
          if (type == BranchType.table) ...[
            _Stepper(
              label: say('عدد الأعمدة', 'Columns'),
              value: branch.optionCount,
              min: 2,
              max: Branch.maxOptions,
              onChanged: (v) => editor.edit(() => branch.optionCount = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(say('الصف الأول عناوين', 'First row is a heading')),
              value: branch.headerRow,
              onChanged: (v) => editor.edit(() => branch.headerRow = v),
            ),
          ],
          if (type == BranchType.matching) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(say('خلط العمود الثاني', 'Shuffle column B')),
              subtitle: Text(
                say(
                  'اكتب كل زوج صحيحاً، والتطبيق يخلط الطباعة',
                  'Type correct pairs; the printout is shuffled',
                ),
              ),
              value: branch.mix != 0,
              onChanged: (v) => editor.edit(() => branch.mix = v ? 1 : 0),
            ),
            if (branch.mix != 0)
              _Row(
                icon: Icons.shuffle,
                label: say('خلطة أخرى', 'Shuffle again'),
                onTap: () => editor.edit(() => branch.mix++),
              ),
          ],
          if (type.hasAnswerLines)
            _Stepper(
              label: say('أسطر الإجابة لكل فقرة', 'Answer lines per item'),
              value: branch.answerLines,
              min: 0,
              max: Branch.maxAnswerLines,
              onChanged: (v) => editor.edit(() => branch.setAllLines(v)),
            ),
          if (branches.length > 1) ...[
            const Divider(height: 24),
            if (index > 0)
              _Row(
                icon: Icons.arrow_upward,
                label: say('نقل الفرع لأعلى', 'Move branch up'),
                onTap: () => editor.moveBranch(branch.id, -1),
              ),
            if (index < branches.length - 1)
              _Row(
                icon: Icons.arrow_downward,
                label: say('نقل الفرع لأسفل', 'Move branch down'),
                onTap: () => editor.moveBranch(branch.id, 1),
              ),
            _Row(
              icon: Icons.delete_outline,
              label: say('حذف الفرع', 'Delete branch'),
              onTap: () {
                Navigator.of(context).pop();
                editor.deleteBranch(branch.id);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 14), child: child);
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    minTileHeight: 48,
    leading: Icon(icon, color: accentOf(context)),
    title: Text(label),
    onTap: onTap,
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
      IconButton.filledTonal(
        tooltip: '${say('إنقاص', 'Fewer')} $label',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value > min ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      SizedBox(
        width: 44,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton.filledTonal(
        tooltip: '${say('زيادة', 'More')} $label',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value < max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// حقل درجة يقبل الأرقام العربية والإنكليزية والكسور.
class MarksField extends StatefulWidget {
  const MarksField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.onDone,
  });

  final String label;
  final double? value;
  final ValueChanged<double?> onChanged;
  final String? hint;
  final VoidCallback? onDone;

  @override
  State<MarksField> createState() => _MarksFieldState();
}

class _MarksFieldState extends State<MarksField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value == null ? '' : formatNumber(widget.value!),
  );
  bool _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed(String input) {
    final empty = input.trim().isEmpty;
    final value = parseNumber(input);
    setState(() => _wrong = !empty && value == null);
    if (!_wrong) widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: _changed,
    onSubmitted: (_) => widget.onDone?.call(),
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint ?? say('مثل: 20', 'e.g. 20'),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      errorText: _wrong
          ? say('اكتب رقماً أكبر من صفر', 'Type a number above zero')
          : null,
    ),
  );
}
