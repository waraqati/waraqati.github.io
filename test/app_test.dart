import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';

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
    expect(find.text('محفوظ على الجهاز'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'فيزياء الشهر الأول');
    await tester.pump();
    expect(find.text('جارٍ الحفظ…'), findsOneWidget);
    // رجوع فوري قبل انتهاء مهلة الحفظ.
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
    expect(find.text('معلومات الورقة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
