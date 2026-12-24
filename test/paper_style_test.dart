import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/paper_raster.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';

ExamDraft paperOf(List<ExamQuestion> questions) => ExamDraft(
  title: '',
  subject: Subject.physics,
  kind: PaperKind.daily,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  questions: questions,
  style: PrintStyle(footerText: 'بالتوفيق'),
);

ui.Image blankPage() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.white, BlendMode.src);
  return recorder.endRecording().toImageSync(595, 842);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('كل نص له مكان على الورقة، والفارغ يظهر أثناء الكتابة فقط', () async {
    final blanks = Branch(type: BranchType.fillBlank, givenWords: 'قوة');
    blanks.items = [Question(text: 'نص 1'), Question(text: 'نص 2')];
    final choice = Branch(type: BranchType.choice, optionCount: 3);
    choice.items = [
      Question(text: 'سؤال', options: ['أ', '', 'ج']),
    ];
    final free = ExamQuestion();
    final paper = paperOf([
      ExamQuestion(title: 'عنوان', branches: [blanks, choice]),
      free,
    ]);
    final files = await PdfFontFiles.load();
    final draft = await buildPaperPdf(paper, files, draft: true);
    final ids = [for (final s in draft.spots) s.id];
    expect(ids, [
      PaperSpot.header,
      PaperSpot.title(paper.questions.first),
      PaperSpot.prompt(blanks),
      PaperSpot.words(blanks),
      blanks.items[0].id,
      blanks.items[1].id,
      PaperSpot.prompt(choice),
      choice.items[0].id,
      for (var i = 0; i < 3; i++) PaperSpot.option(choice.items[0], i),
      free.branches.first.items.first.id,
      PaperSpot.footer,
    ]);
    for (final spot in draft.spots) {
      expect(spot.area.left, greaterThan(0));
      expect(spot.area.right, lessThan(1));
      expect(spot.area.top, greaterThan(0));
      expect(spot.area.bottom, lessThan(1));
      expect(spot.area.height, greaterThan(0.01));
    }
    // الخيار الأول إلى اليمين.
    final options = draft.spots.where((s) => s.id.contains('option')).toList();
    expect(options[0].area.left, greaterThan(options[1].area.left));

    // المطبوع لا يضم الفارغ.
    final printed = await buildPaperPdf(paper, files);
    final printedIds = [for (final s in printed.spots) s.id];
    expect(printedIds, isNot(contains(free.branches.first.items.first.id)));
    expect(printedIds.where((id) => id.contains('option')), hasLength(2));
  });

  test('اسم المدرس في التذييل لا في الترويسة', () async {
    ExamDraft paper({required String teacher, bool signatures = false}) =>
        paperOf([
            ExamQuestion(
              branches: [
                Branch(items: [Question(text: 'سؤال')]),
              ],
            ),
          ])
          ..teacher = teacher
          ..style = PrintStyle(signatures: signatures);
    final files = await PdfFontFiles.load();
    Future<Map<String, ui.Rect>> spots(ExamDraft p) async => {
      for (final s in (await buildPaperPdf(p, files)).spots) s.id: s.area,
    };
    final none = await spots(paper(teacher: ''));
    final named = await spots(paper(teacher: 'علي حسن'));
    expect(none, isNot(contains(PaperSpot.footer)));
    expect(named[PaperSpot.header], none[PaperSpot.header]);
    expect(
      named[PaperSpot.footer]!.top,
      greaterThan(named[PaperSpot.header]!.bottom),
    );
    // مع التواقيع يظهر الاسم مرة واحدة، فارتفاع التذييل لا يزيد.
    final signed = await spots(paper(teacher: 'علي حسن', signatures: true));
    final unsigned = await spots(paper(teacher: '', signatures: true));
    expect(signed[PaperSpot.footer], unsigned[PaperSpot.footer]);
  });

  testWidgets('نمط الورقة: اضغط السطر واكتب وانتقل', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugRaster = (bytes, dpi) => Stream.value(blankPage());
    addTearDown(() => debugRaster = null);
    SharedPreferences.setMockInitialValues({
      'waraqati_exams.look_style': 'paper',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.runAsync(() async => PdfFontFiles.load());
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();

    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(tester.takeException(), isNull);
    }

    ExamDraft saved() => PapersStore(prefs).list(sort: PaperSort.newest).first;
    Finder spot(String label) => find.byWidgetPredicate(
      (w) => w is Semantics && (w.properties.label ?? '').startsWith(label),
    );

    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await settle();
    expect(find.text('اضغط أي سطر لتعديله'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.tapAt(tester.getCenter(spot('السؤال 1، نص السؤال')));
    await settle();
    expect(find.text('نص السؤال'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'عرّف القوة');
    await settle();
    expect(
      saved().questions.first.branches.first.items.first.text,
      'عرّف القوة',
    );

    // شريط الأدوات نفسه يعمل على الورقة.
    await tester.tap(find.byTooltip('غامق'));
    await settle();
    expect(
      saved().questions.first.branches.first.items.first.text,
      '**عرّف القوة**',
    );

    // «التالي» ينتقل إلى السؤال الثاني.
    await tester.tap(find.text('التالي'));
    await settle();
    await tester.enterText(find.byType(TextField), 'ثانٍ');
    await settle();
    expect(saved().questions[1].branches.first.items.first.text, 'ثانٍ');

    // إضافة اختيار من الشريط السفلي تفتح فقرته للكتابة.
    await tester.tap(find.byTooltip('إغلاق'));
    await settle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('اختيار'));
    await settle();
    await tester.enterText(find.byType(TextField), 'السؤال');
    await settle();
    await tester.tap(find.text('التالي'));
    await settle();
    expect(find.text('الخيار أ'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'نيوتن');
    await settle();
    final branch = saved().questions[1].branches.last;
    expect(branch.items.first.text, 'السؤال');
    expect(branch.items.first.options.first, 'نيوتن');

    // التراجع يزيل الفرع المفتوح بلا خطأ.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('تراجع'));
      await settle();
    }

    await tester.tap(find.byTooltip('تكبير العرض'));
    await settle();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('تعذّر عرض الورقة يُخبر المدرس بالبديل', (tester) async {
    debugRaster = (bytes, dpi) => Stream.error(StateError('no'));
    addTearDown(() => debugRaster = null);
    SharedPreferences.setMockInitialValues({
      'waraqati_exams.look_style': 'paper',
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.runAsync(() async => PdfFontFiles.load());
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.textContaining('نمط «التركيز»'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
