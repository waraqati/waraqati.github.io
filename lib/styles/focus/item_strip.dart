import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/exam.dart';
import '../../state/paper_editor.dart';

/// شريط صغير تحت الجملة التي يُكتب فيها: نقطة بعدها، وفرع جديد، وأسطر
/// الإجابة لها وحدها. اللمس فيه لا يُخرج المؤشر من الحقل.
class ItemStrip extends StatelessWidget {
  const ItemStrip({
    super.key,
    required this.editor,
    required this.branch,
    required this.item,
  });

  final PaperEditor editor;
  final Branch branch;
  final Question item;

  @override
  Widget build(BuildContext context) {
    final lines = branch.linesOf(item);
    Widget add(String label, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: onTap,
        child: Text('+ $label'),
      ),
    );
    Widget step(IconData icon, String tip, int to) => IconButton(
      tooltip: tip,
      iconSize: 20,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      onPressed: to < 0 || to > Branch.maxAnswerLines
          ? null
          : () => editor.setAnswerLines(item.id, to),
      icon: Icon(icon),
    );
    return TextFieldTapRegion(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          margin: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                children: [
                  add(
                    branch.type.addLabel,
                    'إضافة ${branch.type.addLabel} بعدها',
                    () => editor.addItem(branch, afterId: item.id),
                  ),
                  add(
                    'فرع',
                    'إضافة فرع جديد',
                    () => editor.addBranchAfter(branch.id),
                  ),
                ],
              ),
              if (branch.type.hasItemLines)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'أسطر',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: AppColors.muted),
                      ),
                    ),
                    step(Icons.remove, 'إنقاص أسطر الإجابة', lines - 1),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 20),
                      child: Text(
                        '$lines',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    step(Icons.add, 'زيادة أسطر الإجابة', lines + 1),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
