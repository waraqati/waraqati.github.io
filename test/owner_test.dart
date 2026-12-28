import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/screens/owner_screen.dart';
import 'package:waraqati/state/cloud.dart';
import 'package:waraqati/state/owner.dart';
import 'package:waraqati/state/papers_store.dart';
import 'package:waraqati/state/subscriber.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object> entry(String email, DateTime at) => {
    'fields': {
      'email': {'stringValue': email},
      'platform': {'stringValue': 'web'},
      'at': {'timestampValue': at.toUtc().toIso8601String()},
    },
  };

  Future<(SharedPreferences, List<http.Request>)> pump(
    WidgetTester tester, {
    int read = 200,
    Map<String, Object> saved = const {},
    String? google,
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final calls = <http.Request>[];
    final client = MockClient((request) async {
      calls.add(request);
      http.Response json(Object data, [int status = 200]) =>
          http.Response(jsonEncode(data), status);
      final path = request.url.path;
      if (path.endsWith(':signUp')) {
        return json({
          'error': {'message': 'EMAIL_EXISTS'},
        }, 400);
      }
      if (path.endsWith(':signInWithPassword')) {
        if ((jsonDecode(request.body) as Map)['password'] != 'right') {
          return json({
            'error': {'message': 'INVALID_LOGIN_CREDENTIALS'},
          }, 400);
        }
        return json({'idToken': 'T', 'refreshToken': 'R', 'expiresIn': '3600'});
      }
      if (path.endsWith('/token')) {
        return json({'id_token': 'T', 'expires_in': '3600'});
      }
      if (path.endsWith('/subscribers')) {
        if (read != 200) return json({}, read);
        expect(request.headers['Authorization'], 'Bearer T');
        return request.url.queryParameters['pageToken'] == null
            ? json({
                'documents': [entry('ali@gmail.com', DateTime.now())],
                'nextPageToken': 'P',
              })
            : json({
                'documents': [entry('sara@gmail.com', DateTime(2020))],
              });
      }
      return json({});
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => Subscriber(prefs)),
          ChangeNotifierProvider(
            create: (_) => Cloud(
              prefs,
              PapersStore(prefs),
              client: MockClient(
                (request) async => http.Response(
                  request.url.path.endsWith('/token')
                      ? '{"id_token":"T","refresh_token":"R","expires_in":"3600"}'
                      : '[{"readTime":"x"}]',
                  200,
                ),
              ),
            ),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                Owner(prefs, client: client, google: (_) async => google ?? ''),
          ),
        ],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: OwnerScreen(google: google != null),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (prefs, calls);
  }

  Future<void> login(WidgetTester tester, String password) async {
    await tester.enterText(find.byType(TextField).first, 'boss@gmail.com');
    await tester.enterText(find.byType(TextField).last, password);
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();
  }

  testWidgets('المالك يدخل ويرى كل الصفحات والبحث يعمل', (tester) async {
    final (prefs, _) = await pump(tester);
    await login(tester, 'wrong');
    expect(find.text('الإيميل أو كلمة السر غير صحيحة'), findsOneWidget);
    await login(tester, 'right');
    expect(find.text('ali@gmail.com'), findsOneWidget);
    expect(find.text('sara@gmail.com'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    expect(prefs.getString('waraqati_exams.owner'), 'R');
    await tester.enterText(find.byType(TextField), 'sara');
    await tester.pumpAndSettle();
    expect(find.text('ali@gmail.com'), findsNothing);
    await tester.tap(find.byTooltip('خروج'));
    await tester.pumpAndSettle();
    expect(prefs.getString('waraqati_exams.owner'), isNull);
    expect(find.text('دخول المالك'), findsOneWidget);
  });

  testWidgets('حساب غير المالك لا يرى شيئاً ولا يُحفظ', (tester) async {
    final (prefs, _) = await pump(tester, read: 403);
    await login(tester, 'right');
    expect(find.textContaining('لا يفتح القائمة'), findsOneWidget);
    expect(prefs.getString('waraqati_exams.owner'), isNull);
  });

  const account = {
    'waraqati_exams.cloud':
        '{"uid":"u","email":"boss@gmail.com","refresh":"R","cursor":"",'
        '"papers":{},"images":[]}',
  };

  testWidgets('من دخل بحسابه تُفتح له القائمة بلا دخول ثان', (tester) async {
    final (prefs, _) = await pump(tester, saved: account);
    expect(find.text('ali@gmail.com'), findsOneWidget);
    expect(prefs.getString('waraqati_exams.owner'), 'R');
  });

  testWidgets('مدرس آخر داخل بحسابه لا يرى القائمة', (tester) async {
    final (prefs, _) = await pump(tester, saved: account, read: 403);
    expect(find.textContaining('لا يفتح القائمة'), findsOneWidget);
    expect(find.text('ali@gmail.com'), findsNothing);
    expect(prefs.getString('waraqati_exams.owner'), isNull);
  });

  testWidgets('الدخول المحفوظ يفتح القائمة مباشرة', (tester) async {
    await pump(tester, saved: {'waraqati_exams.owner': 'R'});
    expect(find.text('ali@gmail.com'), findsOneWidget);
  });

  testWidgets('أول مرة: رابط كلمة السر يُرسل ولو كان الحساب موجوداً', (
    tester,
  ) async {
    final (_, calls) = await pump(tester);
    await tester.enterText(find.byType(TextField).first, 'boss@gmail.com');
    await tester.tap(find.text('أول مرة أو نسيت كلمة السر'));
    await tester.pumpAndSettle();
    expect(find.textContaining('أُرسل رابط'), findsOneWidget);
    expect(calls.last.url.path, endsWith(':sendOobCode'));
    expect(calls.last.body, contains('PASSWORD_RESET'));
  });

  testWidgets('الموقع: إيميل فقط ثم Google', (tester) async {
    final (prefs, _) = await pump(
      tester,
      google: '{"idToken":"T","refreshToken":"R"}',
    );
    await tester.enterText(find.byType(TextField), 'boss@gmail.com');
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();
    expect(find.text('ali@gmail.com'), findsOneWidget);
    expect(prefs.getString('waraqati_exams.owner'), 'R');
  });

  testWidgets('إغلاق نافذة Google لا يدخل', (tester) async {
    final (prefs, _) = await pump(
      tester,
      google: '{"error":"auth/popup-closed-by-user"}',
    );
    await tester.enterText(find.byType(TextField), 'boss@gmail.com');
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();
    expect(find.textContaining('أُغلقت نافذة Google'), findsOneWidget);
    expect(prefs.getString('waraqati_exams.owner'), isNull);
    await tester.tap(find.textContaining('الدخول بكلمة سر'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
