import 'dart:js_interop';

import 'package:web/web.dart';

import 'android_app.dart';

@JS('waraqatiInside')
external bool? get _inside;

/// تحددها index.html من مصدر الفتح.
bool insideAndroidApp() => _inside ?? false;

void downloadAndroidApp() {
  final link = HTMLAnchorElement()
    ..href = AndroidApp.file
    ..download = AndroidApp.file;
  document.body?.append(link);
  link.click();
  link.remove();
}
