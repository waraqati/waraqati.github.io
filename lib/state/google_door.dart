import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const String _apiKey = 'AIzaSyBQSvyxLNclAtx8R_cMzzvDUgKo12P-Vwo';

/// معرّف الموقع عند Google، وهو علني. يجعل الرمز صالحاً لمشروعنا وحده.
const String _client =
    '218762092105-af7ln83q5i4lpd83j0u0f30822q3k0bd.apps.googleusercontent.com';

bool get googleDoorOpens => defaultTargetPlatform == TargetPlatform.android;

Future<void> prepareGoogleDoor() async {}

/// نافذة حسابات الهاتف، ثم يُبدَّل رمزها برمز Firebase.
///
/// JSON فيه idToken و refreshToken، أو error بأسماء Firebase نفسها كي تُعرض
/// الرسائل ذاتها في الموقع والتطبيق.
Future<String> openGoogleDoor(String email, {http.Client? client}) async {
  final String? google;
  try {
    google = await const MethodChannel('waraqati/accounts')
        .invokeMethod<String>('google', {'client': _client});
  } on PlatformException catch (error) {
    debugPrint('google sign-in: ${error.code} ${error.message}');
    return jsonEncode({
      'error': error.code == 'cancelled'
          ? 'auth/popup-closed-by-user'
          : 'auth/${error.code}',
    });
  } on MissingPluginException {
    return '{"error":"unsupported"}';
  }
  final web = client ?? http.Client();
  try {
    final reply = await web
        .post(
          Uri.parse(
            'https://identitytoolkit.googleapis.com/v1/'
            'accounts:signInWithIdp?key=$_apiKey',
          ),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'postBody': Uri(
              queryParameters: {'id_token': google, 'providerId': 'google.com'},
            ).query,
            'requestUri': 'https://waraqati.github.io/',
            'returnSecureToken': true,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (reply.statusCode != 200) {
      debugPrint('signInWithIdp: ${reply.statusCode} ${reply.body}');
      return '{"error":"auth/failed"}';
    }
    final data = jsonDecode(reply.body) as Map<String, dynamic>;
    return jsonEncode({
      'idToken': data['idToken'],
      'refreshToken': data['refreshToken'],
    });
  } on Exception catch (error) {
    debugPrint('signInWithIdp failed: $error');
    return '{"error":"auth/network-request-failed"}';
  } finally {
    if (client == null) web.close();
  }
}
