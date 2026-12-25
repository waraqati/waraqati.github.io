import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/appearance.dart';
import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/paper_editor.dart';
import '../../state/papers_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/palm_mark.dart';
import '../paper/paper_canvas.dart';
import '../ui_style.dart';
import 'branch_sheet.dart';
import 'editor_bars.dart';
import 'paper_settings_screen.dart';
import 'preview_screen.dart';
import 'question_view.dart';
import 'subject_look.dart';

enum _QuestionAction { marks, earlier, later, duplicate, delete }

/// محرر نمط التركيز: سؤال واحد ظاهر في كل مرة.
class PaperScreen extends StatefulWidget {
  const PaperScreen({super.key, required this.paper});

  final ExamDraft paper;

  @override
  State<PaperScreen> createState() => _PaperScreenState();
}

class _PaperScreenState extends State<PaperScreen> {
  late final PaperEditor _editor = PaperEditor(
    context.read<PapersStore>(),
    widget.paper,
  );
  late final AppLifecycleListener _lifecycle;

  /// داخل لون المادة، لتأخذه النوافذ المنبثقة أيضاً.
  final GlobalKey _inside = GlobalKey();

  @override
  void initState() {
    super.initState();
    // إن خرج المدرس من التطبيق قبل انتهاء المهلة نحفظ فوراً.
    _lifecycle = AppLifecycleListener(
      onInactive: _editor.flush,
      onHide: _editor.flush,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _editor.dispose();
    super.dispose();
  }

  /// يتبع لون المادة حتى لو تغيّرت من إعدادات الورقة.
  Widget _themed(Widget child) => ListenableBuilder(
    listenable: _editor,
    builder: (_, _) =>
        SubjectTheme(subject: _editor.paper.subject, child: child),
  );

  void _openInfo([PaperSection open = PaperSection.info]) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _themed(
            PaperSettingsScreen(
              editor: _editor,
              open: open,
              onPreview: _openPreview,
            ),
          ),
        ),
      );

  void _openPreview() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _themed(PreviewScreen(editor: _editor)),
      ),
    );
  }

  Future<void> _editMarks() => showDialog<void>(
    context: _inside.currentContext!,
    builder: (dialog) {
      final id = _editor.question.id;
      return AlertDialog(
        title: const Text('درجة السؤال'),
        content: MarksField(
          label: 'الدرجة',
          value: _editor.question.marks,
          autofocus: true,
          onDone: () => Navigator.of(dialog).pop(),
          onChanged: (v) => _editor.edit(
            field: '$id.marks',
            () => _editor.question.marks = v,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('تم'),
          ),
        ],
      );
    },
  );

  void _run(_QuestionAction action) {
    switch (action) {
      case _QuestionAction.marks:
        _editMarks();
      case _QuestionAction.earlier:
        _editor.moveQuestion(-1);
      case _QuestionAction.later:
        _editor.moveQuestion(1);
      case _QuestionAction.duplicate:
        _editor.duplicateQuestion();
      case _QuestionAction.delete:
        _editor.deleteQuestion();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('حُذف السؤال. اضغط سهم التراجع لاسترجاعه.'),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) =>
      _themed(Builder(key: _inside, builder: _screen));

  Widget _screen(BuildContext context) => ListenableBuilder(
    listenable: _editor,
    builder: (context, _) {
      final look = SubjectLook.of(_editor.paper.subject);
      final light = look.light;
      final question = _editor.question;
      final paperStyle = context.watch<Appearance>().style == UiStyle.paper;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: look.color,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _TopBar(
                  editor: _editor,
                  look: look,
                  onInfo: _openInfo,
                  onPreview: _openPreview,
                ),
                QuestionTabs(editor: _editor, look: look),
                Expanded(
                  child: Material(
                    color: AppColors.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Expanded(
                          child: paperStyle
                              ? PaperCanvas(
                                  editor: _editor,
                                  onInfo: () => _openInfo(PaperSection.header),
                                  onFooter: () =>
                                      _openInfo(PaperSection.footer),
                                  onMarks: _editMarks,
                                  menu: _menu(),
                                )
                              : PalmBackdrop(
                                  strength: 0.05,
                                  child: ListView(
                                    key: PageStorageKey(question.id),
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      16,
                                      20,
                                      24,
                                    ),
                                    children: [
                                      CenteredBody(
                                        child: QuestionView(
                                          key: ValueKey(question.id),
                                          editor: _editor,
                                          onMarks: _editMarks,
                                          menu: _menu(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                        EditorBar(editor: _editor),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _menu() {
    final last = _editor.paper.questions.length - 1;
    return PopupMenuButton<_QuestionAction>(
      tooltip: 'خيارات السؤال',
      icon: Icon(Icons.more_vert, color: AppColors.muted),
      onSelected: _run,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: _QuestionAction.marks,
          child: Text('درجة السؤال'),
        ),
        const PopupMenuItem(
          value: _QuestionAction.duplicate,
          child: Text('نسخ السؤال'),
        ),
        if (_editor.index > 0)
          const PopupMenuItem(
            value: _QuestionAction.earlier,
            child: Text('تقديم السؤال'),
          ),
        if (_editor.index < last)
          const PopupMenuItem(
            value: _QuestionAction.later,
            child: Text('تأخير السؤال'),
          ),
        const PopupMenuItem(
          value: _QuestionAction.delete,
          child: Text('حذف السؤال'),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.editor,
    required this.look,
    required this.onInfo,
    required this.onPreview,
  });

  final PaperEditor editor;
  final SubjectLook look;
  final VoidCallback onInfo;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final failed = editor.saveState == SaveState.failed;
    final total = editor.totalMarks;
    Widget travel(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      color: look.onColor,
      disabledColor: look.onColor.withValues(alpha: 0.35),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
      onPressed: onTap,
      icon: Icon(icon),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          const SizedBox(width: 4),
          BackButton(color: look.onColor),
          Expanded(
            child: Tooltip(
              message: 'إعدادات الورقة',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: failed ? editor.retrySave : onInfo,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              editor.paper.displayTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: look.onColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: look.onColor,
                          ),
                        ],
                      ),
                      Text(
                        [
                          switch (editor.saveState) {
                            SaveState.saved => 'محفوظ على الجهاز',
                            SaveState.saving => 'جارٍ الحفظ…',
                            SaveState.failed => 'تعذّر الحفظ، اضغط للمحاولة',
                          },
                          if (total > 0 && !failed)
                            'المجموع ${formatNumber(total)}',
                        ].join('، '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: look.onColor),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          travel(Icons.undo, 'تراجع', editor.canUndo ? editor.undo : null),
          // يظهر عند الحاجة فقط، ليبقى مكان لاسم الورقة.
          if (editor.canRedo) travel(Icons.redo, 'إعادة', editor.redo),
          Tooltip(
            message: 'معاينة وطباعة',
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: look.onColor,
                foregroundColor: look.onButton,
              ),
              onPressed: onPreview,
              child: const Text('معاينة', maxLines: 1),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}
