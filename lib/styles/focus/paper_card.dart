import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/arabic_text.dart';
import '../../models/exam.dart';
import '../../state/papers_store.dart';
import 'paper_screen.dart';
import 'subject_look.dart';

enum _Action { open, duplicate, delete }

class PaperCard extends StatelessWidget {
  const PaperCard({super.key, required this.paper});

  final ExamDraft paper;

  void _open(BuildContext context, ExamDraft target) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PaperScreen(paper: target)));
  }

  Future<void> _run(BuildContext context, _Action action) async {
    final store = context.read<PapersStore>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    switch (action) {
      case _Action.open:
        _open(context, paper);
      case _Action.duplicate:
        final copy = await store.duplicate(paper);
        if (copy == null) {
          say('تعذّر النسخ. قد تكون مساحة التخزين ممتلئة.');
          return;
        }
        await navigator.push(
          MaterialPageRoute<void>(builder: (_) => PaperScreen(paper: copy)),
        );
      case _Action.delete:
        final sure = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('حذف الورقة؟'),
            content: Text(
              'ستُحذف «${paper.displayTitle}» نهائياً ولا يمكن استرجاعها.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB3261E),
                ),
                onPressed: () => Navigator.of(dialog).pop(true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
        if (sure != true) return;
        say(await store.delete(paper) ? 'حُذفت الورقة' : 'تعذّر الحذف');
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(paper.subject);
    final now = context.read<PapersStore>().now;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(context, paper),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 56,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: look.color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ExcludeSemantics(child: SubjectMark(look: look)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      [
                        if (paper.grade.isNotEmpty) paper.grade,
                        questionsCount(paper.questions.length),
                        timeAgo(paper.updatedAt, now),
                      ].join('، '),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_Action>(
                tooltip: 'خيارات الورقة',
                icon: const Icon(Icons.more_vert, color: AppColors.muted),
                onSelected: (action) => _run(context, action),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Action.open, child: Text('فتح')),
                  PopupMenuItem(
                    value: _Action.duplicate,
                    child: Text('نسخ وتعديل'),
                  ),
                  PopupMenuItem(value: _Action.delete, child: Text('حذف')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
