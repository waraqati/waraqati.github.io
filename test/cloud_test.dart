import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waraqati/app/app.dart';
import 'package:waraqati/images/image_files.dart';
import 'package:waraqati/images/paper_images.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/screens/cloud_sheet.dart';
import 'package:waraqati/state/cloud.dart';
import 'package:waraqati/state/home_controller.dart';
import 'package:waraqati/state/papers_store.dart';

class _Files implements ImageFiles {
  final Map<String, Uint8List> files = {};
  @override
  Future<void> put(String id, Uint8List bytes) async => files[id] = bytes;
  @override
  Future<Uint8List?> get(String id) async => files[id];
  @override
  Future<List<String>> ids() async => [...files.keys];
  @override
  Future<void> remove(String id) async => files.remove(id);
}

/// قاعدة صغيرة بشروط Firestore التي نعتمد عليها.
class _Server {
  final Map<String, Map<String, dynamic>> docs = {};
  int _clock = 0;
  bool offline = false;

  String _tick() =>
      DateTime.utc(2026)
          .add(Duration(milliseconds: ++_clock))
          .toIso8601String();

  late final http.Client client = MockClient((request) async {
    if (offline) throw http.ClientException('offline');
    http.Response json(Object data, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final path = request.url.path.replaceFirst('/v1/', '');
    if (path.endsWith(':commit')) {
      final writes = (jsonDecode(request.body) as Map)['writes'] as List;
      final results = <Object>[];
      for (final write in writes.cast<Map<String, dynamic>>()) {
        if (write['delete'] case final String name) {
          docs.remove(name);
          results.add({});
          continue;
        }
        final doc = write['update'] as Map<String, dynamic>;
        final name = doc['name'] as String;
        final wanted = write['currentDocument'] as Map?;
        final old = docs[name];
        if (wanted != null &&
            (wanted['exists'] == false
                ? old != null
                : wanted['updateTime'] != old?['updateTime'])) {
          return json({
            'error': {'status': 'FAILED_PRECONDITION'},
          }, 400);
        }
        final time = _tick();
        docs[name] = {
          'name': name,
          'fields': {
            ...doc['fields'] as Map<String, dynamic>,
            'at': {'timestampValue': time},
          },
          'updateTime': time,
        };
        results.add({'updateTime': time});
      }
      return json({'writeResults': results});
    }
    if (path.endsWith(':runQuery')) {
      final base = path.replaceFirst(':runQuery', '/papers/');
      final query = (jsonDecode(request.body) as Map)['structuredQuery'] as Map;
      final after =
          ((((query['where'] as Map?)?['fieldFilter'] as Map?)?['value']
                  as Map?)?['timestampValue']
              as String?) ??
          '';
      final found =
          docs.values
              .where((d) => (d['name'] as String).startsWith(base))
              .where((d) => (d['updateTime'] as String).compareTo(after) > 0)
              .toList()
            ..sort(
              (a, b) => (a['updateTime'] as String).compareTo(
                b['updateTime'] as String,
              ),
            );
      return json([
        for (final doc in found.take(query['limit'] as int)) {'document': doc},
        if (found.isEmpty) {'readTime': 'x'},
      ]);
    }
    if (docs[path] case final doc?) return json(doc);
    final list = docs.values
        .where((d) => (d['name'] as String).startsWith('$path/'))
        .toList();
    if (path.endsWith('/papers') || path.endsWith('/images')) {
      return json({if (list.isNotEmpty) 'documents': list});
    }
    return json({}, 404);
  });

  int count(String kind) =>
      docs.keys.where((k) => k.contains('/$kind/')).length;
}

class _Device {
  _Device(this.prefs, this.store, this.cloud);

  final SharedPreferences prefs;
  final PapersStore store;
  final Cloud cloud;

  static DateTime time = DateTime(2026, 12);

  static Future<_Device> open(_Server server, {String uid = 'u1'}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = PapersStore(
      prefs,
      clock: () => time = time.add(const Duration(seconds: 1)),
    );
    final cloud = Cloud(
      prefs,
      store,
      client: server.client,
      google: (_) async => jsonEncode({
        'idToken':
            'a.${base64Url.encode(utf8.encode(jsonEncode({'user_id': uid, 'email': '$uid@gmail.com'})))}.c',
        'refreshToken': 'r',
      }),
    );
    return _Device(prefs, store, cloud);
  }

  Future<ExamDraft> paper(String text) async {
    final paper = (await store.create(
      subject: Subject.physics,
      kind: PaperKind.monthly,
      grade: 'الثالث',
      questions: 1,
    ))!;
    await write(paper.id, text);
    return paper;
  }

  Future<void> write(String id, String text) async {
    final paper = store.byId(id)!;
    paper.questions.first.branches.first.items.first.text = text;
    await store.save(paper);
  }

  List<String> get texts => [
    for (final paper in store.list(sort: PaperSort.oldest))
      paper.questions.first.branches.first.items.first.text,
  ]..sort();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => PaperImages.files = _Files());

  Future<(_Server, _Device, _Device)> two() async {
    final server = _Server();
    final a = await _Device.open(server);
    final b = await _Device.open(server);
    addTearDown(a.cloud.dispose);
    addTearDown(b.cloud.dispose);
    return (server, a, b);
  }

