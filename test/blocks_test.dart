import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as codec;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/images/image_files.dart';
import 'package:waraqati/images/paper_images.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/exam_table.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/paper_editor.dart';
import 'package:waraqati/state/papers_store.dart';
import 'package:waraqati/styles/focus/image_flow.dart';

class MemoryImages implements ImageFiles {
  final Map<String, Uint8List> files = {};
  bool full = false;
  @override
  Future<void> put(String id, Uint8List bytes) async {
    if (full) throw StateError('full');
    files[id] = bytes;
  }

  @override
  Future<Uint8List?> get(String id) async => files[id];
  @override
  Future<List<String>> ids() async => files.keys.toList();
  @override
  Future<void> remove(String id) async => files.remove(id);
}

Uint8List png(int width, int height) => codec.encodePng(
  codec.fill(
    codec.Image(width: width, height: height),
    color: codec.ColorRgb8(20, 120, 90),
  ),
);

ExamDraft paperOf(List<Branch> branches) => ExamDraft(
  title: '',
  subject: Subject.physics,
  kind: PaperKind.daily,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  questions: [ExamQuestion(title: 'عنوان', branches: branches)],
);

Branch pairs(int n, {int mix = 1}) => Branch(
  type: BranchType.matching,
  mix: mix,
  items: [
    for (var i = 0; i < n; i++) Question(text: 'أ$i', options: ['ب$i']),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryImages files;
  setUp(() => PaperImages.files = files = MemoryImages());

  Future<PaperPdf> pdfOf(ExamDraft paper, {bool draft = false}) async =>
      buildPaperPdf(paper, await PdfFontFiles.forPaper(paper), draft: draft);

  group('المطابقة', () {
    test('الخلط ثابت، ولا يترك كل جواب أمام سؤاله', () {
      for (var n = 2; n <= 12; n++) {
        for (var mix = 1; mix <= 30; mix++) {
          final order = pairs(n, mix: mix).mixed;
          expect([...order]..sort(), [for (var i = 0; i < n; i++) i]);
          expect(order, isNot([for (var i = 0; i < n; i++) i]));
          expect(pairs(n, mix: mix).mixed, order);
        }
      }
      expect(pairs(4, mix: 0).mixed, [0, 1, 2, 3]);
      expect(pairs(1).mixed, [0]);
      final orders = {
        for (var mix = 1; mix <= 10; mix++) pairs(6, mix: mix).mixed.join(),
      };
      expect(orders.length, greaterThan(5));
    });

    test('العمودان متقابلان، والأول يميناً، وجواب زائد يُطبع', () async {
      final branch = pairs(3, mix: 0)
        ..items.add(Question(options: ['جواب زائد']));
      final pdf = await pdfOf(paperOf([branch]));
      PaperSpot at(String id) => pdf.spots.firstWhere((s) => s.id == id);
      final a = at(branch.items[0].id);
      final b = at(PaperSpot.option(branch.items[0], 0));
      expect(a.area.top, closeTo(b.area.top, 1e-6));
      expect(a.area.left, greaterThan(b.area.right));
      expect(pdf.spots.map((s) => s.id), isNot(contains(branch.items[3].id)));
      at(PaperSpot.option(branch.items[3], 0));
    });
  });

  group('الجدول', () {
    test('خلايا بلا فراغات بينها، والفارغة تُطبع', () async {
      final branch = Branch(
        type: BranchType.table,
        items: [
          Question(text: 'العنصر', options: ['الرمز', 'العدد الذري']),
          Question(text: 'الكربون', options: ['', '6']),
          Question(),
        ],
      );
      final pdf = await pdfOf(paperOf([branch]));
      final cells = [
        for (final item in branch.items) ...[
          item.id,
          PaperSpot.option(item, 0),
          PaperSpot.option(item, 1),
        ],
      ].map((id) => pdf.spots.firstWhere((s) => s.id == id).area).toList();
      for (var row = 0; row < 3; row++) {
        expect(cells[row * 3].left, closeTo(cells[row * 3 + 1].right, 1e-6));
        expect(
          cells[row * 3 + 1].left,
          closeTo(cells[row * 3 + 2].right, 1e-6),
        );
      }
      expect(cells[3].top, closeTo(cells[0].bottom, 1e-6));
      // جدول طويل ينقسم بين الصفحات عند حدود الصفوف.
      final long = Branch(
        type: BranchType.table,
        items: [for (var i = 0; i < 90; i++) Question(text: 'صف $i')],
      );
      expect((await pdfOf(paperOf([long]))).pages, greaterThan(1));
    });
  });

  group('الصور', () {
    testWidgets('تُصغَّر وتُحفظ ولا تتغير نسبتها', (tester) async {
      await tester.runAsync(() async {
        final image = await PaperImages.add(png(3000, 1500));
        expect(image.ratio, closeTo(0.5, 0.01));
        final saved = codec.decodeJpg(files.files[image.id]!)!;
        expect((saved.width, saved.height), (1500, 750));
        await expectLater(
          PaperImages.add(Uint8List.fromList([1, 2, 3])),
          throwsFormatException,
        );
        expect(files.files, hasLength(1));
      });
    });

    testWidgets('الشفاف يصير أبيض', (tester) async {
      await tester.runAsync(() async {
        final clear = codec.encodePng(
          codec.Image(width: 40, height: 40, numChannels: 4),
        );
        final image = await PaperImages.add(clear);
        final pixel = codec.decodeJpg(files.files[image.id]!)!.getPixel(20, 20);
        expect(pixel.r, greaterThan(245));
      });
    });

    testWidgets('أماكنها على الورقة', (tester) async {
      await tester.runAsync(() async {
        final base = await PaperImages.add(png(400, 200));
        Future<(ui.Rect, ui.Rect)> place(ImagePlace place) async {
          final item = Question(
            text: 'نص طويل ' * 14,
            image: base.copy(width: 0.4, place: place),
          );
          final pdf = await pdfOf(
            paperOf([
              Branch(type: BranchType.explain, items: [item]),
            ]),
          );
          ui.Rect at(String id) => pdf.spots.firstWhere((s) => s.id == id).area;
          return (at(item.id), at(PaperSpot.image(item)));
        }

        final (text, centre) = await place(ImagePlace.center);
        expect(centre.top, greaterThanOrEqualTo(text.bottom - 1e-6));
        expect(centre.center.dx, closeTo(0.5, 0.01));
        final (_, right) = await place(ImagePlace.right);
        final (_, left) = await place(ImagePlace.left);
        expect(right.left, greaterThan(left.right - 0.3));
        expect(right.right, greaterThan(0.93));
        expect(left.left, lessThan(0.07));
        // بجانب النص: لا تداخل، وعلى الارتفاع نفسه.
        final (beside, pic) = await place(ImagePlace.beside);
        expect(pic.right, lessThan(beside.left));
        expect(pic.top - beside.top, lessThan(0.01));
      });
    });

    testWidgets('سؤال حر وفي عنوانه صورة، وصورة بلا نص، ومفقودة', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final image = await PaperImages.add(png(300, 300));
        ExamDraft free(Question item) => ExamDraft(
          title: '',
          subject: Subject.physics,
          kind: PaperKind.daily,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          questions: [
            ExamQuestion(
              branches: [
                Branch(items: [item]),
              ],
            ),
          ],
        );
        for (final text in ['ما هذا الشكل؟', '']) {
          final item = Question(
            text: text,
            image: image.copy(place: ImagePlace.beside),
          );
          final pdf = await pdfOf(free(item));
          expect(
            pdf.spots.map((s) => s.id),
            contains(PaperSpot.image(item)),
            reason: text,
          );
          expect(pdf.lostImages, 0);
        }
        final lost = Question(
          text: 'سؤال',
          image: const ExamImage(id: 'none', ratio: 1),
        );
        final printed = await pdfOf(free(lost));
        expect(printed.lostImages, 1);
        expect(
          printed.spots.map((s) => s.id),
          isNot(contains(PaperSpot.image(lost))),
        );
        final draft = await pdfOf(free(lost), draft: true);
        expect(draft.spots.map((s) => s.id), contains(PaperSpot.image(lost)));
      });
    });

    test('التنظيف يبقي المستعمل فقط', () async {
      files.files.addAll({'a': Uint8List(1), 'b': Uint8List(1)});
      await PaperImages.clean({'b'});
      expect(files.files.keys, ['b']);
    });
  });

  test('الحفظ والقراءة وتكرار السؤال', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = PapersStore(prefs);
    final paper = paperOf([
      pairs(2, mix: 4),
      Branch(
        type: BranchType.table,
        headerRow: false,
        optionCount: 4,
        items: [
          Question(
            text: 'x',
            image: const ExamImage(
              id: 'pic',
              ratio: 0.7,
              width: 0.35,
              place: ImagePlace.beside,
            ),
          ),
        ],
      ),
    ]);
    await store.save(paper);
    final back = PapersStore(prefs);
    expect(back.imageIds, {'pic'});
    expect(back.byId(paper.id)!.toJson(), paper.toJson());

    final editor = PaperEditor(store, paper)..duplicateQuestion();
    final [first, second] = editor.paper.questions;
    expect(second.branches[0].mix, 4);
    expect(second.branches[1].headerRow, isFalse);
    expect(second.branches[1].items.first.image!.id, 'pic');
    expect(
      second.branches[1].items.first.id,
      isNot(first.branches[1].items.first.id),
    );
    editor.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  testWidgets('شكل هندسي ثم تعديله، وحفظ نسخة من الورقة', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    List<ExamDraft> papers() => PapersStore(prefs).list(sort: PaperSort.newest);
    Future<void> work(Finder button) => tester.runAsync(() async {
      await tester.tap(button);
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
      }
    });

    // المعادلات بوضعيها في كل مادة.
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('معادلة رياضية'));
    await tester.pumpAndSettle();
    expect(find.text('قوانين الرياضيات'), findsOneWidget);
    await tester.tap(find.text('كيمياء'));
    await tester.pumpAndSettle();
    expect(find.text('رموز كيميائية'), findsOneWidget);
    await tester.tap(find.text('رياضيات وفيزياء'));
    await tester.pumpAndSettle();
    expect(find.text('قوانين الرياضيات'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شكل هندسي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مثلث قائم'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextFormField).at(3), '6 cm');
    await tester.pump();
    await work(find.text('إدراج'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final image =
        papers().first.questions.first.branches.last.items.last.image!;
    expect(image.shape!.kind.name, 'rightTriangle');
    expect(image.shape!.sides.first, '6 cm');
    expect(files.files, hasLength(1));

    await tester.ensureVisible(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تعديل الشكل'));
    await tester.pumpAndSettle();
    expect(find.text('6 cm'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('خيارات السؤال'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ نسخة من الورقة'));
    await tester.pumpAndSettle();
    expect(papers(), hasLength(2));
    expect(papers().where((p) => p.title.endsWith('(نسخة)')), hasLength(1));
    expect(find.textContaining('حُفظت في أوراقي'), findsOneWidget);
  });

  test('جدول داخل السؤال: يُحفظ ويُطبع وينقسم على الصفحات', () async {
    final table = ExamTable.empty(rows: 20, columns: 4)
      ..cells[0][0] = 'المادة'
      ..cells[19][3] = 'الأخيرة'
      ..headerRow = false;
    final back = ExamTable.fromJson(jsonDecode(jsonEncode(table.toJson())))!;
    expect(back.toJson(), table.toJson());
    expect(ExamTable.fromJson({'cells': <Object>[]}), isNull);
    back.resize(rows: 2, columns: 3);
    expect(back.cells, [
      ['المادة', '', ''],
      ['', '', ''],
    ]);

    final one = Question(text: 'من الجدول احسب المعدل', table: table);
    expect(Question(table: table).isBlank, isFalse);
    final paper = ExamDraft(
      title: 't',
      subject: Subject.math,
      kind: PaperKind.monthly,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      onePage: false,
      questions: [
        for (var i = 0; i < 3; i++)
          ExamQuestion(
            branches: [
              Branch(items: [one]),
            ],
          ),
      ],
    );
    final pdf = await buildPaperPdf(paper, await PdfFontFiles.forPaper(paper));
    expect(pdf.spots.map((s) => s.page).toSet().length, greaterThan(1));
    for (final spot in pdf.spots) {
      expect(spot.area.bottom, lessThanOrEqualTo(1), reason: spot.id);
    }
    expect(pdf.spots.map((s) => s.id), contains(PaperSpot.table(one)));
  });

  testWidgets('الواجهة: مطابقة وجدول وصورة', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugPickImage = (_) async => png(200, 100);
    addTearDown(() => debugPickImage = null);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    List<Branch> saved() =>
        PapersStore(prefs)
            .list(sort: PaperSort.newest)
            .first
            .questions
            .first
            .branches;
    Future<void> more(String label) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(label),
        60,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await more('مطابقة بين عمودين');
    expect(find.byType(TextField), findsNWidgets(7));
    await tester.enterText(find.byType(TextField).at(1), 'القوة');
    await tester.enterText(find.byType(TextField).at(2), 'نيوتن');
    await tester.pump(const Duration(seconds: 1));
    expect(saved().single.items.first.options, ['نيوتن']);

    await more('جدول');
    await tester.tap(find.text('فرع مستقل'));
    await tester.pump();
    await tester.tap(find.text('إدراج'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final cells = find.descendant(
      of: find.byType(Table),
      matching: find.byType(TextField),
    );
    expect(cells, findsNWidgets(9));
    await tester.ensureVisible(cells.at(4));
    await tester.enterText(cells.at(4), 'خلية');
    await tester.pump(const Duration(seconds: 1));
    expect(saved().last.items[1].options.first, 'خلية');
    await tester.tap(find.byTooltip('صف جديد'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved().last.items, hasLength(4));

    // الجدول لا يقبل صورة، فتأتي في فرع جديد بعده.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await more('صورة');
    await tester.runAsync(() async {
      await tester.tap(find.text('من صور الجهاز'));
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
      }
    });
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved(), hasLength(3));
    expect(saved().last.items.single.image!.ratio, closeTo(0.5, 0.01));
    expect(files.files, hasLength(1));

    await tester.ensureVisible(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بجانب النص'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved().last.items.single.image!.place, ImagePlace.beside);
    expect(tester.takeException(), isNull);

    // امتلاء المساحة يُخبر المدرس ولا يغيّر الورقة.
    files.full = true;
    await tester.ensureVisible(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات الصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استبدال الصورة'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('من صور الجهاز'));
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('لم تُحفظ الصورة'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  test('أسطر الإجابة لكل فقرة وحدها، والعدد العام يعم الكل', () async {
    final branch = Branch(
      type: BranchType.explain,
      answerLines: 1,
      items: [
        Question(text: 'أولى', answerLines: 5),
        Question(text: 'ثانية'),
        Question(text: 'ثالثة', answerLines: 0),
      ],
    );
    expect(branch.items.map(branch.linesOf), [5, 1, 0]);
    expect(Branch.fromJson(branch.toJson()).items.map((q) => q.answerLines), [
      5,
      null,
      0,
    ]);
    final pdf = await pdfOf(paperOf([branch]));
    double top(int i) =>
        pdf.spots.firstWhere((s) => s.id == branch.items[i].id).area.top;
    expect(top(1) - top(0), greaterThan((top(2) - top(1)) * 2));
    branch.setAllLines(2);
    expect(branch.items.map(branch.linesOf), [2, 2, 2]);
  });

  testWidgets('الشريط تحت الجملة: نقطة وفرع وأسطر', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    List<Branch> saved() =>
        PapersStore(prefs)
            .list(sort: PaperSort.newest)
            .first
            .questions
            .first
            .branches;
    expect(find.text('+ فرع'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'عرّف القوة');
    await tester.pumpAndSettle();
    expect(find.text('+ فرع'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('زيادة أسطر الإجابة'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('إنقاص أسطر الإجابة'));
    await tester.pumpAndSettle();
    // المؤشر بقي في الجملة، فالشريط ظاهر.
    expect(find.text('+ فرع'), findsOneWidget);

    await tester.tap(find.text('+ نقطة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'نقطة ثانية');
    await tester.pumpAndSettle();
    expect(find.text('أسطر الإجابة: 2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('+ فرع'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final branches = saved();
    expect(branches, hasLength(2));
    expect(branches.first.items.map((q) => q.answerLines), [2, null]);
    expect(find.text('+ فرع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('عنوان السؤال يُطبع حتى مع فرع نص حر واحد', () async {
    final paper = paperOf([
      Branch(
        items: [
          Question(text: 'أولى'),
          Question(text: 'ثانية'),
        ],
      ),
    ]);
    final ids = [for (final s in (await pdfOf(paper)).spots) s.id];
    final question = paper.questions.first;
    expect(ids, [
      PaperSpot.header,
      PaperSpot.title(question),
      for (final q in question.branches.first.items) q.id,
    ]);
  });
}
