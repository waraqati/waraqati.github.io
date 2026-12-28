import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as codec;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import '../app/ui_lang.dart';
import '../images/paper_images.dart';
import '../models/exam.dart';
import 'google_door.dart' if (dart.library.js_interop) 'google_door_web.dart';
import 'home_controller.dart';
import 'papers_store.dart';
import 'subscriber_sync.dart';

enum CloudState { idle, working, offline, full, expired, failed }

/// سبب يُعرض للمدرس كما هو. فارغ إن أغلق نافذة Google بنفسه.
class CloudProblem implements Exception {
  const CloudProblem(this.message);

  final String message;
}

class _Stop implements Exception {
  const _Stop(this.state, [this.detail = '']);

  final CloudState state;
  final String detail;

  @override
  String toString() => '$state $detail';
}

/// آخر ما نعرفه عن ورقة في الحساب: نسختها عندنا ووقتها هناك.
typedef _Known = ({String version, String time});

/// يحفظ أوراق المدرس في حسابه ويعيدها على جهاز آخر. اختياري: بلا دخول
/// تبقى الأوراق على الجهاز وحده.
///
/// لا يُفقد شيء عند التعارض: إن عُدّلت الورقة على جهازين تبقى الأحدث،
/// وتُحفظ الأخرى نسخة بجانبها.
class Cloud extends ChangeNotifier {
  Cloud(
    this._prefs,
    this._store, {
    http.Client? client,
    this.google = openGoogleDoor,
  }) : _client = client ?? http.Client() {
    _load();
    _store.addListener(_changed);
    if (signedIn) unawaited(sync());
  }

  static const String _key = '${AppInfo.storagePrefix}cloud';
  static const String _othersKey = '${AppInfo.storagePrefix}cloud.others';
  static const String _apiKey = 'AIzaSyBQSvyxLNclAtx8R_cMzzvDUgKo12P-Vwo';
  static const String _host = 'https://firestore.googleapis.com/v1/';
  static const String _deleted = 'deleted';
  static const int _largestImage = 1000000;

  final SharedPreferences _prefs;
  final PapersStore _store;
  final http.Client _client;
  final Future<String> Function(String email) google;

  String _uid = '';
  String _email = '';
  String _refresh = '';
  String _token = '';
  DateTime _tokenEnd = DateTime(0);
  String _cursor = '';
  Map<String, _Known> _known = {};
  Set<String> _images = {};

  /// أوراق على هذا الجهاز تخص حساباً آخر، فلا تُرفع إلى هذا الحساب.
  Map<String, String> _others = {};

  CloudState _state = CloudState.idle;
  Timer? _timer;
  Future<void>? _running;
  bool _again = false;
  bool _applying = false;
  bool _disposed = false;
  int _editing = 0;

  bool get signedIn => _uid.isNotEmpty;
  String get email => _email;
  CloudState get state => _state;

  /// أوراق لم تصل نسختها الأخيرة إلى الحساب بعد.
  int get waiting => signedIn ? _unsent().length + _gone().length : 0;

  String get summary => switch (_state) {
    CloudState.working => say('جارٍ الحفظ…', 'Saving…'),
    CloudState.offline => say(
      'تُحفظ عند عودة الإنترنت',
      'Will save when you are online',
    ),
    CloudState.full => say(
      'الخدمة مزدحمة اليوم. تُعاد المحاولة لاحقاً',
      'Service is busy today. Will retry later',
    ),
    CloudState.expired => say(
      'انتهى الدخول. ادخل مرة ثانية',
      'Signed out. Sign in again',
    ),
    CloudState.failed => say(
      'تعذّر الحفظ في الحساب. أوراقك باقية على الجهاز',
      'Could not save to your account. Papers are still on this device',
    ),
    CloudState.idle =>
      waiting == 0
          ? say('كل أوراقك محفوظة', 'All papers saved')
          : say('تُحفظ بعد قليل', 'Saving shortly'),
  };

  // ---- الدخول والخروج ----

