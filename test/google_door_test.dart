import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:waraqati/state/google_door.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('waraqati/accounts');
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('رمز الهاتف يُبدَّل برمز Firebase', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'google');
      return 'a+b/c=';
    });
    final reply = await openGoogleDoor(
      '',
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map;
        expect(Uri.splitQueryString('${body['postBody']}'), {
          'id_token': 'a+b/c=',
          'providerId': 'google.com',
        });
        return http.Response('{"idToken":"i","refreshToken":"r"}', 200);
      }),
    );
    expect(jsonDecode(reply), {'idToken': 'i', 'refreshToken': 'r'});
  });

  test('الإلغاء والرفض وانقطاع الإنترنت لها أسماؤها', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'cancelled'),
    );
    expect(await openGoogleDoor(''), contains('popup-closed-by-user'));
    messenger.setMockMethodCallHandler(channel, (_) async => 't');
    expect(
      await openGoogleDoor(
        '',
        client: MockClient((_) async => http.Response('{}', 400)),
      ),
      contains('auth/failed'),
    );
    expect(
      await openGoogleDoor(
        '',
        client: MockClient((_) async => throw http.ClientException('x')),
      ),
      contains('network-request-failed'),
    );
  });
}
