import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/state/home_controller.dart';

Future<void> pumpApp(WidgetTester tester, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ChangeNotifierProvider<HomeController>(
      create: (_) => HomeController(prefs),
      child: const WaraqatiApp(),
    ),
  );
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
}
