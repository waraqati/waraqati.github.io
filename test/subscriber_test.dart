import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/screens/cloud_sheet.dart';
import 'package:waraqati/screens/email_sheet.dart';
import 'package:waraqati/state/subscriber.dart';
import 'package:waraqati/state/subscriber_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('waraqati/accounts');

  test('قبول الإيميل وتنظيفه', () {
    expect(Subscriber.clean(' Ali.H٨٦@Gmail.com\u200F '), 'ali.h86@gmail.com');
    for (final good in [
      'a@b.co',
      'ali.h86@gmail.com',
      'x_y+1@uobasrah.edu.iq',
    ]) {
      expect(Subscriber.problem(good), isNull, reason: good);
    }
    for (final bad in [
      '',
      'علي',
      'ali@',
      'ali@gmail',
      '@gmail.com',
      'a b',
      'a..b@gmail.com',
      'علي@gmail.com',
    ]) {
      expect(Subscriber.problem(bad), isNotNull, reason: bad);
    }
    expect(Subscriber.problem('ali@gmail.con'), contains('gmail.com'));
  });

  test('بلا إنترنت يبقى معلقاً ثم يُرسل مرة واحدة', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final sent = <String>[];
    var online = false;
    Future<bool> send(String email) async {
      if (online) sent.add(email);
      return online;
    }

    final first = Subscriber(prefs, send: send);
    await first.save('ali@gmail.com');
    expect(first.known, isTrue);
    expect(sent, isEmpty);

    online = true;
    final next = Subscriber(prefs, send: send);
    await pumpEventQueue();
    await next.sync();
    expect(sent, ['ali@gmail.com']);
    await next.save('sara@gmail.com');
    expect(sent, ['ali@gmail.com', 'sara@gmail.com']);
  });

  test('صيغة الإرسال إلى القاعدة', () async {
    http.Request? seen;
    var status = 200;
    final client = MockClient((request) async {
      seen = request;
      return http.Response('{}', status);
    });
    expect(await sendSubscriber('ali@gmail.com', client: client), isTrue);
    final write = (jsonDecode(seen!.body)['writes'] as List).single as Map;
    expect(write['update']['name'], endsWith('/subscribers/ali@gmail.com'));
    expect(write['updateTransforms'], hasLength(1));
    status = 403;
    expect(await sendSubscriber('ali@gmail.com', client: client), isFalse);
    final broken = MockClient((_) => throw http.ClientException('offline'));
    expect(await sendSubscriber('ali@gmail.com', client: broken), isFalse);
  });

  // هنا طريق كتابة الإيميل، وزر Google له اختباره.
  setUp(() => googleDoorForTest = false);
  tearDown(() => googleDoorForTest = null);

  Future<(SharedPreferences, List<bool>)> pump(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final results = <bool>[];
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => Subscriber(prefs),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(await ensureEmail(context)),
              child: const Text('طباعة'),
            ),
          ),
        ),
      ),
    );
    return (prefs, results);
  }

  testWidgets('لا طباعة بلا إيميل، ويُطلب مرة واحدة', (tester) async {
    final (prefs, results) = await pump(tester);
    await tester.tap(find.text('طباعة'));
    await tester.pumpAndSettle();
    // الإغلاق يلغي الطباعة.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(results, [false]);

    await tester.tap(find.text('طباعة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب إيميلك للمتابعة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ali@gmail.com');
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
    expect(prefs.getString('waraqati_exams.email'), 'ali@gmail.com');

    await tester.tap(find.text('طباعة'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(results, [false, true, true]);
  });

  testWidgets('أندرويد يقترح حساب الجهاز', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => 'teacher@gmail.com',
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final (_, results) = await pump(tester);
    await tester.tap(find.text('طباعة'));
    await tester.pumpAndSettle();
    expect(find.text('teacher@gmail.com'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(results, [true]);
  });
}
