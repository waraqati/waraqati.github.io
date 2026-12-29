import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/state/android_app.dart';

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => AndroidApp.offeredForTest = null);
  const invite = 'نزّل تطبيق ورقتي على هاتفك';

  testWidgets('متصفح أندرويد: دعوة في الرئيسية تنزّل الملف وتُغلق مرة', (
    tester,
  ) async {
    AndroidApp.offeredForTest = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    final copied = <Object?>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add(call.arguments);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    var downloads = 0;
    final before = AndroidApp.start;
    addTearDown(() => AndroidApp.start = before);
    AndroidApp.start = () => downloads++;
    SharedPreferences.setMockInitialValues({});
    await _open(tester);
    await tester.ensureVisible(find.text(invite));
    await tester.pumpAndSettle();
    await tester.tap(find.text(invite));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('تنزيل'));
    await tester.tap(find.text('تنزيل'));
    await tester.pumpAndSettle();
    expect(downloads, 1);
    await tester.ensureVisible(find.text('نسخ رابط التنزيل'));
    await tester.tap(find.text('نسخ رابط التنزيل'));
    await tester.pumpAndSettle();
    expect('$copied', contains('waraqati.apk'));
    expect(tester.takeException(), isNull);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('إخفاء دعوة التطبيق'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إخفاء دعوة التطبيق'));
    await tester.pumpAndSettle();
    expect(find.text(invite), findsNothing);
    await _open(tester);
    expect(find.text(invite), findsNothing);
  });

  testWidgets('داخل التطبيق: لا دعوة ولا زر تنزيل', (tester) async {
    AndroidApp.offeredForTest = false;
    SharedPreferences.setMockInitialValues({});
    await _open(tester);
    expect(find.text(invite), findsNothing);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('تنزيل تطبيق أندرويد'), findsNothing);
  });
}
