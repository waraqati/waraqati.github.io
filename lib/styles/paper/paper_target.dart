import '../../app/ui_lang.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../pdf/paper_pdf.dart';
import '../../state/paper_editor.dart';

/// النص الذي يملكه مكان على الورقة: قيمته وكيف يُحفظ.
class PaperTarget {
  const PaperTarget({
    required this.id,
    required this.question,
    required this.label,
    required this.value,
    required this.write,
    this.fieldId,
    this.branch,
    this.multiline = false,
    this.placeholder,
  });

  final String id;

  /// رقم السؤال الذي يضمه.
  final int question;
  final String label;
  final String value;
  final void Function(String) write;

  /// معرّف الحقل عند شريط الكتابة: خيارات الفقرة تتبع الفقرة نفسها.
  final String? fieldId;
  final Branch? branch;
  final bool multiline;

  /// ما يُطبع إن تُرك فارغاً.
  final String? placeholder;

  /// يُبحث من جديد كل مرة، لأن التراجع يستبدل كائنات الورقة.
  static PaperTarget? find(PaperEditor editor, String? id) {
    if (id == null) return null;
    final labels = ExamLabels.of(editor.paper);
    for (final (n, question) in editor.paper.questions.indexed) {
      if (id == PaperSpot.title(question)) {
        return PaperTarget(
          id: id,
          question: n,
          label: say('عنوان السؤال', 'Question title'),
          value: question.title,
          multiline: true,
          write: (v) => question.title = v,
        );
      }
      for (final branch in question.branches) {
        if (id == PaperSpot.prompt(branch)) {
          return PaperTarget(
            id: id,
            question: n,
            label: say('صيغة السؤال', 'Instruction'),
            value: branch.prompt,
            branch: branch,
            placeholder: labels.defaultPrompt(branch.type),
            write: (v) => branch.prompt = v,
          );
        }
        if (id == PaperSpot.words(branch)) {
          return PaperTarget(
            id: id,
            question: n,
            label: say('الكلمات المعطاة', 'Given words'),
            value: branch.givenWords,
            branch: branch,
            write: (v) => branch.givenWords = v,
          );
        }
        for (final (i, item) in branch.items.indexed) {
          if (id == item.id) {
            return PaperTarget(
              id: id,
              question: n,
              label: switch (branch.type) {
                BranchType.free => say('نص السؤال', 'Question text'),
                BranchType.poem => say(
                  'صدر البيت ${i + 1}',
                  'Line ${i + 1}, first half',
                ),
                BranchType.matching => say(
                  'العمود الأول، ${i + 1}',
                  'Column A, ${i + 1}',
                ),
                BranchType.table => say(
                  'الصف ${i + 1}، الخانة 1',
                  'Row ${i + 1}, cell 1',
                ),
                _ => say('الفقرة ${i + 1}', 'Item ${i + 1}'),
              },
              value: item.text,
              branch: branch,
              multiline: true,
              write: (v) => item.text = v,
            );
          }
          for (var o = 0; o < branch.optionCount; o++) {
            if (id != PaperSpot.option(item, o)) continue;
            return PaperTarget(
              id: id,
              fieldId: item.id,
              question: n,
              label: switch (branch.type) {
                BranchType.poem => say(
                  'عجز البيت ${i + 1}',
                  'Line ${i + 1}, second half',
                ),
                BranchType.matching => say(
                  'ما يطابق ${i + 1} في العمود الثاني',
                  'Match for ${i + 1} in column B',
                ),
                BranchType.table => say(
                  'الصف ${i + 1}، الخانة ${o + 2}',
                  'Row ${i + 1}, cell ${o + 2}',
                ),
                _ => '${say('الخيار', 'Choice')} ${labels.letter(o)}',
              },
              value: o < item.options.length ? item.options[o] : '',
              branch: branch,
              write: (v) {
                while (item.options.length <= o) {
                  item.options.add('');
                }
                item.options[o] = v;
              },
            );
          }
        }
      }
    }
    return null;
  }

  /// ما يأتي بعده في الترتيب، لزر «التالي».
  static String? next(PaperEditor editor, String id, List<PaperSpot> spots) {
    final at = spots.lastIndexWhere((s) => s.id == id);
    if (at < 0) return null;
    for (final spot in spots.skip(at + 1)) {
      if (find(editor, spot.id) != null) return spot.id;
    }
    return null;
  }
}
