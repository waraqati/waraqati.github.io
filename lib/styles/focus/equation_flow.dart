import 'package:material_ui/material_ui.dart';

import '../../math/equations.dart';
import '../../screens/equation_screen.dart';
import '../../state/paper_editor.dart';

/// يدرج معادلة مكان المؤشر، أو يعدّل المعادلة الملاصقة له.
///
/// بلا مؤشر تُضاف إلى آخر فقرة في السؤال الظاهر.
Future<void> insertEquation(BuildContext context, PaperEditor editor) async {
  final field = editor.active;
  final existing = editor.equationAtCaret;
  final String text;
  final int from;
  final int to;
  if (field != null) {
    // يُحفظ المكان الآن، لأن فتح شاشة المعادلة يُفقد الحقل مؤشره.
    final value = field.text.value;
    text = value.text;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: text.length);
    from = existing?.$1 ?? selection.start;
    to = existing?.$2 ?? selection.end;
  } else {
    text = editor.question.branches.last.items.last.text;
    from = to = text.length;
  }
  final result = await editEquation(
    context,
    subject: editor.paper.subject,
    source: existing?.$3,
  );
  if (result == null) return;
  final piece = result.isEmpty ? '' : wrapEquation(result);
  // مسافة تفصل المعادلة عن الكلمة قبلها.
  final gap =
      piece.isNotEmpty &&
          existing == null &&
          from > 0 &&
          text[from - 1].trim().isNotEmpty
      ? ' '
      : '';
  final updated = text.replaceRange(from, to, '$gap$piece');
  if (updated == text) return;
  if (field != null) {
    editor.commitTo(field, updated);
  } else {
    final id = editor.question.branches.last.items.last.id;
    editor.setItemText(id, updated);
  }
}
