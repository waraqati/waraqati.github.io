import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/subject.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/pickers.dart';

/// معلومات الورقة. التعديل هنا يدخل في التراجع والحفظ التلقائي للورقة.
class PaperInfoScreen extends StatelessWidget {
  const PaperInfoScreen({super.key, required this.editor});

  final PaperEditor editor;

  // تُقرأ كل مرة، لأن التراجع يستبدل كائن الورقة.
  ExamDraft get _paper => editor.paper;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('معلومات الورقة')),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        CenteredBody(
          child: ListenableBuilder(
            listenable: editor,
            builder: (context, _) => _form(context),
          ),
        ),
      ],
    ),
  );

  Widget _form(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Field(
        label: 'عنوان الورقة',
        value: _paper.title,
        onChanged: (v) =>
            editor.edit(field: 'info.title', () => _paper.title = v),
      ),
      _Pick(
        label: 'نوع الورقة',
        value: _paper.kind.label,
        onTap: () async {
          final value = await pickOne<PaperKind>(
            context,
            title: 'نوع الورقة',
            values: PaperKind.values,
            label: (kind) => kind.label,
            current: _paper.kind,
          );
          if (value != null && context.mounted) {
            editor.edit(() => _paper.kind = value);
          }
        },
      ),
      _Pick(
        label: 'المادة',
        value: _paper.subject.fullName,
        onTap: () async {
          final value = await pickOne<Subject>(
            context,
            title: 'المادة',
            values: Subject.values,
            label: (subject) => subject.fullName,
            current: _paper.subject,
          );
          if (value != null && context.mounted) {
            editor.edit(() => _paper.subject = value);
          }
        },
      ),
      _Pick(
        label: 'الصف',
        value: _paper.grade.isEmpty ? 'اختر الصف' : _paper.grade,
        onTap: () async {
          final value = await pickGrade(context, _paper.grade);
          if (value != null && context.mounted) {
            editor.edit(() => _paper.grade = value);
          }
        },
      ),
      _Field(
        label: 'المدرسة',
        value: _paper.school,
        onChanged: (v) =>
            editor.edit(field: 'info.school', () => _paper.school = v),
      ),
      _Field(
        label: 'اسم المدرّس',
        value: _paper.teacher,
        onChanged: (v) =>
            editor.edit(field: 'info.teacher', () => _paper.teacher = v),
      ),
      _Field(
        label: 'الزمن',
        hint: 'مثل: ساعة واحدة',
        value: _paper.duration,
        onChanged: (v) =>
            editor.edit(field: 'info.duration', () => _paper.duration = v),
      ),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: BoundField(
      value: value,
      onChanged: onChanged,
      decoration: _decoration(label, hint),
    ),
  );
}

class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          FocusScope.of(context).unfocus();
          onTap();
        },
        child: InputDecorator(
          decoration: _decoration(
            label,
            null,
          ).copyWith(suffixIcon: const Icon(Icons.expand_more)),
          child: Text(value, style: const TextStyle(fontSize: 16)),
        ),
      ),
    ),
  );
}

InputDecoration _decoration(String label, String? hint) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(color: AppColors.muted),
);
