import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/screens/support_sheet.dart';

void main() {
  testWidgets('الدعم من الإعدادات: الروابط صحيحة، والفشل ينسخ', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final opened = <String>[];
    final before = openLink;
    addTearDown(() => openLink = before);
    openLink = (uri) async {
      opened.add('$uri');
      return uri.scheme != 'tel';
    };
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('التواصل مع الدعم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التواصل مع الدعم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('واتساب'));
    await tester.pumpAndSettle();
    expect(opened.last, startsWith('https://wa.me/9647717000138?text='));
    await tester.tap(find.text('إيميل'));
    await tester.pumpAndSettle();
    expect(opened.last, startsWith('mailto:${Support.email}?subject='));
    await tester.tap(find.text('اتصال'));
    await tester.pumpAndSettle();
    expect(opened.last, 'tel:+9647717000138');
    expect(find.textContaining('نُسخ: ${Support.phone}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
