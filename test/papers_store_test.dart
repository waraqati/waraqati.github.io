import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/models/arabic_text.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';

void main() {
  late SharedPreferences prefs;
  var time = DateTime(2026, 12, 24, 8);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    time = DateTime(2026, 12, 24, 8);
  });

  PapersStore open() => PapersStore(prefs, clock: () => time);

  Future<ExamDraft> add(PapersStore store, Subject subject) async {
    time = time.add(const Duration(minutes: 5));
    final paper = await store.create(
      subject: subject,
      kind: PaperKind.monthly,
      grade: 'الخامس العلمي',
      questions: 3,
    );
    return paper!;
  }

  test('الورقة ترجع كما حُفظت بكل تفاصيلها', () async {
    final paper = await add(open(), Subject.computer);
    paper.questions[1]
      ..title = 'علّل ما يأتي'
      ..marks = 12.5
      ..branches = [
        Branch(
          type: BranchType.choice,
          prompt: 'اختر',
          marks: 5,
          items: [
            Question(text: 'نص **غامق**', options: ['أ', 'ب']),
          ],
        ),
      ];
    await open().save(paper);
    final again = open().byId(paper.id)!;
    expect(jsonEncode(again.toJson()), jsonEncode(paper.toJson()));
  });

  test('تكرار الحفظ لا يضيف نسخاً', () async {
    final store = open();
    final paper = await add(store, Subject.math);
    await store.save(paper);
    await store.save(paper);
    expect(open().count, 1);
  });

  test('النسخة مستقلة عن الأصل', () async {
    final store = open();
    final paper = await add(store, Subject.math);
    final copy = (await store.duplicate(paper))!;
    copy.questions.first.title = 'تغيّر';
    await store.save(copy);
    expect(open().byId(paper.id)!.questions.first.title, '');
    expect(open().count, 2);
  });

  test('البحث يتجاهل الهمزات والتشكيل', () async {
    final store = open();
    await add(store, Subject.biology);
    await add(store, Subject.physics);
    List<ExamDraft> find(String q) =>
        store.list(sort: PaperSort.newest, query: q);
    expect(find('الاحياء').single.subject, Subject.biology);
    expect(find('الخامس فيزياء').single.subject, Subject.physics);
    expect(find('كيمياء'), isEmpty);
  });

  test('الترتيب', () async {
    final store = open();
    final first = await add(store, Subject.physics);
    final second = await add(store, Subject.arabic);
    expect(store.list(sort: PaperSort.newest).first.id, second.id);
    expect(store.list(sort: PaperSort.oldest).first.id, first.id);
  });

  test('ورقة تالفة لا تمنع فتح البقية ولا تُحذف', () async {
    await add(open(), Subject.physics);
    await prefs.setString('waraqati_exams.paper.bad', '{oops');
    final store = open();
    expect(store.count, 1);
    expect(store.unreadable, 1);
    expect(prefs.getString('waraqati_exams.paper.bad'), '{oops');
  });

  test('شكل الورقة يُحفظ وينتقل إلى الورقة التالية', () async {
    final paper = await add(open(), Subject.math);
    paper.style
      ..font = PrintFont.amiri
      ..color = 0x1565C0
      ..basmala = true;
    await open().save(paper);
    final store = open();
    final next = await add(store, Subject.physics);
    expect(next.style.toJson(), paper.style.toJson());
    next.style.font = PrintFont.naskh;
    expect(store.byId(paper.id)!.style.font, PrintFont.amiri);
    // ورقة محفوظة من نسخة أقدم بلا شكل تأخذ الشكل الافتراضي.
    expect(PrintStyle.fromJson(null).toJson(), PrintStyle().toJson());
  });

  test('صيغ العدد والوقت', () {
    expect(questionsCount(1), 'سؤال واحد');
    expect(questionsCount(5), '5 أسئلة');
    expect(questionsCount(11), '11 سؤالاً');
    final now = DateTime(2026, 12, 24, 8);
    expect(timeAgo(DateTime(2026, 12, 24, 7), now), 'قبل ساعة');
    expect(timeAgo(DateTime(2026, 12, 23, 23), now), 'أمس');
    expect(timeAgo(DateTime(2026, 12, 1), now), '2026/12/1');
  });
}
