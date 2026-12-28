import 'package:flutter/services.dart';

import 'gmail_result.dart';

export 'gmail_result.dart';

/// يفتح تطبيق Gmail والورقة مرفقة. الإرسال بيد المدرس.
Future<GmailResult> sendByGmail({
  required Uint8List bytes,
  required String fileName,
  required String subject,
  required String body,
}) async {
  await const MethodChannel('waraqati/accounts').invokeMethod<void>('gmail', {
    'bytes': bytes,
    'name': fileName,
    'subject': subject,
    'body': body,
  });
  return GmailResult.opened;
}
