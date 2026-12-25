import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/exam_labels.dart';
import 'package:waraqati/models/mark_scheme.dart';
import 'package:waraqati/models/subject.dart';

ExamDraft paper(List<ExamQuestion> questions, {double? total, int? required}) =>
    ExamDraft(
      title: '',
      subject: Subject.physics,
      kind: PaperKind.monthly,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      total: total,
      required: required,
      questions: questions,
    );

ExamQuestion question({
  double? marks,
  int branches = 1,
  List<double?>? parts,
  int? answer,
  String text = 'نص',
}) => ExamQuestion(
  marks: marks,
  answer: answer,
  branches: [
    for (var i = 0; i < (parts?.length ?? branches); i++)
      Branch(
        marks: parts?[i],
        items: [Question(text: text)],
      ),
  ],
);

void main() {
  List<double?> marksOf(ExamDraft p, {bool all = true}) {
    final scheme = MarkScheme(p, all: all);
    return [for (final q in p.questions) scheme.question(q)];
  }

  List<double?> partsOf(ExamDraft p) {
    final scheme = MarkScheme(p, all: true);
    return [for (final b in p.questions.first.branches) scheme.branch(b)];
  }

  test('درجة الامتحان تُقسم على الأسئلة', () {
    expect(
      marksOf(paper([for (var i = 0; i < 5; i++) question()], total: 100)),
      [20, 20, 20, 20, 20],
    );
    expect(
      marksOf(paper([for (var i = 0; i < 3; i++) question()], total: 100)),
      [34, 33, 33],
    );
    expect(
      marksOf(paper([for (var i = 0; i < 4; i++) question()], total: 10)),
      [2.5, 2.5, 2.5, 2.5],
    );
  });

  test('كل تقسيم مجموعه الدرجة نفسها', () {
    for (var total = 10; total <= 100; total += 5) {
      for (var n = 1; n <= 10; n++) {
        for (var b = 1; b <= 6; b++) {
          final p = paper([
            for (var i = 0; i < n; i++) question(branches: b),
          ], total: total.toDouble());
          final scheme = MarkScheme(p, all: true);
          expect(scheme.sum, total, reason: '$total/$n/$b');
          expect(scheme.problem, isNull);
          for (final q in p.questions) {
            expect(scheme.problemIn(q), isNull, reason: '$total/$n/$b');
          }
        }
      }
    }
  });

  test('اليدوي يبقى والباقي يُقسم', () {
    final p = paper([question(marks: 40), question(), question()], total: 100);
    expect(marksOf(p), [40, 30, 30]);
    p.questions[1].marks = 10;
    p.questions[2].marks = 10;
    final scheme = MarkScheme(p, all: true);
    expect(scheme.problem, 'مجموع الأسئلة 60، ودرجة الامتحان 100');
    expect(scheme.printed, 100);
  });

  test('الفروع: تلقائي ويدوي ومختلط', () {
    expect(partsOf(paper([question(branches: 3)], total: 20)), [7, 7, 6]);
    expect(
      partsOf(
        paper([
          question(marks: 20, parts: [10, null, null]),
        ], total: 20),
      ),
      [10, 5, 5],
    );
    // فروع مكتوبة كلها: درجة السؤال مجموعها.
    final own = paper([
      question(parts: [10, 5]),
      question(),
    ], total: 40);
    expect(marksOf(own), [15, 25]);
    final wrong = paper([
      question(marks: 20, parts: [10, 5]),
    ], total: 20);
    expect(
      MarkScheme(wrong, all: true).problemIn(wrong.questions.first),
      'مجموع الفروع 15، ودرجة السؤال 20',
    );
  });

  test('الترك بين الفروع وبين الأسئلة', () {
    final branches = paper([question(branches: 3, answer: 2)], total: 20);
    expect(partsOf(branches), [10, 10, 10]);
    expect(MarkScheme(branches, all: true).problem, isNull);

    final questions = paper(
      [for (var i = 0; i < 6; i++) question()],
      total: 100,
      required: 5,
    );
    expect(marksOf(questions), List.filled(6, 20));
    expect(MarkScheme(questions, all: true).sum, 100);
    questions.questions.first.marks = 30;
    expect(MarkScheme(questions, all: true).problem, contains('20'));
    // العدد المطلوب لم يعد أقل من الموجود.
    questions.questions.removeLast();
    expect(MarkScheme.neededQuestions(questions, all: true), isNull);
  });

  test('عدد نقاط الترك في فرع واحد', () {
    ExamQuestion points(BranchType type, {String title = ''}) => ExamQuestion(
      title: title,
      branches: [
        Branch(
          type: type,
          items: [for (var i = 0; i < 5; i++) Question(text: 'نص')],
        ),
      ],
    );
    int count(ExamQuestion q) => MarkScheme.choices(q, all: true);
    expect(count(points(BranchType.explain)), 5);
    expect(count(points(BranchType.free)), 4);
    expect(count(points(BranchType.free, title: 'عنوان')), 5);
    expect(count(points(BranchType.table)), 0);
  });

  test('الفارغ لا يدخل في درجات الطباعة', () {
    final p = paper([question(), question(), question(text: '')], total: 100);
    expect(marksOf(p, all: false), [50, 50, null]);
  });

  test('ورقة قديمة بلا درجة امتحان تبقى كما هي', () {
    final p = paper([
      question(marks: 20, parts: [null, 5]),
      question(),
    ]);
    final scheme = MarkScheme(p, all: true);
    expect(marksOf(p), [20, null]);
    expect(partsOf(p), [null, 5]);
    expect((scheme.printed, scheme.problem), (20, null));
  });

  test('الحفظ والعبارات', () {
    final p = paper([question(answer: 2, branches: 3)], total: 60, required: 4);
    final back = ExamDraft.fromJson(p.toJson());
    expect(
      (back.total, back.required, back.questions.first.answer),
      (60, 4, 2),
    );
    expect((p..total = 500).toJson()['total'], 500);
    expect(ExamDraft.fromJson(p.toJson()).total, 100);

    const ar = ExamLabels(english: false);
    const en = ExamLabels(english: true);
    expect(ar.answerOnly(2, branches: true), 'أجب عن فرعين فقط');
    expect(ar.answerOnly(1, branches: true), 'أجب عن فرع واحد فقط');
    expect(ar.answerOnly(3, branches: false), 'أجب عن ثلاث نقاط فقط');
    expect(ar.answerOnly(8, branches: false), 'أجب عن ثماني نقاط فقط');
    expect(ar.answerQuestions(5), 'ملاحظة: الإجابة عن خمسة أسئلة فقط');
    expect(en.answerOnly(2, branches: true), 'Answer 2 branches only');
    expect(en.answerQuestions(1), 'Note: Answer 1 question only');
  });
}
