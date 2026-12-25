import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart';

@JS('waraqatiOwnerLogin')
external JSFunction? get _login;

@JS('waraqatiOwnerLogin')
external JSPromise<JSString> _open(String email);

bool get googleDoorOpens => true;

/// يُحمَّل عند فتح نافذة المالك فقط، وقبل الضغط: المتصفح يمنع النوافذ التي
/// لا تفتح مع الضغطة مباشرة.
Future<void> prepareGoogleDoor() async {
  if (_login != null) return;
  final done = Completer<void>();
  final script = HTMLScriptElement()
    ..src = 'owner_login.js'
    ..onload = ((Event _) => done.complete()).toJS
    ..onerror = ((JSAny? _) => done.completeError(
      StateError('owner_login.js'),
    )).toJS;
  document.head!.append(script);
  return done.future;
}

Future<String> openGoogleDoor(String email) async =>
    (await _open(email).toDart).toDart;
