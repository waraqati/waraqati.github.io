import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/ui_lang.dart';
import '../app/app_info.dart';
import 'subscriber_sync.dart';

/// إيميل المشترك على هذا الجهاز. بلا كلمة سر ولا تحقق: الغرض عدد المشتركين.
class Subscriber extends ChangeNotifier {
  Subscriber(this._prefs, {this._send = sendSubscriber})
    : _email = _prefs.getString(_key) ?? '' {
    unawaited(sync());
  }

  static const String _key = '${AppInfo.storagePrefix}email';
  static const String _sentKey = '${AppInfo.storagePrefix}email.sent';

  final SharedPreferences _prefs;
  final Future<bool> Function(String email) _send;
  String _email;
  bool _sending = false;

  String get email => _email;
  bool get known => _email.isNotEmpty;

  Future<void> save(String value) async {
    _email = clean(value);
    notifyListeners();
    await _prefs.setString(_key, _email);
    await sync();
  }

  /// يرسل الإيميل إن لم يصل بعد. يُعاد عند فتح التطبيق وعند كل طباعة.
  Future<void> sync() async {
    if (_sending) return;
    _sending = true;
    try {
      while (known && _prefs.getString(_sentKey) != _email) {
        final email = _email;
        if (!await _send(email)) return;
        await _prefs.setString(_sentKey, email);
      }
    } finally {
      _sending = false;
    }
  }

  /// بلا مسافات ولا رموز اتجاه خفية يضيفها الكيبورد العربي، وبأرقام إنكليزية.
  static String clean(String value) => value
      .replaceAllMapped(
        RegExp('[٠-٩۰-۹]'),
        (m) => '${m[0]!.codeUnitAt(0) & 0xF}',
      )
      .replaceAll(
        RegExp('[\\s\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'),
        '',
      )
      .toLowerCase();

  /// null إن كان مقبولاً، وإلا ما يُقال للمدرس.
  static String? problem(String value) {
    final email = clean(value);
    if (email.isEmpty) {
      return say('اكتب إيميلك للمتابعة', 'Type your email to continue');
    }
    final valid = RegExp(
      r"^[a-z0-9.!#$%&'*+=?^_`{|}~-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$",
    ).hasMatch(email);
    if (!valid || email.contains('..')) {
      return say(
        'الإيميل غير مكتمل. مثال: name@gmail.com',
        'Incomplete email. Example: name@gmail.com',
      );
    }
    final typo = const {
      'gmail.con': 'gmail.com',
      'gmail.co': 'gmail.com',
      'gmail.cm': 'gmail.com',
      'gmai.com': 'gmail.com',
      'gmial.com': 'gmail.com',
      'gamil.com': 'gmail.com',
      'gmal.com': 'gmail.com',
      'yahoo.con': 'yahoo.com',
      'yaho.com': 'yahoo.com',
      'hotmail.con': 'hotmail.com',
      'hotmal.com': 'hotmail.com',
      'outlook.con': 'outlook.com',
    }[email.split('@').last];
    return typo == null
        ? null
        : say(
            'هل تقصد ‎@$typo‎؟ صحّح الكتابة ثم تابع',
            'Did you mean @$typo? Correct it to continue',
          );
  }
}
