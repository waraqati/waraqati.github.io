import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/arabic_text.dart';
import '../../models/exam.dart';
import '../../models/subject.dart';
import '../../state/papers_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/pickers.dart';
import 'subject_look.dart';

enum _SaveState { saved, saving, failed }

/// معلومات الورقة مع حفظ تلقائي. محرر الأسئلة يُضاف هنا في المرحلة 3.
class PaperScreen extends StatefulWidget {
  const PaperScreen({super.key, required this.paper});

  final ExamDraft paper;

  @override
  State<PaperScreen> createState() => _PaperScreenState();
}

class _PaperScreenState extends State<PaperScreen> {
  late final PapersStore _store = context.read<PapersStore>();
  late final AppLifecycleListener _lifecycle;
  late final TextEditingController _title = TextEditingController(
    text: _paper.title,
  );
  late final TextEditingController _school = TextEditingController(
    text: _paper.school,
  );
  late final TextEditingController _teacher = TextEditingController(
    text: _paper.teacher,
  );
  late final TextEditingController _duration = TextEditingController(
    text: _paper.duration,
  );
  Timer? _timer;
  _SaveState _state = _SaveState.saved;

  ExamDraft get _paper => widget.paper;

  @override
  void initState() {
    super.initState();
    // إن خرج المدرس من التطبيق قبل انتهاء المهلة نحفظ فوراً.
    _lifecycle = AppLifecycleListener(onInactive: _flush, onHide: _flush);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
      // بعد إزالة الشاشة، كي لا نحدّث الواجهة أثناء تفكيكها.
      Future<void>.microtask(() => _store.save(_paper));
    }
    for (final field in [_title, _school, _teacher, _duration]) {
      field.dispose();
    }
    super.dispose();
  }

  void _changed(VoidCallback change) {
    setState(() {
      change();
      _state = _SaveState.saving;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), _save);
  }

  void _flush() {
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
      _save();
    }
  }

  Future<void> _save() async {
    final ok = await _store.save(_paper);
    if (!mounted || (_timer?.isActive ?? false)) return;
    setState(() => _state = ok ? _SaveState.saved : _SaveState.failed);
  }

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(_paper.subject);
    final light = look.onColor == Colors.white;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: look.color,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    BackButton(color: look.onColor),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _paper.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: look.onColor,
                            ),
                          ),
                          Text(
                            switch (_state) {
                              _SaveState.saved => 'محفوظ على الجهاز',
                              _SaveState.saving => 'جارٍ الحفظ…',
                              _SaveState.failed => 'تعذّر الحفظ',
                            },
                            style: TextStyle(fontSize: 13, color: look.onColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
              Expanded(
                child: Material(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      24,
                      20,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [CenteredBody(child: _form(look))],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form(SubjectLook look) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'معلومات الورقة',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 16),
      _Field(
        label: 'عنوان الورقة',
        controller: _title,
        onChanged: (v) => _changed(() => _paper.title = v),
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
          if (value != null && mounted) {
            _changed(() => _paper.kind = value);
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
          if (value != null && mounted) {
            _changed(() => _paper.subject = value);
          }
        },
      ),
      _Pick(
        label: 'الصف',
        value: _paper.grade.isEmpty ? 'اختر الصف' : _paper.grade,
        onTap: () async {
          final value = await pickGrade(context, _paper.grade);
          if (value != null && mounted) {
            _changed(() => _paper.grade = value);
          }
        },
      ),
      _Field(
        label: 'المدرسة',
        controller: _school,
        onChanged: (v) => _changed(() => _paper.school = v),
      ),
      _Field(
        label: 'اسم المدرّس',
        controller: _teacher,
        onChanged: (v) => _changed(() => _paper.teacher = v),
      ),
      _Field(
        label: 'الزمن',
        hint: 'مثل: ساعة واحدة',
        controller: _duration,
        onChanged: (v) => _changed(() => _paper.duration = v),
      ),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.tint,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'الورقة مجهّزة على ${questionsCount(_paper.questions.length)}. '
          'كتابة الأسئلة قيد البناء.',
          style: const TextStyle(height: 1.8, color: AppColors.muted),
        ),
      ),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.next,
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