  test('ورقة بصورتها تنتقل إلى جهاز آخر، وتعديلها وحذفها يعودان', () async {
    final (server, a, b) = await two();
    final paper = await a.paper('الأول');
    await PaperImages.files.put('img', Uint8List.fromList([1, 2, 3]));
    paper.questions.first.branches.first.items.first.image = ExamImage(
      id: 'img',
      ratio: 1,
    );
    await a.store.save(paper);
    await a.cloud.signIn();
    await a.cloud.sync();
    expect(a.cloud.waiting, 0);
    expect(a.cloud.email, 'u1@gmail.com');
    expect(server.count('images'), 1);

    await PaperImages.files.remove('img');
    await b.cloud.signIn();
    await b.cloud.sync();
    expect(b.texts, ['الأول']);

    await b.write(paper.id, 'الثاني');
    await b.cloud.sync();
    await a.cloud.sync();
    expect(a.texts, ['الثاني']);

    await a.store.delete(a.store.byId(paper.id)!);
    await a.cloud.sync();
    await b.cloud.sync();
    expect(b.texts, isEmpty);
    // لا يبقى نص الورقة المحذوفة ولا صورتها في الحساب.
    expect(jsonEncode(server.docs), isNot(contains('الثاني')));
    expect(server.count('images'), 0);
  });

  test('التعديل على جهازين لا يضيع أياً منهما', () async {
    final (_, a, b) = await two();
    final paper = await a.paper('أصل');
    await a.cloud.signIn();
    await a.cloud.sync();
    await b.cloud.signIn();
    await b.cloud.sync();
    await a.write(paper.id, 'من أ');
    await b.write(paper.id, 'من ب');
    await a.cloud.sync();
    await b.cloud.sync();
    await b.cloud.sync();
    await a.cloud.sync();
    expect(a.texts, ['من أ', 'من ب']);
    expect(b.texts, a.texts);
    expect(b.store.byId(paper.id)!.displayTitle, isNot(contains('نسخة')));
  });

  test('ورقة مفتوحة لا تُستبدل، ثم يُحل التعارض بعد إغلاقها', () async {
    final (_, a, b) = await two();
    final paper = await a.paper('أصل');
    await a.cloud.signIn();
    await a.cloud.sync();
    await b.cloud.signIn();
    await b.cloud.sync();
    b.cloud.startEditing();
    await a.write(paper.id, 'من أ');
    await a.cloud.sync();
    await b.write(paper.id, 'من ب');
    await b.cloud.sync();
    expect(b.texts, ['من ب']);
    b.cloud.stopEditing();
    await b.cloud.sync();
    await a.cloud.sync();
    expect(b.texts, ['من أ', 'من ب']);
    expect(a.texts, b.texts);
  });

  test('بلا إنترنت تنتظر، ثم تصل', () async {
    final (server, a, _) = await two();
    await a.cloud.signIn();
    await a.cloud.sync();
    server.offline = true;
    await a.paper('مؤجل');
    await a.cloud.sync();
    expect(a.cloud.state, CloudState.offline);
    expect(a.cloud.waiting, 1);
    server.offline = false;
    await a.cloud.sync();
    expect(a.cloud.state, CloudState.idle);
    expect(server.count('papers'), 1);
  });

  test('حساب آخر على الجهاز نفسه لا يأخذ أوراق الأول', () async {
    final server = _Server();
    final a = await _Device.open(server);
    addTearDown(a.cloud.dispose);
    await a.paper('للأول');
    await a.cloud.signIn();
    await a.cloud.sync();
    await a.cloud.signOut();
    expect(a.texts, ['للأول']);
    final other = Cloud(
      a.prefs,
      a.store,
      client: server.client,
      google: (_) async => jsonEncode({
        'idToken':
            'a.${base64Url.encode(utf8.encode('{"user_id":"u2","email":"u2@gmail.com"}'))}.c',
        'refreshToken': 'r',
      }),
    );
    addTearDown(other.dispose);
    await other.signIn();
    await other.sync();
    expect(server.docs.keys.where((k) => k.contains('/u2/')), isEmpty);
    expect(other.waiting, 0);
  });

  test('الخروج مع الحذف من الجهاز، ثم الدخول يعيدها، ثم المحو', () async {
    final (server, a, _) = await two();
    await a.paper('باقية');
    await a.cloud.signIn();
    await a.cloud.sync();
    await a.cloud.signOut(removeHere: true);
    expect(a.texts, isEmpty);
    expect(server.count('papers'), 1);
    await a.cloud.signIn();
    await a.cloud.sync();
    expect(a.texts, ['باقية']);
    await a.cloud.erase();
    expect(server.docs, isEmpty);
    expect(a.cloud.signedIn, isFalse);
    expect(a.texts, ['باقية']);
  });

  testWidgets('الدعوة ونافذة الحساب على هاتف ضيق', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    googleDoorForTest = true;
    addTearDown(() => googleDoorForTest = null);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(WaraqatiRoot(key: UniqueKey(), prefs: prefs));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('المتابعة بحساب Google'), 200);
    await tester.ensureVisible(find.byTooltip('إخفاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إخفاء'));
    await tester.pumpAndSettle();
    expect(find.text('المتابعة بحساب Google'), findsNothing);
    await tester.ensureVisible(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('حفظ أوراقي في حسابي'));
    await tester.tap(find.text('حفظ أوراقي في حسابي'));
    await tester.pumpAndSettle();
    expect(find.text('المتابعة بحساب Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
