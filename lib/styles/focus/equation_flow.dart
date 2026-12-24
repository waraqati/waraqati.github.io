import 'package:material_ui/material_ui.dart';

import '../../math/equations.dart';
import '../../quran/quran_ref.dart';
import '../../screens/equation_screen.dart';
import '../../screens/quran_screen.dart';
import '../../state/paper_editor.dart';

/// المعادلة أو الآية الملاصقة للمؤشر.
(int, int, String)? equationNear(PaperEditor editor) {
  final found = editor.equationAtCaret;
  return found == null || QuranRef.parse(found.$3) != null ? null : found;
}

(int, int, String)? verseNear(PaperEditor editor) {
  final found = editor.equationAtCaret;
  return found == null || QuranRef.parse(found.$3) == null ? null : found;
}

Future<void> insertEquation(BuildContext context, PaperEditor editor) =>
    _insert(
      editor,
      equationNear(editor),
      (source) =>
          editEquation(context, subject: editor.paper.subject, source: source),
    );

Future<void> insertVerse(BuildContext context, PaperEditor editor) => _insert(
  editor,
  verseNear(editor),
  (source) => pickVerse(context, source: source),
);

/// يدرج كتلة مكان المؤشر، أو يعدّل [existing] الملاصقة له.
///
/// بلا مؤشر تُضاف إلى آخر فقرة في السؤال الظاهر.
Future<void> _insert(
  PaperEditor editor,
  (int, int, String)? existing,
  Future<String?> Function(String? source) open,
) async {
  final field = editor.active;
  final String text;
  final int from;
  final int to;
  if (field != null) {
    // يُحفظ المكان الآن، لأن فتح شاشة أخرى يُفقد الحقل مؤشره.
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
  final result = await open(existing?.$3);
  if (result == null) return;
  final piece = result.isEmpty ? '' : wrapEquation(result);
  // مسافة تفصل الكتلة عن الكلمة قبلها.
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
