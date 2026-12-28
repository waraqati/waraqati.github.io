import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import 'google_door.dart' if (dart.library.js_interop) 'google_door_web.dart';
import 'subscriber_sync.dart';

class SubscriberEntry {
  const SubscriberEntry(this.email, this.platform, this.at);

  final String email;
  final String platform;
  final DateTime at;
}

/// سبب يُعرض للمالك كما هو.
class OwnerProblem implements Exception {
  const OwnerProblem(this.message);

  final String message;
}

/// دخول مالك التطبيق وقراءة المشتركين. من هو المالك تقرره قواعد القاعدة
/// في مشروع Firebase، لا هذا الملف: غيره يدخل ولا يقرأ شيئاً.
class Owner extends ChangeNotifier {
  Owner(this._prefs, {http.Client? client, this.google = openGoogleDoor})
    : _client = client ?? http.Client(),
      _refresh = _prefs.getString(_key) ?? '';

  static const String _key = '${AppInfo.storagePrefix}owner';

  /// مفتاح عام يعرّف المشروع فقط، ولا يفتح بيانات.
  static const String _apiKey = 'AIzaSyBQSvyxLNclAtx8R_cMzzvDUgKo12P-Vwo';

  final SharedPreferences _prefs;
  final http.Client _client;
  final Future<String> Function(String email) google;
  String _refresh;
  String _token = '';
  DateTime _tokenEnd = DateTime(0);

  bool get signedIn => _refresh.isNotEmpty;

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  /// يدخل ويعيد القائمة. لا يُحفظ الدخول إلا إن كان الحساب هو المالك.
  Future<List<SubscriberEntry>> signIn(String email, String password) async {
    final reply = await _account('signInWithPassword', {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });
    return _enter(reply);
  }

  /// الموقع: Google تتأكد أن الإيميل له، فلا يرى التطبيق كلمة سر.
  Future<List<SubscriberEntry>> signInWithGoogle(String email) async {
    final String text;
    try {
      text = await google(email);
    } on Object catch (error) {
      debugPrint('google door failed: $error');
      throw const OwnerProblem(_later);
    }
    final reply = jsonDecode(text) as Map<String, dynamic>;
    final code = reply['error'] as String?;
    if (code != null) {
      debugPrint('google door: $code');
      throw OwnerProblem(switch (code) {
        'auth/popup-closed-by-user' ||
        'auth/cancelled-popup-request' => 'أُغلقت نافذة Google قبل الإكمال',
        'auth/popup-blocked' =>
          'المتصفح منع نافذة Google. اسمح بالنوافذ المنبثقة ثم حاول',
        'auth/network-request-failed' => _offline,
        _ => 'تعذّر الدخول بحساب Google ($code)',
      });
    }
    return _enter(reply);
  }

  /// من دخل بحسابه في التطبيق لا يدخل ثانية. القواعد تقرر إن كان المالك.
  Future<List<SubscriberEntry>> enterWith(Map<String, dynamic> session) =>
      _enter(session);

  Future<List<SubscriberEntry>> _enter(Map<String, dynamic> reply) async {
    _keep('${reply['idToken']}', '${reply['expiresIn']}');
    final list = await _read();
    _refresh = '${reply['refreshToken']}';
    await _prefs.setString(_key, _refresh);
    notifyListeners();
    return list;
  }

  /// أول مرة أو عند النسيان: يصل رابط إلى الإيميل ليختار المالك كلمة سره
  /// بنفسه، وفتح الرابط يثبت أن الإيميل له.
  Future<void> sendPasswordLink(String email) async {
    final random = Random.secure();
    try {
      await _account('signUp', {
        'email': email,
        'password': base64UrlEncode(
          List<int>.generate(30, (_) => random.nextInt(256)),
        ),
      });
    } on OwnerProblem catch (problem) {
      if (problem.message != _exists) rethrow;
    }
    await _account('sendOobCode', {
      'requestType': 'PASSWORD_RESET',
      'email': email,
    });
  }

