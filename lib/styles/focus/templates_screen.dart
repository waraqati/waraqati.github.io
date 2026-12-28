import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/arabic_text.dart';
import '../../models/exam.dart';
import '../../models/paper_templates.dart';
import '../../models/subject.dart';
import '../../state/papers_store.dart';
import '../../state/templates_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/notify.dart';
import '../../widgets/pickers.dart';
import 'paper_screen.dart';
import 'subject_look.dart';

/// القوالب الجاهزة و«قوالبي».
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final mine = context.watch<TemplatesStore>().all;
    return Scaffold(
      appBar: AppBar(title: const Text('قوالب')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          CenteredBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Heading('قوالبي'),
                if (mine.isEmpty)
                  Text(
                    'افتح أي ورقة، واضغط النقاط الثلاث بجانب درجة السؤال، ثم «حفظها كقالب». '
                    'يبقى تقسيمها وشكلها بلا نصوص الأسئلة.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.7,
                      color: AppColors.muted,
                    ),
                  ),
                for (final template in mine)
                  _MineTile(key: ValueKey(template.id), template: template),
                const _Heading('جاهزة'),
                LayoutBuilder(
                  builder: (context, box) {
                    final columns = (box.maxWidth / 190).ceil().clamp(2, 4);
                    final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 16,
                      children: [
                        for (final template in paperTemplates)
                          SizedBox(
                            width: width,
                            child: _ReadyCard(template: template),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
    ),
  );
}

class _ReadyCard extends StatelessWidget {
  const _ReadyCard({required this.template});

  final PaperTemplate template;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => _use(
      context,
      name: template.name,
      note: template.note,
      image: template.id,
      paper: template.build(),
      subjects: template.subjects,
      look: template.look,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Thumb(template.id),
        const SizedBox(height: 8),
        Text(
          template.name,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          template.note,
          style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.muted),
        ),
      ],
    ),
  );
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.id);

  final String id;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 595 / 842,
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.line, width: 1.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          'assets/templates/$id.png',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class _MineTile extends StatelessWidget {
  const _MineTile({super.key, required this.template});

  final ExamDraft template;

  Future<void> _rename(BuildContext context) async {
    final store = context.read<TemplatesStore>();
    final text = TextEditingController(text: template.title);
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('اسم القالب'),
        content: TextField(
          controller: text,
          autofocus: true,
          onSubmitted: (v) => Navigator.of(dialog).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(text.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await store.rename(template, name);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final store = context.read<TemplatesStore>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف القالب؟'),
        content: const Text('الأوراق التي أنشأتها منه تبقى.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (sure == true) await store.delete(template);
  }

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(template.subject);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minTileHeight: 64,
        tileColor: AppColors.tint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        leading: Icon(Icons.description_outlined, color: look.accent),
        title: Text(template.displayTitle),
        subtitle: Text(
          '${template.subject.label}، ${questionsCount(template.questions.length)}',
          style: TextStyle(color: AppColors.muted),
        ),
        trailing: PopupMenuButton<bool>(
          tooltip: 'خيارات القالب',
          onSelected: (rename) => rename ? _rename(context) : _delete(context),
          itemBuilder: (_) => const [
            PopupMenuItem(value: true, child: Text('تغيير الاسم')),
            PopupMenuItem(value: false, child: Text('حذف')),
          ],
        ),
        onTap: () => _use(
          context,
          name: template.displayTitle,
          note: 'من أوراقك، بتقسيمها وشكلها',
          paper: template,
          subjects: const [],
          look: true,
        ),
      ),
    );
  }
}

Future<void> _use(
  BuildContext context, {
  required String name,
  required String note,
  required ExamDraft paper,
  required List<Subject> subjects,
  required bool look,
  String? image,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  backgroundColor: AppColors.surface,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => _UseSheet(
    name: name,
    note: note,
    paper: paper,
    subjects: subjects,
    look: look,
    image: image,
  ),
);

/// المادة والصف ثم تُفتح الورقة جاهزة للكتابة.
class _UseSheet extends StatefulWidget {
  const _UseSheet({
    required this.name,
    required this.note,
    required this.paper,
    required this.subjects,
    required this.look,
    required this.image,
  });

  final String name;
  final String note;
  final ExamDraft paper;
  final List<Subject> subjects;
  final bool look;
  final String? image;

  @override
  State<_UseSheet> createState() => _UseSheetState();
}

class _UseSheetState extends State<_UseSheet> {
  late Subject _subject = widget.paper.subject;
  late String _grade = widget.paper.grade.isEmpty
      ? context.read<PapersStore>().lastGrade
      : widget.paper.grade;
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final paper = await context.read<PapersStore>().createFrom(
      widget.paper,
      subject: _subject,
      grade: _grade,
      look: widget.look,
    );
    if (!mounted) return;
    if (paper == null) {
      setState(() => _busy = false);
      notify(context, 'تعذّر الحفظ. قد تكون مساحة التخزين ممتلئة.');
      return;
    }
    navigator
      ..pop()
      ..pushReplacement(
        MaterialPageRoute<void>(builder: (_) => PaperScreen(paper: paper)),
      );
  }

  Widget _row(String title, String value, VoidCallback? onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    minTileHeight: 56,
    title: Text(title),
    subtitle: Text(value, style: TextStyle(color: AppColors.primary)),
    trailing: onTap == null ? null : const Icon(Icons.expand_more),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.name,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          widget.note,
          style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.muted),
        ),
        if (widget.image case final image?) ...[
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).height * 0.42).clamp(
                160.0,
                420.0,
              ),
              child: _Thumb(image),
            ),
          ),
        ],
        const SizedBox(height: 4),
        _row(
          'المادة',
          _subject.fullName,
          widget.subjects.length == 1
              ? null
              : () async {
                  final value = await pickOne<Subject>(
                    context,
                    title: 'المادة',
                    values: widget.subjects.isEmpty
                        ? Subject.values
                        : widget.subjects,
                    label: (s) => s.fullName,
                    current: _subject,
                  );
                  if (value != null && mounted) {
                    setState(() => _subject = value);
                  }
                },
        ),
        _row('الصف', _grade, () async {
          final value = await pickGrade(context, _grade);
          if (value != null && mounted) setState(() => _grade = value);
        }),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _busy ? null : _start,
          child: const Text('ابدأ من هذا القالب'),
        ),
      ],
    ),
  );
}
