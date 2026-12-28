import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/exam_table.dart';
import 'package:waraqati/models/mark_scheme.dart';
import 'package:waraqati/models/paper_look.dart';
import 'package:waraqati/models/paper_templates.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';
import 'package:waraqati/state/templates_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('كل قالب: درجاته متفقة، وله صورة، ويُطبع بكل أشكال الدرجة', () async {
    for (final template in paperTemplates) {
      final paper = template.build();
      final marks = MarkScheme(paper, all: true);
      expect(marks.problem, isNull, reason: template.id);
      for (final question in paper.questions) {
        expect(marks.problemIn(question), isNull, reason: template.id);
      }
      expect(File('assets/templates/${template.id}.png').existsSync(), isTrue);
      for (final score in ScoreLook.values) {
        for (final numbering in QuestionNumbering.values) {
          paper.style
            ..scoreLook = score
            ..numbering = numbering;
          final pdf = await buildPaperPdf(
            paper,
            await PdfFontFiles.forPaper(paper),
            draft: true,
          );
          for (final spot in pdf.spots) {
            expect(spot.area.bottom, lessThanOrEqualTo(1.0001));
            expect(spot.area.left, greaterThanOrEqualTo(0));
          }
        }
      }
    }
  });

  test('النمط يغيّر الشكل وحده، ويُعرف بعد الحفظ', () {
    for (final look in PaperLook.values) {
      expect(File('assets/looks/${look.name}.png').existsSync(), isTrue);
      for (final language in ['ar', 'en']) {
        final paper = paperTemplates[3].build()
          ..language = language
          ..school = 'مدرستي'
          ..style.authority = 'الجهة'
          ..style.footerText = 'بالنجاح'
          ..style.studentLine = false;
        final before = paper.questions.map((q) => q.toJson()).toString();
        look.apply(paper);
        expect(paper.questions.map((q) => q.toJson()).toString(), before);
        expect(paper.school, 'مدرستي');
        expect(paper.style.authority, 'الجهة');
        expect(paper.style.footerText, 'بالنجاح');
        expect(paper.style.studentLine, isFalse);
        final back = ExamDraft.fromJson(
          jsonDecode(jsonEncode(paper.toJson())) as Map<String, dynamic>,
        );
        expect(PaperLook.of(back), look);
        back.style.border = !back.style.border;
        expect(PaperLook.of(back), isNull);
      }
    }
  });

  test('شكل القالب يُحفظ مع الورقة ولا يصير افتراضياً لما بعدها', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = PapersStore(prefs);
    final template = paperTemplates.first;
    final paper = (await store.createFrom(
      template.build(),
      subject: Subject.english,
      grade: 'الثالث المتوسط',
      look: template.look,
    ))!;
    final back = PapersStore(prefs).byId(paper.id)!;
    expect(back.style.scoreLook, ScoreLook.ovals);
    expect(back.style.slanted, isTrue);
    expect(back.english, isTrue);
    final next = (await store.create(
      subject: Subject.english,
      kind: PaperKind.monthly,
      grade: '',
      questions: 1,
    ))!;
    expect(next.style.scoreLook, ScoreLook.text);
  });

  test('«قوالبي» تحفظ التقسيم والصيغ بلا نصوص الأسئلة', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final paper = paperTemplates[3].build()
      ..school = 'مدرستي'
      ..date = '1/1/2027';
    final item = paper.questions.first.branches.first.items.first
      ..text = 'سر الامتحان'
      ..table = ExamTable([
        ['عنوان', 'ثان'],
        ['سر', 'سر'],
      ]);
    expect(await TemplatesStore(prefs).add(paper), isTrue);
    final saved = TemplatesStore(prefs).all.single;
    final text = saved.toJson().toString();
    expect(text, isNot(contains('سر')));
    expect(text, contains('عرّف ما يأتي'));
    expect(text, contains('عنوان'));
    expect(saved.school, 'مدرستي');
    expect(saved.date, isEmpty);
    expect(saved.questions.length, paper.questions.length);
    expect(saved.id, isNot(paper.id));
    expect(item.text, 'سر الامتحان');
  });

  testWidgets('من الشاشة: قالب إلى ورقة، ثم حفظها قالباً', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قوالب'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('شهري متنوع'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شهري متنوع'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('ابدأ من هذا القالب'));
    await tester.pumpAndSettle();
    expect(find.text('عرّف ما يأتي'), findsWidgets);
    expect(PapersStore(prefs).list(sort: PaperSort.newest), hasLength(1));
    await tester.tap(find.byTooltip('خيارات السؤال'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظها كقالب'));
    await tester.pumpAndSettle();
    expect(TemplatesStore(prefs).all, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
