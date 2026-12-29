import 'package:flutter/foundation.dart';

import 'android_app_io.dart'
    if (dart.library.js_interop) 'android_app_web.dart'
    as door;

/// ملف تطبيق أندرويد الموجود على الموقع. يُثبَّت مرة واحدة ثم يتحدث وحده.
abstract final class AndroidApp {
  static const String file = 'waraqati.apk';

  /// يُستبدل في الاختبارات.
  @visibleForTesting
  static bool? offeredForTest;

  /// يُستبدل في الاختبارات.
  static void Function() start = door.downloadAndroidApp;

  /// متصفح غير آيفون، وليس من داخل التطبيق نفسه.
  static bool get offered =>
      offeredForTest ??
      (kIsWeb &&
          defaultTargetPlatform != TargetPlatform.iOS &&
          defaultTargetPlatform != TargetPlatform.macOS &&
          !door.insideAndroidApp());

  /// على هاتف أندرويد، فيكون التنزيل للجهاز نفسه.
  static bool get forThisPhone =>
      offered && defaultTargetPlatform == TargetPlatform.android;

  static String get link => Uri.base.resolve(file).toString();
}
