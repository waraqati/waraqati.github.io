import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/arabic_text.dart';
import '../../models/exam.dart';
import '../../models/subject.dart';
import '../../state/papers_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/notify.dart';
import '../../widgets/palm_mark.dart';
import '../../widgets/pickers.dart';
import 'paper_screen.dart';
import 'subject_look.dart';

/// «أريد امتحاناً شهرياً في الفيزياء للصف … فيه 5 أسئلة».
class NewPaperScreen extends StatefulWidget {
  const NewPaperScreen({super.key, required this.subject});

  final Subject subject;

  @override
  State<NewPaperScreen> createState() => _NewPaperScreenState();
}

class _NewPaperScreenState extends State<NewPaperScreen> {
  late Subject _subject = widget.subject;
  late String _grade = context.read<PapersStore>().lastGrade;
  PaperKind _kind = PaperKind.monthly;
  int _questions = 5;
  late double _total = context.read<PapersStore>().lastTotal;
  bool _busy = false;

  Future<void> _pickKind() async {
    final value = await pickOne<PaperKind>(
      context,
      title: 'نوع الورقة',
      values: PaperKind.values,
      label: (kind) => kind.label,
      current: _kind,
    );
    if (value == null || !mounted) return;
    setState(() {
      // المراجعة بلا درجة عادة، والامتحان بدرجته السابقة.
      if (value == PaperKind.review) {
        _total = 0;
      } else if (_kind == PaperKind.review && _total == 0) {
        _total = context.read<PapersStore>().lastTotal;
      }
      _kind = value;
    });
  }

  Future<void> _pickSubject() async {
    final value = await pickOne<Subject>(
      context,
      title: 'المادة',
      values: Subject.values,
      label: (subject) => subject.fullName,
      current: _subject,
    );
    if (value != null && mounted) setState(() => _subject = value);
  }

  Future<void> _pickGrade() async {
    final value = await pickGrade(context, _grade);
    if (value != null && mounted) setState(() => _grade = value);
  }

  Future<void> _pickQuestions() async {
    final value = await pickOne<int>(
      context,
      title: 'عدد الأسئلة',
      values: [for (var i = 1; i <= 10; i++) i],
      label: questionsCount,
      current: _questions,
    );
    if (value != null && mounted) setState(() => _questions = value);
  }

  Future<void> _pickTotal() async {
    final value = await pickTotal(context, _total);
    if (value != null && mounted) setState(() => _total = value);
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    final paper = await context.read<PapersStore>().create(
      subject: _subject,
      kind: _kind,
      grade: _grade,
      questions: _questions,
      total: _total == 0 ? null : _total,
    );
    if (!mounted) return;
    if (paper == null) {
      setState(() => _busy = false);
      notify(context, 'تعذّر الحفظ. قد تكون مساحة التخزين ممتلئة.');
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => PaperScreen(paper: paper)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(_subject);
    final light = look.light;
    Widget word(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(fontSize: 28, height: 1.5, color: look.onColor),
      ),
    );
    Widget choice(String text, VoidCallback onTap) => Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: look.onColor, width: 3)),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 28,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: look.onColor,
              ),
            ),
          ),
        ),
      ),
    );

    return SubjectTheme(
      subject: _subject,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: look.color,
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: CenteredBody(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60),
                      backgroundColor: look.onColor,
                      foregroundColor: look.onButton,
                      textStyle: const TextStyle(
                        fontFamily: 'Alexandria',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _start,
                    child: const Text('ابدأ الورقة'),
                  ),
                ),
              ),
            ),
          ),
          body: PalmBackdrop(
            color: look.onColor,
            strength: 0.1,
            child: SafeArea(
              child: SingleChildScrollView(
                child: CenteredBody(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Transform.translate(
                          offset: const Offset(12, 0),
                          child: BackButton(color: look.onColor),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 9,
                          runSpacing: 4,
                          children: [
                            word('أريد'),
                            choice(_kind.phrase, _pickKind),
                            word('في'),
                            choice(_subject.fullName, _pickSubject),
                            word('للصف'),
                            choice(_grade, _pickGrade),
                            word(_kind.containing),
                            choice(questionsCount(_questions), _pickQuestions),
                            word(
                              _kind == PaperKind.review ? 'ودرجتها' : 'ودرجته',
                            ),
                            choice(totalLabel(_total), _pickTotal),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'اضغط أي كلمة تحتها خط لتغييرها.',
                          style: TextStyle(fontSize: 15, color: look.onColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