  Future<List<SubscriberEntry>> load() async {
    if (DateTime.now().isAfter(_tokenEnd)) {
      final reply = await _call(
        () => _client.post(
          Uri.parse('https://securetoken.googleapis.com/v1/token?key=$_apiKey'),
          body: {'grant_type': 'refresh_token', 'refresh_token': _refresh},
        ),
      );
      if (reply.statusCode == 400) {
        await signOut();
        throw const OwnerProblem('انتهى الدخول. ادخل مرة ثانية');
      }
      if (reply.statusCode != 200) throw const OwnerProblem(_later);
      final data = jsonDecode(reply.body) as Map<String, dynamic>;
      _keep('${data['id_token']}', '${data['expires_in']}');
    }
    return _read();
  }

  Future<void> signOut() async {
    _refresh = '';
    _token = '';
    _tokenEnd = DateTime(0);
    await _prefs.remove(_key);
    notifyListeners();
  }

  void _keep(String token, String seconds) {
    _token = token;
    _tokenEnd = DateTime.now().add(
      Duration(seconds: (int.tryParse(seconds) ?? 3600) - 60),
    );
  }

  Future<List<SubscriberEntry>> _read() async {
    final list = <SubscriberEntry>[];
    var page = '';
    do {
      final reply = await _call(
        () => _client.get(
          Uri.https(
            'firestore.googleapis.com',
            '/v1/$firestoreDocuments/subscribers',
            {
              'pageSize': '300',
              'orderBy': 'at desc',
              if (page.isNotEmpty) 'pageToken': page,
            },
          ),
          headers: {'Authorization': 'Bearer $_token'},
        ),
      );
      if (reply.statusCode == 403) {
        throw const OwnerProblem(
          'هذا الحساب لا يفتح القائمة. ادخل بإيميل مالك التطبيق.',
        );
      }
      if (reply.statusCode != 200) throw const OwnerProblem(_later);
      final data = jsonDecode(reply.body) as Map<String, dynamic>;
      for (final doc in (data['documents'] as List?) ?? const []) {
        final fields = (doc as Map)['fields'] as Map;
        list.add(
          SubscriberEntry(
            '${(fields['email'] as Map)['stringValue']}',
            '${(fields['platform'] as Map)['stringValue']}',
            DateTime.parse('${(fields['at'] as Map)['timestampValue']}')
                .toLocal(),
          ),
        );
      }
      page = '${data['nextPageToken'] ?? ''}';
    } while (page.isNotEmpty);
    return list;
  }

  Future<Map<String, dynamic>> _account(
    String action,
    Map<String, Object> body,
  ) async {
    final reply = await _call(
      () => _client.post(
        Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/accounts:$action'
          '?key=$_apiKey',
        ),
        headers: const {
          'Content-Type': 'application/json',
          'X-Firebase-Locale': 'ar',
        },
        body: jsonEncode(body),
      ),
    );
    final data = jsonDecode(reply.body) as Map<String, dynamic>;
    if (reply.statusCode == 200) return data;
    final code = '${(data['error'] as Map?)?['message']}'.split(' ').first;
    throw OwnerProblem(switch (code) {
      'EMAIL_EXISTS' => _exists,
      'INVALID_LOGIN_CREDENTIALS' ||
      'INVALID_PASSWORD' ||
      'EMAIL_NOT_FOUND' => 'الإيميل أو كلمة السر غير صحيحة',
      'TOO_MANY_ATTEMPTS_TRY_LATER' => 'محاولات كثيرة. انتظر قليلاً ثم حاول',
      _ => _later,
    });
  }

  Future<http.Response> _call(Future<http.Response> Function() send) async {
    try {
      return await send().timeout(const Duration(seconds: 25));
    } on Exception catch (error) {
      debugPrint('owner request failed: $error');
      throw const OwnerProblem(_offline);
    }
  }

  static const String _offline = 'لا يوجد اتصال. تأكد من الإنترنت ثم حاول';
  static const String _exists = 'الحساب موجود';
  static const String _later = 'تعذّر الاتصال بالقاعدة. حاول بعد قليل';
}
