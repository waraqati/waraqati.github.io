import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart';

import 'gmail_result.dart';

export 'gmail_result.dart';

/// في الهاتف تفتح نافذة المشاركة والملف مرفق، فيختار المدرس Gmail.
/// في الحاسبة يُنزَّل الملف وتُفتح رسالة Gmail جديدة، لأن المتصفح لا يسمح
/// لموقع أن يرفق ملفاً في موقع آخر.
Future<GmailResult> sendByGmail({
  required Uint8List bytes,
  required String fileName,
  required String subject,
  required String body,
}) async {
  final phone =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final file = File(
    [bytes.toJS].toJS,
    fileName,
    FilePropertyBag(type: 'application/pdf'),
  );
  if (phone) {
    final data = ShareData(files: [file].toJS, title: subject, text: body);
    var can = false;
    try {
      can = window.navigator.canShare(data);
    } on Object {
      // متصفح قديم بلا مشاركة ملفات.
    }
    if (can) {
      try {
        await window.navigator.share(data).toDart;
        return GmailResult.opened;
      } on Object catch (error) {
        // إغلاق نافذة المشاركة ليس خطأ.
        if ('$error'.contains('Abort')) return GmailResult.opened;
        debugPrint('share failed: $error');
      }
    }
  }
  final compose = Uri.https('mail.google.com', '/mail/', {
    'view': 'cm',
    'fs': '1',
    'su': subject,
    'body': body,
  });
  window.open(compose.toString(), '_blank', 'noopener');
  final url = URL.createObjectURL(file);
  HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..click();
  Future<void>.delayed(
    const Duration(seconds: 30),
    () => URL.revokeObjectURL(url),
  );
  return GmailResult.attachYourself;
}
