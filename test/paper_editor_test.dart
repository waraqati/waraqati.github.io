import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/exam_labels.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/state/paper_editor.dart';
import 'package:waraqati/state/papers_store.dart';

void main() {
  late PapersStore store;
  late PaperEditor editor;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = PapersStore(await SharedPreferences.getInstance());
    final paper = await store.create(
      subject: Subject.physics,
      kind: PaperKind.monthly,
      grade: 'الخامس العلمي',
      questions: 2,
    );
    editor = PaperEditor(store, paper!);
  });

  tearDown(() => editor.dispose());

  String content() => jsonEncode(editor.paper.toJson()..remove('updatedAt'));

  test('سلسلة عمليات: التراجع الكامل يعيد البداية والإعادة تعيد النهاية', () {
    final start = content();
    editor
      ..insertBranch(BranchType.choice)
      ..addItem(editor.question.branches.first);
    editor.setOption(editor.question.branches.first.items.first, 2, 'ج');
    editor
      ..insertBranch(BranchType.explain)
      ..addQuestion()
      ..moveQuestion(-1)
      ..duplicateQuestion()
      ..show(0)
      ..deleteQuestion();
    final end = content();
    while (editor.canUndo) {
      editor.undo();
    }
    expect(content(), start);
    while (editor.canRedo) {
      editor.redo();
    }
    expect(content(), end);
  });

  test('الكتابة المتتابعة في حقل واحد خطوة تراجع واحدة', () {
    final item = editor.question.branches.first.items.first;
    for (final text in ['ق', 'قو', 'قوة']) {
      editor.edit(field: item.id, () => item.text = text);
    }
    editor.edit(field: 'other', () => editor.question.title = 'عنوان');
    editor.undo();
    expect(editor.question.title, '');
    expect(editor.question.branches.first.items.first.text, 'قوة');
    editor.undo();
    expect(editor.question.branches.first.items.first.text, '');
    expect(editor.canUndo, isFalse);
  });

  test('التراجع يرجع إلى السؤال الذي حصل فيه التغيير', () {
    editor.show(1);
    editor.edit(() => editor.question.title = 'الثاني');
    editor.show(0);
    editor.undo();
    expect(editor.index, 1);
  });

  test('الفرع الفارغ يتحوّل نوعه، والمكتوب يُضاف بعده فرع', () {
    editor.insertBranch(BranchType.choice);
    expect(editor.question.branches.single.type, BranchType.choice);
    editor.edit(
      () => editor.question.branches.single.items.first.text = 'مكتوب',
    );
    editor.insertBranch(BranchType.explain);
    expect(editor.question.branches.map((b) => b.type), [
      BranchType.choice,
      BranchType.explain,
    ]);
  });

  test('لا تبقى الورقة بلا سؤال ولا السؤال بلا فقرة', () {
    editor
      ..deleteQuestion()
      ..deleteQuestion();
    expect(editor.paper.questions, hasLength(1));
    editor.deleteItem(editor.question.branches.single.items.single.id);
    expect(editor.question.branches.single.items, hasLength(1));
  });

  test('التغيير يُحفظ على الجهاز بعد التراجع أيضاً', () async {
    editor.edit(() => editor.question.title = 'أ');
    editor.edit(() => editor.question.title = 'ب');
    editor.undo();
    expect(editor.saveState, SaveState.saving);
    editor.flush();
    await pumpEventQueue();
    expect(editor.saveState, SaveState.saved);
    final prefs = await SharedPreferences.getInstance();
    final saved = PapersStore(prefs).byId(editor.paper.id)!;
    expect(saved.questions.first.title, 'أ');
  });

  test('تحويل الدرجات', () {
    expect(parseNumber('٢٠'), 20);
    expect(parseNumber('٢٫٥'), 2.5);
    expect(parseNumber('2,5'), 2.5);
    for (final wrong in ['', 'abc', '0', '-3', 'NaN']) {
      expect(parseNumber(wrong), isNull);
    }
    expect(marksCount(2.5), '2.5 درجة');
    expect(marksCount(5), '5 درجات');
  });
}
