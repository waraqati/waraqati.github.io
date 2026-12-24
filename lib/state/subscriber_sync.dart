import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// مشروع Firebase المجاني. لا سر هنا: قواعد القاعدة تسمح بالإضافة فقط،
/// والقراءة لصاحب المشروع وحده من لوحته.
const String firestoreDocuments =
    'projects/waraqati-ea6bc/databases/(default)/documents';

/// يضيف الإيميل إلى قائمة المشتركين. الإيميل نفسه اسم السجل، فلا يُعد مرتين.
Future<bool> sendSubscriber(String email, {http.Client? client}) async {
  // التجارب المحلية لا تدخل في العدد.
  if (client == null && !_published) return false;
  final sender = client ?? http.Client();
  try {
    final response = await sender
        .post(
          Uri.parse(
            'https://firestore.googleapis.com/v1/$firestoreDocuments:commit',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'writes': [
              {
                'update': {
                  'name': '$firestoreDocuments/subscribers/$email',
                  'fields': {
                    'email': {'stringValue': email},
                    'platform': {'stringValue': _platform},
                  },
                },
                'updateTransforms': [
                  {'fieldPath': 'at', 'setToServerValue': 'REQUEST_TIME'},
                ],
              },
            ],
          }),
        )
        .timeout(const Duration(seconds: 20));
    return response.statusCode == 200;
  } on Exception catch (error) {
    // بلا إنترنت: يبقى معلقاً ويُعاد لاحقاً، ولا يتوقف المدرس.
    debugPrint('subscriber not sent: $error');
    return false;
  } finally {
    if (client == null) sender.close();
  }
}

bool get _published =>
    kReleaseMode &&
    !(kIsWeb && const {'localhost', '127.0.0.1'}.contains(Uri.base.host));

String get _platform => kIsWeb
    ? 'web'
    : defaultTargetPlatform == TargetPlatform.android
    ? 'android'
    : 'other';