  Future<void> signIn() async {
    final Map<String, dynamic> reply;
    try {
      reply = jsonDecode(await google('')) as Map<String, dynamic>;
    } on Object catch (error) {
      debugPrint('google door failed: $error');
      throw CloudProblem(_later);
    }
    final code = reply['error'] as String?;
    if (code != null) {
      debugPrint('google door: $code');
      throw CloudProblem(switch (code) {
        'auth/popup-closed-by-user' || 'auth/cancelled-popup-request' => '',
        'auth/popup-blocked' => say(
          'المتصفح منع نافذة Google. اسمح بالنوافذ المنبثقة ثم حاول',
          'The browser blocked the Google window. Allow pop-ups, then retry',
        ),
        'auth/network-request-failed' => say(
          'لا يوجد إنترنت',
          'No internet connection',
        ),
        _ => _later,
      });
    }
    final token = '${reply['idToken']}';
    final Map<String, dynamic> who;
    try {
      who = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
      ) as Map<String, dynamic>;
    } on Object {
      throw CloudProblem(_later);
    }
    await _running;
    final uid = '${who['user_id'] ?? who['sub'] ?? ''}';
    if (uid.isEmpty) throw CloudProblem(_later);
    if (uid != _uid) {
      _leave();
      _uid = uid;
    }
    _email = '${who['email'] ?? ''}';
    _refresh = '${reply['refreshToken']}';
    _keep(token, '3600');
    await _saveState();
    unawaited(sync());
  }

  static String get _later => say(
    'تعذّر الدخول بحساب Google. حاول بعد قليل',
    'Google sign-in failed. Try again shortly',
  );

  /// دخول هذا الحساب نفسه، لشاشة المالك. null إن تعذّر.
  Future<Map<String, dynamic>?> session() async {
    if (!signedIn) return null;
    try {
      await _authorize();
    } on _Stop {
      return null;
    }
    return {
      'idToken': _token,
      'refreshToken': _refresh,
      'expiresIn': '${_tokenEnd.difference(DateTime.now()).inSeconds}',
    };
  }

  /// يخرج. [removeHere] يحذف من الجهاز ما وصل إلى الحساب فقط.
  Future<void> signOut({bool removeHere = false}) async {
    _timer?.cancel();
    await _running;
    if (removeHere) {
      final unsent = {for (final paper in _unsent()) paper.id};
      _applying = true;
      for (final id in _known.keys.toList()) {
        final paper = _store.byId(id);
        if (paper != null && !unsent.contains(id)) await _store.delete(paper);
      }
      _applying = false;
    }
    _leave();
    await _saveState();
  }

  /// يحذف كل ما في الحساب ثم يخرج. أوراق هذا الجهاز تبقى.
  Future<void> erase() async {
    _timer?.cancel();
    await _running;
    try {
      await _authorize();
      for (final kind in const ['papers', 'images']) {
        while (true) {
          final reply = await _call(
            'GET',
            '$firestoreDocuments/users/$_uid/$kind'
                '?pageSize=100&mask.fieldPaths=at',
          );
          final list =
              (jsonDecode(reply.body) as Map<String, dynamic>)['documents']
                  as List?;
          if (list == null || list.isEmpty) break;
          await _call('POST', '$firestoreDocuments:commit', {
            'writes': [
              for (final doc in list) {'delete': (doc as Map)['name']},
            ],
          });
        }
      }
    } on _Stop catch (stop) {
      debugPrint('erase failed: $stop');
      throw CloudProblem(
        say(
          'لم يكتمل الحذف. تأكد من الإنترنت ثم حاول',
          'Not fully deleted. Check your connection, then retry',
        ),
      );
    }
    // حُذفت من الحساب، فلا تُنسب إليه على هذا الجهاز.
    _known = {};
    _leave();
    await _saveState();
  }

  void _leave() {
    for (final MapEntry(:key, :value) in _known.entries) {
      if (value.version != _deleted && _store.byId(key) != null) {
        _others[key] = _uid;
      }
    }
    _uid = _email = _refresh = _token = _cursor = '';
    _tokenEnd = DateTime(0);
    _known = {};
    _images = {};
    _state = CloudState.idle;
  }

  // ---- متى نحفظ ----

  /// ما دامت ورقة مفتوحة نرفع ولا نستبدلها تحت يد المدرس.
  void startEditing() => _editing++;

  void stopEditing() {
    _editing--;
    _schedule(const Duration(seconds: 1));
  }

  void _changed() {
    if (_applying) return;
    _schedule(Duration(seconds: _editing > 0 ? 15 : 2));
  }

  void _schedule(Duration delay) {
    if (!signedIn || _disposed || _state == CloudState.expired) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(sync()));
  }

  Future<void> sync() {
    if (!signedIn || _disposed) return Future.value();
    _timer?.cancel();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _sync().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        _schedule(const Duration(seconds: 1));
      }
    });
  }

  Future<void> _sync() async {
    _show(CloudState.working);
    try {
      await _authorize();
      final whole = _editing == 0;
      if (whole) await _pull();
      await _push();
      if (whole && _editing == 0) await _dropImages();
      _show(CloudState.idle);
    } on _Stop catch (stop) {
      debugPrint('sync stopped: $stop');
      _show(stop.state);
      if (stop.state == CloudState.offline) {
        _schedule(const Duration(minutes: 1));
      } else if (stop.state != CloudState.expired) {
        _schedule(const Duration(minutes: 30));
      }
    } on Object catch (error) {
      debugPrint('sync failed: $error');
      _show(CloudState.failed);
    } finally {
      _applying = false;
      if (signedIn) await _saveState();
    }
  }

  void _show(CloudState state) {
    if (_state == state) return;
    _state = state;
    notifyListeners();
  }

  // ---- من الحساب إلى الجهاز ----

  Future<void> _pull() async {
    const page = 50;
    while (true) {
      final reply = await _call(
        'POST',
        '$firestoreDocuments/users/$_uid:runQuery',
        {
          'structuredQuery': {
            'from': [
              {'collectionId': 'papers'},
            ],
            if (_cursor.isNotEmpty)
              'where': {
                'fieldFilter': {
                  'field': {'fieldPath': 'at'},
                  'op': 'GREATER_THAN',
                  'value': {'timestampValue': _cursor},
                },
              },
            'orderBy': [
              {
                'field': {'fieldPath': 'at'},
              },
            ],
            'limit': page,
          },
        },
      );
      final docs = [
        for (final row in jsonDecode(reply.body) as List)
          ?(row as Map<String, dynamic>)['document'] as Map<String, dynamic>?,
      ];
      for (final doc in docs) {
        if (!await _apply(doc)) return;
        _cursor = '${_field(doc, 'at', 'timestampValue')}';
      }
      if (docs.length < page) return;
    }
  }

  static Object? _field(Map<String, dynamic> doc, String name, String type) =>
      ((doc['fields'] as Map?)?[name] as Map?)?[type];

  static String _version(ExamDraft paper) => paper.updatedAt.toIso8601String();

  static String _content(ExamDraft paper) =>
      jsonEncode(paper.toJson()..remove('updatedAt'));

  /// false إن فُتحت ورقة أثناء القراءة، فنكمل بعد إغلاقها.
  Future<bool> _apply(Map<String, dynamic> doc) async {
    if (_editing > 0) return false;
    final id = '${doc['name']}'.split('/').last;
    final time = '${doc['updateTime']}';
    final known = _known[id];
    if (known?.time == time) return true;
    final local = _store.byId(id);
    final changedHere = local != null && known?.version != _version(local);

    if (_field(doc, 'deleted', 'booleanValue') == true) {
      _known[id] = (version: _deleted, time: time);
      // عُدّلت هنا بعد حذفها هناك: التعديل أهم، فتُرفع من جديد.
      if (local != null && !changedHere) {
        _applying = true;
        await _store.delete(local);
        _applying = false;
      }
      return true;
    }

    final ExamDraft remote;
    try {
      remote = ExamDraft.fromJson(
        jsonDecode('${_field(doc, 'data', 'stringValue')}')
            as Map<String, dynamic>,
      );
    } on Object catch (error) {
      // ورقة من نسخة أحدث من التطبيق: نتركها هناك كما هي.
      debugPrint('paper not understood: $error');
      return true;
    }
    await _fetchImages(remote);
    if (_editing > 0) return false;
    _applying = true;
    try {
      if (changedHere && _content(local) != _content(remote)) {
        final hereWins = local.updatedAt.isAfter(remote.updatedAt);
        final copy = await _store.duplicate(hereWins ? remote : local);
        if (copy == null) throw const _Stop(CloudState.failed, 'device full');
        if (hereWins) {
          _known[id] = (version: _version(remote), time: time);
          return true;
        }
      }
      if (!await _store.adopt(remote)) {
        throw const _Stop(CloudState.failed, 'device full');
      }
      _others.remove(id);
      _known[id] = (version: _version(remote), time: time);
    } finally {
      _applying = false;
    }
    return true;
  }

  Future<void> _fetchImages(ExamDraft paper) async {
    for (final id in paper.imageIds) {
      _images.add(id);
      if (await PaperImages.load(id) != null) continue;
      final reply = await _call(
        'GET',
        '$firestoreDocuments/users/$_uid/images/$id',
        null,
        const {404},
      );
      if (reply.statusCode == 404) {
        _images.remove(id);
        continue;
      }
      final jpg = _field(
        jsonDecode(reply.body) as Map<String, dynamic>,
        'jpg',
        'bytesValue',
      );
      if (jpg is String) await PaperImages.restore(id, base64Decode(jpg));
    }
  }

  // ---- من الجهاز إلى الحساب ----

  List<ExamDraft> _unsent() => [
    for (final paper in _store.list(sort: PaperSort.oldest))
      if (_known[paper.id]?.version != _version(paper) &&
          (_others[paper.id] ?? _uid) == _uid)
        paper,
  ];

  /// حُذفت هنا وما زالت في الحساب. ورقة تعذّرت قراءتها ليست محذوفة.
  List<String> _gone() => [
    if (_store.unreadable == 0)
      for (final MapEntry(:key, :value) in _known.entries)
        if (value.version != _deleted && _store.byId(key) == null) key,
  ];

  Future<void> _push() async {
    for (final paper in _unsent()) {
      // قد يكتب المدرس أثناء الرفع، فنرفع ما في هذه اللحظة.
      final version = _version(paper);
      final data = jsonEncode(paper.toJson());
      for (final id in paper.imageIds) {
        await _sendImage(id);
      }
      await _write(paper.id, version, data);
    }
    for (final id in _gone()) {
      await _write(id, _deleted, '');
    }
  }

  Future<void> _write(String id, String version, String data) async {
    final name = '$firestoreDocuments/users/$_uid/papers/$id';
    final known = _known[id];
    final reply = await _call(
      'POST',
      '$firestoreDocuments:commit',
      {
        'writes': [
          {
            'update': {
              'name': name,
              'fields': {
                'data': {'stringValue': data},
                'deleted': {'booleanValue': version == _deleted},
              },
            },
            'updateTransforms': [
              {'fieldPath': 'at', 'setToServerValue': 'REQUEST_TIME'},
            ],
            // لا نكتب فوق تعديل جاء من جهاز آخر ولم نره.
            'currentDocument': known == null
                ? {'exists': false}
                : {'updateTime': known.time},
          },
        ],
      },
      const {400, 409},
    );
    if (reply.statusCode == 200) {
      final results =
          (jsonDecode(reply.body) as Map<String, dynamic>)['writeResults']
              as List;
      _known[id] = (
        version: version,
        time: '${(results.first as Map)['updateTime']}',
      );
      return;
    }
    if (!reply.body.contains('FAILED_PRECONDITION') &&
        !reply.body.contains('ALREADY_EXISTS')) {
      throw _Stop(CloudState.failed, reply.body);
    }
    // تغيّرت هناك. نقرأها حين لا تكون ورقة مفتوحة، ثم نرفع في المرة التالية.
    if (_editing > 0) return;
    final now = await _call('GET', name, null, const {404});
    if (now.statusCode == 404) {
      _known.remove(id);
    } else {
      await _apply(jsonDecode(now.body) as Map<String, dynamic>);
    }
    _again = true;
  }

  Future<void> _sendImage(String id) async {
    if (_images.contains(id)) return;
    var jpg = await PaperImages.load(id);
    if (jpg == null) return;
    if (jpg.length > _largestImage) jpg = await compute(_smaller, jpg);
    if (jpg.length > _largestImage) return;
    await _call('POST', '$firestoreDocuments:commit', {
      'writes': [
        {
          'update': {
            'name': '$firestoreDocuments/users/$_uid/images/$id',
            'fields': {
              'jpg': {'bytesValue': base64Encode(jpg)},
            },
          },
          'updateTransforms': [
            {'fieldPath': 'at', 'setToServerValue': 'REQUEST_TIME'},
          ],
        },
      ],
    });
    _images.add(id);
  }

  static Uint8List _smaller(Uint8List jpg) {
    final image = codec.decodeJpg(jpg);
    return image == null ? jpg : codec.encodeJpg(image, quality: 55);
  }

  /// صور لم تعد تستعملها أي ورقة.
  Future<void> _dropImages() async {
    if (_store.unreadable > 0) return;
    final unused = _images.difference(_store.imageIds);
    if (unused.isEmpty) return;
    await _call('POST', '$firestoreDocuments:commit', {
      'writes': [
        for (final id in unused)
          {'delete': '$firestoreDocuments/users/$_uid/images/$id'},
      ],
    });
    _images.removeAll(unused);
  }

  // ---- الاتصال ----

  Future<void> _authorize() async {
    if (DateTime.now().isBefore(_tokenEnd)) return;
    final http.Response reply;
    try {
      reply = await _client
          .post(
            Uri.parse(
              'https://securetoken.googleapis.com/v1/token?key=$_apiKey',
            ),
            body: {'grant_type': 'refresh_token', 'refresh_token': _refresh},
          )
          .timeout(const Duration(seconds: 20));
    } on Exception catch (error) {
      throw _Stop(CloudState.offline, '$error');
    }
    if (reply.statusCode == 400) throw const _Stop(CloudState.expired);
    if (reply.statusCode != 200) {
      throw _Stop(CloudState.failed, '${reply.statusCode}');
    }
    final data = jsonDecode(reply.body) as Map<String, dynamic>;
    _refresh = '${data['refresh_token'] ?? _refresh}';
    _keep('${data['id_token']}', '${data['expires_in']}');
  }

  void _keep(String token, String seconds) {
    _token = token;
    _tokenEnd = DateTime.now().add(
      Duration(seconds: (int.tryParse(seconds) ?? 3600) - 120),
    );
  }

  Future<http.Response> _call(
    String method,
    String path, [
    Object? body,
    Set<int> allowed = const {},
  ]) async {
    final request = http.Request(method, Uri.parse('$_host$path'))
      ..headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response reply;
    try {
      reply = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 40)),
      ).timeout(const Duration(seconds: 40));
    } on Exception catch (error) {
      throw _Stop(CloudState.offline, '$error');
    }
    final code = reply.statusCode;
    if (code == 200 || allowed.contains(code)) return reply;
    if (code == 401) _tokenEnd = DateTime(0);
    throw _Stop(switch (code) {
      429 => CloudState.full,
      401 || >= 500 => CloudState.offline,
      _ => CloudState.failed,
    }, '$code ${reply.body}');
  }

  // ---- حفظ الحالة ----

  void _load() {
    try {
      final others = jsonDecode(_prefs.getString(_othersKey) ?? '{}') as Map;
      _others = {
        for (final MapEntry(:key, :value) in others.entries) '$key': '$value',
      };
      final text = _prefs.getString(_key);
      if (text == null) return;
      final json = jsonDecode(text) as Map<String, dynamic>;
      _known = {
        for (final MapEntry(:key, :value) in (json['papers'] as Map).entries)
          '$key': (version: '${(value as List)[0]}', time: '${value[1]}'),
      };
      _images = {...(json['images'] as List).cast<String>()};
      _cursor = '${json['cursor']}';
      _email = '${json['email']}';
      _refresh = '${json['refresh']}';
      _uid = '${json['uid']}';
    } on Object catch (error) {
      debugPrint('cloud state unreadable: $error');
    }
  }

  Future<void> _saveState() async {
    try {
      await _prefs.setString(_othersKey, jsonEncode(_others));
      if (signedIn) {
        await _prefs.setString(
          _key,
          jsonEncode({
            'uid': _uid,
            'email': _email,
            'refresh': _refresh,
            'cursor': _cursor,
            'papers': {
              for (final MapEntry(:key, :value) in _known.entries)
                key: [value.version, value.time],
            },
            'images': [..._images],
          }),
        );
      } else {
        await _prefs.remove(_key);
      }
    } on Object catch (error) {
      debugPrint('cloud state not saved: $error');
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _store.removeListener(_changed);
    _client.close();
    super.dispose();
  }
}
