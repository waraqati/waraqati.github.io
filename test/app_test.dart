import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/app/appearance.dart';
import 'package:waraqati/app/theme.dart';
import 'package:waraqati/styles/focus/subject_look.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/screens/equation_screen.dart';
import 'package:waraqati/widgets/print_fonts.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/paper_editor.dart';
import 'package:waraqati/state/papers_store.dart';
import 'package:waraqati/styles/focus/paper_settings_screen.dart';

Future<void> pumpApp(WidgetTester tester, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final font in PrintFont.values) {
      await PrintFonts.load(font);
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('الرئيسية تظهر من اليمين إلى اليسار', (tester) async {
    await pumpApp(tester);
    expect(find.text('أي مادة اليوم؟'), findsOneWidget);
    expect(find.textContaining('لا توجد أوراق بعد'), findsOneWidget);
    final first = tester.getCenter(find.text('الفيزياء'));
    final last = tester.getCenter(find.text('العربي'));
    expect(first.dx, greaterThan(last.dx));
  });

  testWidgets('الإعدادات ثم حول التطبيق ثم الرجوع', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حول التطبيق'));
    await tester.pumpAndSettle();
    expect(find.text('Amer hani'), findsOneWidget);
    expect(find.text('© 2026 Amer hani'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('أوراقي'), findsOneWidget);
  });

  testWidgets('خيار الترتيب يُحفظ', (tester) async {
    await pumpApp(tester);
    await tester.ensureVisible(find.byTooltip('ترتيب الأوراق'));
    await tester.tap(find.byTooltip('ترتيب الأوراق'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأقدم'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(HomeController(prefs).sort, PaperSort.oldest);
  });

  testWidgets('كل المواد تظهر عند التوسيع', (tester) async {
    await pumpApp(tester);
    expect(find.text('الإسلامية'), findsNothing);
    await tester.tap(find.textContaining('كل المواد'));
    await tester.pumpAndSettle();
    for (final subject in Subject.values) {
      expect(find.text(subject.label), findsOneWidget);
    }
  });

  testWidgets('لا تجاوز للحدود مع خط نظام كبير', (tester) async {
    await pumpApp(tester, textScale: 1.6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('إنشاء ورقة ثم تعديلها ثم بقاؤها بعد إعادة التشغيل', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 أسئلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 أسئلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    expect(find.text('س3'), findsOneWidget);
    expect(find.text('س4'), findsNothing);
    expect(find.text('محفوظ على الجهاز، المجموع 100'), findsOneWidget);
    await tester.tap(find.text('الفيزياء، امتحان شهري'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'فيزياء الشهر الأول');
    // رجوع فوري قبل انتهاء مهلة الحفظ.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('فيزياء الشهر الأول'), findsOneWidget);

    await pumpApp(tester);
    expect(find.text('فيزياء الشهر الأول'), findsOneWidget);
    expect(find.textContaining('3 أسئلة'), findsOneWidget);
    expect(find.text('ورقة واحدة'), findsOneWidget);
  });

  testWidgets('نسخ ثم حذف من القائمة', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await PapersStore(prefs).create(
      subject: Subject.math,
      kind: PaperKind.daily,
      grade: 'الثالث المتوسط',
      questions: 2,
    );
    await pumpApp(tester);
    Future<void> menu(String item) async {
      final button = find.byTooltip('خيارات الورقة').first;
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    await menu('نسخ وتعديل');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(PapersStore(prefs).count, 2);
    await menu('حذف');
    await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
    await tester.pumpAndSettle();
    expect(PapersStore(prefs).count, 1);
  });

  testWidgets('شاشات الورقة لا تتجاوز الحدود مع خط كبير', (tester) async {
    await pumpApp(tester, textScale: 1.6);
    await tester.tap(find.text('العربي'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    for (final insert in ['اختيار', 'صح وخطأ', 'فراغات']) {
      await tester.tap(find.text(insert));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField).last, 'نص طويل ' * 8);
      await tester.tap(find.byTooltip('إنهاء الكتابة'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('إعدادات الورقة'));
    await tester.pumpAndSettle();
    expect(find.text('معلومات الورقة والترويسة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('كتابة سؤال اختيار مع خيارات ثم فقرة ثم تراجع', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await pumpApp(tester);
    await tester.tap(find.text('الكيمياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    // سؤال حر: بلا حقل عنوان.
    expect(find.text('عنوان السؤال (اختياري)'), findsNothing);

    await tester.tap(find.text('اختيار'));
    await tester.pumpAndSettle();
    expect(find.text('عنوان السؤال (اختياري)'), findsOneWidget);
    expect(find.text('اختر الإجابة الصحيحة'), findsOneWidget);
    expect(find.byTooltip('إنهاء الكتابة'), findsOneWidget);

    Finder field(String hint) =>
        find.ancestor(of: find.text(hint), matching: find.byType(TextField));
    await tester.enterText(field('نص السؤال'), 'رمز الصوديوم');
    await tester.enterText(field('الخيار 1'), 'Na');
    await tester.enterText(field('الخيار 2'), 'K');
    await tester.pumpAndSettle();
    expect(find.byTooltip('إنهاء الكتابة'), findsOneWidget);

    await tester.tap(find.byTooltip('فقرة جديدة'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byTooltip('تراجع'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNothing);
    expect(find.text('رمز الصوديوم'), findsOneWidget);
    await tester.tap(find.byTooltip('تراجع'));
    await tester.pumpAndSettle();
    expect(find.text('K'), findsNothing);
    expect(find.text('Na'), findsOneWidget);
    await tester.tap(find.byTooltip('إعادة'));
    await tester.pumpAndSettle();
    expect(find.text('K'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));

    final item = PapersStore(prefs)
        .list(sort: PaperSort.newest)
        .single
        .questions
        .first
        .branches
        .single
        .items
        .single;
    expect(item.text, 'رمز الصوديوم');
    expect(item.options.take(2), ['Na', 'K']);
  });

  testWidgets('زر الفراغ يضيف النقاط ويُبقي المؤشر', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('العربي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فراغات'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'عاصمة العراق');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إضافة فراغ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('عاصمة العراق ....'), findsOneWidget);
    expect(find.byTooltip('إنهاء الكتابة'), findsOneWidget);
  });

  testWidgets('ورقة الإنكليزي من اليسار وبعناوين إنكليزية', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('الإنكليزي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    expect(find.text('Q1'), findsOneWidget);
    // كل كتابة في شاشة الورقة الإنكليزية إنكليزية.
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(text.data ?? '', isNot(contains(RegExp('[ء-ي]'))));
    }
    await tester.tap(find.text('Choice'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the correct answer'), findsOneWidget);
    expect(find.text('A)'), findsOneWidget);
  });

  testWidgets('درجة السؤال ولوحة الفرع', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    // خمسة أسئلة من 100: كل سؤال 20 تلقائياً، واليدوي يغيّر ما بقي.
    await tester.tap(find.text('20 درجة'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'الدرجة');
    expect(find.text('تلقائي: 20'), findsOneWidget);
    await tester.enterText(field, '٤٠');
    await tester.pumpAndSettle();
    expect(find.text('توزيع تلقائي'), findsOneWidget);
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('40 درجة'), findsOneWidget);
    await tester.tap(find.text('س2'));
    await tester.pumpAndSettle();
    expect(find.text('15 درجة'), findsOneWidget);
    await tester.tap(find.text('س1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('40 درجة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('توزيع تلقائي'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('20 درجة'), findsOneWidget);

    await tester.tap(find.text('نص حر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مسألة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('زيادة أسطر الإجابة لكل فقرة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('حل المسائل الآتية'), findsOneWidget);
    expect(find.text('أسطر الإجابة: 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('شاشة المعاينة تفتح وأزرارها جاهزة بلا طابعة', (tester) async {
    const channel = MethodChannel('net.nfet.printing');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => 1,
    );
    await pumpApp(tester, textScale: 1.3);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('معاينة وطباعة'));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('صفحة واحدة بخط 14'), findsOneWidget);
    expect(find.text('لن يُطبع الفارغ: 5 أسئلة'), findsOneWidget);
    await tester.pump(const Duration(seconds: 21));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('الورقة جاهزة للطباعة'), findsOneWidget);
  });

  testWidgets('الغامق والحجم واللون على التحديد ثم التراجع', (tester) async {
    await pumpApp(tester, textScale: 1.3);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, 'قوة الجسم');
    await tester.pumpAndSettle();
    TextEditingController text() => tester.widget<TextField>(field).controller!;
    text().selection = const TextSelection(baseOffset: 4, extentOffset: 9);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('غامق'));
    await tester.pumpAndSettle();
    expect(text().text, 'قوة **الجسم**');
    expect(text().selection.textInside(text().text), 'الجسم');

    await tester.tap(find.byTooltip('الخط والحجم واللون'));
    await tester.pumpAndSettle();
    expect(find.text('النص المحدد'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('حجم 18'));
    await tester.tap(find.byTooltip('حجم 18'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('أحمر'));
    await tester.pumpAndSettle();
    expect(text().text, 'قوة [[18:[[#C62828:**الجسم**]]]]');
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('تراجع'));
      await tester.pumpAndSettle();
    }
    expect(text().text, 'قوة الجسم');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('إعدادات الورقة: كل الأقسام بخط كبير', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final store = PapersStore(prefs);
    final paper = (await store.create(
      subject: Subject.physics,
      kind: PaperKind.monthly,
      grade: '',
      questions: 1,
    ))!;
    final editor = PaperEditor(store, paper);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        home: PaperSettingsScreen(editor: editor, onPreview: () {}),
      ),
    );
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: text);
    }

    Future<void> write(String label, String value) async {
      final field = find.widgetWithText(TextField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    await tap('خط الأسئلة');
    await tap('نوع الخط');
    await tap('أميري');
    expect(paper.style.font, PrintFont.amiri);
    await tap('معلومات الورقة والترويسة');
    await write('الجهة فوق اسم المدرسة', 'مديرية تربية البصرة');
    await write('عنوان الامتحان وسط الترويسة', 'امتحان الشهر الأول');
    await tap('التذييل');
    await write('عبارة في آخر الورقة', 'مع تمنياتي لكم بالنجاح');
    await tap('توقيع المدرّس والمدير');
    await write('اسم المدير', 'علي حسن');
    await tap('خيارات متقدمة');
    await tap('إطار حول الصفحة');
    await tap('معلومات الورقة والترويسة');
    await write('اسم المدرسة', 'ثانوية البصرة');
    await tap('B');
    await tap('حجم الخط');
    await tap('16');
    await tap('التذييل');
    await tap('نوع الخط');
    await tap('نسخ');

    expect(paper.style.headerFont.size, 16);
    expect(paper.style.headerFont.font, isNull);
    expect(paper.style.footerFont.font, PrintFont.naskh);
    expect(paper.style.font, PrintFont.amiri);
    expect(paper.heading, 'امتحان الشهر الأول');
    expect(paper.school, 'ثانوية البصرة');
    expect(paper.form, 'B');
    expect(ExamDraft.fromJson(paper.toJson()).form, 'B');
    expect(paper.style.authority, 'مديرية تربية البصرة');
    expect(paper.style.footerText, 'مع تمنياتي لكم بالنجاح');
    expect(paper.style.principal, 'علي حسن');
    expect(paper.style.border, isTrue);
    editor.dispose();
    await tester.pump();
  });

  testWidgets('زر المعادلة حسب المادة، والإدراج والتعديل', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await pumpApp(tester);
    await tester.tap(find.text('العربي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    expect(find.text('معادلة'), findsNothing);
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    expect(find.text('معادلة رياضية'), findsOneWidget);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'السرعة');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إدراج معادلة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'v = {d|t}');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('إدراج'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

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
    expect(saved(), 'السرعة ⟦v = {d|t}⟧');
    expect(tester.takeException(), isNull);

    // المؤشر بجانب المعادلة، فالزر يصير للتعديل.
    await tester.tap(find.byTooltip('تعديل المعادلة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a = {v|t}');
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(saved(), 'السرعة ⟦a = {v|t}⟧');
    expect(find.text('معاينة'), findsOneWidget);
  });

  testWidgets('شاشة المعادلة بخط كبير وشاشة ضيقة مع الكيبورد', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      const MaterialApp(home: EquationScreen(subject: Subject.chemistry)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('أزرار الرموز لا تحدد النص ولا تمسحه', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: EquationScreen(subject: Subject.physics)),
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    await tester.tap(find.text('قوانين الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أساسي'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('كسر'));
    await tester.pumpAndSettle();
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.text, '{|}');
    expect(
      field.controller!.selection,
      const TextSelection.collapsed(offset: 1),
    );
  }, variant: TargetPlatformVariant.all());

  testWidgets('تنسيق صيغة السؤال ونوع خطها من نافذة الخيارات', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    await pumpApp(tester);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('فراغات'));
    await tester.pumpAndSettle();
    Branch saved() =>
        PapersStore(prefs)
            .list(sort: PaperSort.newest)
            .first
            .questions
            .first
            .branches
            .first;

    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    expect(find.byTooltip('غامق'), findsNothing);
    final prompt = find.widgetWithText(TextField, 'صيغة السؤال');
    await tester.tap(prompt);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byTooltip('غامق'), findsOneWidget);

    // حقل فارغ: التنسيق يبدأ من الصيغة الجاهزة.
    await tester.tap(find.byTooltip('خط تحته'));
    await tester.pump(const Duration(seconds: 1));
    expect(saved().prompt, startsWith('__'));

    await tester.enterText(prompt, 'أكمل ما يأتي');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الخط والحجم واللون'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خط أميري'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('حجم 18'));
    await tester.pump(const Duration(seconds: 1));
    expect(saved().prompt, '[[@amiri:[[18:أكمل ما يأتي]]]]');
    expect(tester.takeException(), isNull);

    // الكلمات المعطاة بالأدوات نفسها، ثم تغيير النوع والحقل نشط.
    await tester.enterText(
      find.widgetWithText(TextField, 'كلمات معطاة (اختياري)'),
      'قوة، شغل',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('غامق'));
    await tester.pump(const Duration(seconds: 1));
    expect(saved().givenWords, '**قوة، شغل**');
    await tester.scrollUntilVisible(
      find.text('مسألة'),
      -60,
      scrollable: find
          .ancestor(of: prompt, matching: find.byType(Scrollable))
          .first,
    );
    await tester.tap(find.text('مسألة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('أكمل ما يأتي', findRichText: true), findsOneWidget);
    expect(find.byTooltip('غامق'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('مظهر التطبيق: يتغير فوراً ويُحفظ', (tester) async {
    addTearDown(() => AppColors.palette = AppPalette.vivid);
    await pumpApp(tester);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('نمط التركيز، ملوّن، فاتح، خط عادي'), findsOneWidget);
    await tester.tap(find.text('مظهر التطبيق'));
    await tester.pumpAndSettle();
    Future<void> pick(String text) async {
      await tester.scrollUntilVisible(find.text(text), 80);
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    expect(find.text('عنابي'), findsNothing);
    await pick('هادئ');
    await pick('عنابي');
    await pick('ليلي');
    await pick('كبير جداً');
    expect(AppColors.palette.dark, isTrue);
    expect(
      Theme.of(tester.element(find.text('ليلي'))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('هادئ عنابي، ليلي، خط كبير جداً'),
      findsOneWidget,
    );
    // الشاشة التي كانت مفتوحة خلفها تغيّرت أيضاً.
    final title = tester.widget<ListTile>(find.byType(ListTile).first);
    expect((title.leading! as Icon).color, AppColors.palette.primary);

    await pumpApp(tester);
    expect(AppColors.palette.dark, isTrue);
    expect(AppColors.palette.calm, isTrue);
  });

  testWidgets('حسب الجهاز يتبع إضاءة الجهاز', (tester) async {
    addTearDown(() => AppColors.palette = AppPalette.vivid);
    SharedPreferences.setMockInitialValues({
      'waraqati_exams.look_lighting': 'system',
    });
    await pumpApp(tester);
    expect(AppColors.palette.dark, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(AppColors.palette.dark, isTrue);
  });

  testWidgets('تغيّر الإضاءة أثناء الكتابة لا يمس النص', (tester) async {
    addTearDown(() => AppColors.palette = AppPalette.vivid);
    SharedPreferences.setMockInitialValues({
      'waraqati_exams.look_lighting': 'system',
      'waraqati_exams.look_text': 'huge',
    });
    await pumpApp(tester);
    await tester.tap(find.text('الفيزياء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ الورقة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'قوة ⟦{a|b}⟧');
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'قوة ⟦{a|b}⟧');
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.style!.color, AppColors.palette.ink);
    await tester.pump(const Duration(seconds: 2));
  });

  test('كل مظهر مقروء: تباين الكتابة على كل لون', () {
    addTearDown(() => AppColors.palette = AppPalette.vivid);
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05;
      final y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final dark in [false, true]) {
      for (final accent in [null, ...Accent.values]) {
        final p = AppPalette.of(accent: accent?.color, dark: dark);
        AppColors.palette = p;
        final pairs = {
          'ink/tint': (p.ink, p.tint),
          'muted/tint': (p.muted, p.tint),
          'muted/surface': (p.muted, p.surface),
          'primary/surface': (p.primary, p.surface),
          'primary/tint': (p.primary, p.tint),
          'onPrimary': (p.onPrimary, p.primary),
          'bar': (Colors.white, p.bar),
          for (final s in Subject.values) ...{
            '$s': (SubjectLook.of(s).onColor, SubjectLook.of(s).color),
            '$s soft': (SubjectLook.of(s).onSoft, SubjectLook.of(s).soft),
            '$s accent': (SubjectLook.of(s).accent, p.tint),
            '$s button': (
              SubjectLook.of(s).onButton,
              SubjectLook.of(s).onColor,
            ),
          },
        };
        for (final MapEntry(:key, :value) in pairs.entries) {
          expect(
            contrast(value.$1, value.$2),
            greaterThan(4.5),
            reason: '$key $accent dark=$dark',
          );
        }
      }
    }
  });
}
