import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/math/equations.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';
import 'package:waraqati/pdf/quran_shapes.dart';
import 'package:waraqati/quran/quran.dart';
import 'package:waraqati/quran/quran_ref.dart';
import 'package:waraqati/quran/quran_view.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Quran quran;
  setUpAll(() async => quran = await loadQuranScreen());

  test('عدد السور والآيات، ومواضع معروفة', () {
    expect(quran.suras, hasLength(114));
    expect(quran.suras.fold(0, (n, s) => n + s.count), 6236);
    expect(quran.sura(2).name, 'البقرة');
    expect(quran.sura(2).count, 286);
    expect(quran.sura(114).name, 'الناس');
    expect(quran.text(1, 1), startsWith('بِسْمِ'));
    expect(Quran.fold(quran.text(112, 1)), 'قل هو الله احد');
    expect(Quran.fold(quran.text(114, 6)), 'من الجنه والناس');
  });

  test('كل كلمة في المصحف لها رسم في PDF، والكلمات لا تنقص حرفاً', () async {
    final shapes = await QuranShapes.load();
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= quran.sura(s).count; a++) {
        final words = quran.words(s, a);
        expect(words.join(' '), quran.text(s, a));
        final pieces = quran.pieces(QuranRef(s, a, a));
        for (final p in pieces) {
          expect(shapes.word(p).width, greaterThan(0));
        }
      }
    }
  });

  group('البحث', () {
    test('بالنص بلا تشكيل، وبرسم إملائي مختلف', () {
      expect(
        quran.search('الله لا اله الا هو الحي القيوم'),
        contains((2, 255)),
      );
      expect(quran.search('قل هو الله احد'), [(112, 1)]);
      expect(quran.search('خلق السماوات والارض'), isNotEmpty);
      expect(quran.search('إِنَّا أَعْطَيْنَاكَ'), [(108, 1)]);
      expect(quran.search('ها انتم هؤلاء حاججتم'), [(3, 66)]);
      expect(quran.search('زقزق'), isEmpty);
    });

    test('بالسورة والرقم', () {
      expect(quran.search('البقرة 255'), [(2, 255)]);
      expect(quran.search('سورة البقرة آية ٢٥٥'), [(2, 255)]);
      expect(quran.search('2:255'), [(2, 255)]);
      expect(quran.search('بقرة 5'), [(2, 5)]);
      expect(quran.search('البقرة 999'), isEmpty);
      expect(quran.surasNamed('الكهف'), [18]);
      expect(quran.surasNamed(''), hasLength(114));
    });
  });

  test('الموضع يُكتب ويُقرأ كما هو', () {
    for (final ref in const [
      QuranRef(2, 255, 255),
      QuranRef(2, 255, 257, numbers: false),
      QuranRef(2, 282, 282, firstWord: 3, lastWord: 9, name: true),
      QuranRef(18, 1, 2, firstWord: 4),
    ]) {
      expect(QuranRef.parse(ref.source)!.source, ref.source);
      expect(
        equationsIn('x ${wrapEquation(ref.source)}').single.$3,
        ref.source,
      );
    }
    for (final bad in ['q:', 'q:0:1-1', 'q:115:1-1', 'q:2:5-3', 'a+b']) {
      expect(QuranRef.parse(bad), isNull);
    }
    expect(quran.pieces(const QuranRef(1, 9, 9)), isEmpty);
  });

  test('الجزء من الآية: بلا رقم إن قُطع آخرها', () {
    final part = quran.shown(
      const QuranRef(112, 1, 1, firstWord: 1, lastWord: 2),
    );
    expect(part, '﴿ ${quran.words(112, 1).sublist(1, 3).join(' ')} ﴾');
    final two = quran.shown(const QuranRef(112, 1, 2));
    expect(two, contains('\u06DD١'));
    expect(two, contains('\u06DD٢'));
  });

  test('الآيات تُطبع وتنكسر على أسطر، ولا تُحمّل لورقة بلا آيات', () async {
    ExamDraft paper(String text) => ExamDraft(
      title: '',
      subject: Subject.islamic,
      kind: PaperKind.daily,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      questions: [
        ExamQuestion(
          branches: [
            Branch(items: [Question(text: text)]),
          ],
        ),
      ],
    );
    Future<double> height(String text) async {
      final p = paper(text);
      final pdf = await buildPaperPdf(p, await PdfFontFiles.forPaper(p));
      expect(pdf.missing, isEmpty);
      return pdf.spots.last.area.height;
    }

    final short = await height('قال تعالى ⟦q:112:1-1⟧ ما المعنى؟');
    final long = await height('قال تعالى ⟦q:2:282-282;s⟧ ما المعنى؟');
    expect(long, greaterThan(short * 6));
    // مرجع لا وجود له لا يوقف الطباعة.
    await height('قال ⟦q:1:90-91⟧ نص');
  });

  testWidgets('إدراج آية من البحث ثم تعديلها', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('كل المواد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإسلامية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    String saved() =>
        PapersStore(prefs)
            .list(sort: PaperSort.newest)
            .first
            .questions
            .first
            .branches
            .first
            .items
            .first
            .text;

    await tester.enterText(find.byType(TextField), 'قال تعالى');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إدراج آية'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'قل هو الله');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الإخلاص، الآية 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ الآية التالية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إدراج'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved(), 'قال تعالى ⟦q:112:1-2⟧');
    expect(tester.takeException(), isNull);

    // المؤشر بجانبها: تعديل، وأخذ جزء بضغطتين.
    await tester.tap(find.byTooltip('تعديل الآية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف الأخيرة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(quran.words(112, 1)[1]));
    await tester.pumpAndSettle();
    expect(find.textContaining('آخر كلمة تريدها'), findsOneWidget);
    await tester.tap(find.text(quran.words(112, 1)[2]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved(), 'قال تعالى ⟦q:112:1-1;w1-2⟧');
    expect(tester.takeException(), isNull);
  });

  testWidgets('أبيات الشعر: صدر وعجز', (tester) async {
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
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أبيات شعر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'شطر أول');
    await tester.enterText(find.byType(TextField).at(2), 'شطر ثان');
    await tester.pump(const Duration(seconds: 1));
    final paper = PapersStore(prefs).list(sort: PaperSort.newest).first;
    final branch = paper.questions.first.branches.first;
    expect(branch.type, BranchType.poem);
    expect(branch.items.first.text, 'شطر أول');
    expect(branch.items.first.options, ['شطر ثان']);
    final pdf = await tester.runAsync(
      () async => buildPaperPdf(paper, await PdfFontFiles.forPaper(paper)),
    );
    final first = pdf!.spots.firstWhere((s) => s.id == branch.items.first.id);
    final second = pdf.spots.firstWhere((s) => s.id.contains('option0'));
    // على السطر نفسه، والصدر يميناً.
    expect(first.area.top, second.area.top);
    expect(first.area.left, greaterThan(second.area.right));
    expect(tester.takeException(), isNull);
  });

  test('ملف الأشكال مقروء', () async {
    final raw = await rootBundle.loadString('assets/quran/shapes.json');
    expect((jsonDecode(raw) as Map)['words'], hasLength(greaterThan(20000)));
  });
}
