import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/ui_lang.dart';
import '../../app/appearance.dart';
import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../state/cloud.dart';
import '../../state/paper_editor.dart';
import '../../state/papers_store.dart';
import '../../state/templates_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/notify.dart';
import '../../widgets/palm_mark.dart';
import '../paper/paper_canvas.dart';
import '../ui_style.dart';
import 'editor_bars.dart';
import 'paper_settings_screen.dart';
import 'marks_sheet.dart';
import 'preview_screen.dart';
import 'question_view.dart';
import 'subject_look.dart';

enum _QuestionAction {
  marks,
  earlier,
  later,
  duplicate,
  delete,
  saveCopy,
  template,
}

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
    _open++;
    _cloud.startEditing();
    // لا يُبلَّغ أحد أثناء البناء.
    WidgetsBinding.instance.addPostFrameCallback((_) => _language());
    _editor.addListener(_language);
    // إن خرج المدرس من التطبيق قبل انتهاء المهلة نحفظ فوراً.
    _lifecycle = AppLifecycleListener(
      onInactive: _editor.flush,
      onHide: _editor.flush,
    );
  }

  @override
  void dispose() {
    _editor.removeListener(_language);
    if (UiLang.english.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_open == 0) UiLang.english.value = false;
      });
    }
    _open--;
    _lifecycle.dispose();
    _editor.dispose();
    _cloud.stopEditing();
    super.dispose();
  }

  late final Cloud _cloud = context.read<Cloud>();

  /// كم ورقة مفتوحة الآن.
  static int _open = 0;
  bool _leaving = false;

  void _language() {
    if (mounted && !_leaving) {
      UiLang.english.value = _editor.paper.english;
    }
  }

  /// يتبع لون المادة حتى لو تغيّرت من إعدادات الورقة.
  Widget _themed(Widget child) => ListenableBuilder(
    listenable: _editor,
    builder: (_, _) =>
        SubjectTheme(subject: _editor.paper.subject, child: child),
  );

  void _openInfo([PaperSection open = PaperSection.header]) =>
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

  Future<void> _editMarks() => showMarksSheet(_inside.currentContext!, _editor);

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
            SnackBar(
              content: Text(
                say(
                  'حُذف السؤال. اضغط سهم التراجع لاسترجاعه.',
                  'Question deleted. Tap undo to restore it.',
                ),
              ),
            ),
          );
      case _QuestionAction.saveCopy:
        unawaited(_saveCopy());
      case _QuestionAction.template:
        unawaited(_saveTemplate());
    }
  }

  /// التقسيم والصيغ والشكل بلا الأسئلة، ليبدأ منها ورقة أخرى.
  Future<void> _saveTemplate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await context.read<TemplatesStore>().add(_editor.paper);
    if (!mounted) return;
    notify(
      context,
      ok
          ? say(
              'حُفظت في «قوالبي» بلا نصوص الأسئلة',
              'Saved in My templates, without the questions',
            )
          : say(
              'لم يُحفظ القالب. قد تكون مساحة الجهاز ممتلئة',
              'Template not saved. The device may be full',
            ),
    );
  }

  /// النسخة تُحفظ في «أوراقي»، ويبقى المدرس في ورقته.
  Future<void> _saveCopy() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final store = context.read<PapersStore>();
    final copy = await store.duplicate(_editor.paper);
    if (!mounted) return;
    notify(
      context,
      copy == null
          ? say(
              'لم تُحفظ النسخة. قد تكون مساحة الجهاز ممتلئة',
              'Copy not saved. The device may be full',
            )
          : say(
              'حُفظت في أوراقي: ${copy.title}',
              'Saved in My papers: ${copy.title}',
            ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // التطبيق عربي خارج الورقة، فيعود مع بداية الرجوع.
    onPopInvokedWithResult: (left, _) {
      if (!left) return;
      _leaving = true;
      UiLang.english.value = false;
    },
    child: _themed(Builder(key: _inside, builder: _screen)),
  );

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
                                  onInfo: _openInfo,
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
      tooltip: say('خيارات السؤال', 'Question options'),
      icon: Icon(Icons.more_vert, color: AppColors.muted),
      onSelected: _run,
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _QuestionAction.marks,
          child: Text(say('درجة السؤال', 'Question marks')),
        ),
        PopupMenuItem(
          value: _QuestionAction.duplicate,
          child: Text(say('نسخ السؤال', 'Duplicate question')),
        ),
        if (_editor.index > 0)
          PopupMenuItem(
            value: _QuestionAction.earlier,
            child: Text(say('تقديم السؤال', 'Move earlier')),
          ),
        if (_editor.index < last)
          PopupMenuItem(
            value: _QuestionAction.later,
            child: Text(say('تأخير السؤال', 'Move later')),
          ),
        PopupMenuItem(
          value: _QuestionAction.delete,
          child: Text(say('حذف السؤال', 'Delete question')),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: _QuestionAction.saveCopy,
          child: Text(say('حفظ نسخة من الورقة', 'Save a copy of the paper')),
        ),
        PopupMenuItem(
          value: _QuestionAction.template,
          child: Text(say('حفظها كقالب', 'Save as template')),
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
    final scheme = editor.scheme;
    final total = scheme.printed;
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
              message: say('إعدادات الورقة', 'Paper settings'),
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
                            SaveState.saved => say(
                              'محفوظ على الجهاز',
                              'Saved on device',
                            ),
                            SaveState.saving => say('جارٍ الحفظ…', 'Saving…'),
                            SaveState.failed => say(
                              'تعذّر الحفظ، اضغط للمحاولة',
                              'Not saved, tap to retry',
                            ),
                          },
                          if (total > 0 && !failed)
                            scheme.problem != null
                                ? say(
                                    'المجموع ${formatNumber(scheme.sum)} من '
                                        '${formatNumber(total)}',
                                    'Total ${formatNumber(scheme.sum)} of ${formatNumber(total)}',
                                  )
                                : '${say('المجموع', 'Total')} ${formatNumber(total)}',
                        ].join(say('، ', ', ')),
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
          travel(
            Icons.undo,
            say('تراجع', 'Undo'),
            editor.canUndo ? editor.undo : null,
          ),
          // يظهر عند الحاجة فقط، ليبقى مكان لاسم الورقة.
          if (editor.canRedo)
            travel(Icons.redo, say('إعادة', 'Redo'), editor.redo),
          Tooltip(
            message: say('معاينة وطباعة', 'Preview and print'),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: look.onColor,
                foregroundColor: look.onButton,
              ),
              onPressed: onPreview,
              child: Text(say('معاينة', 'Preview'), maxLines: 1),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}
