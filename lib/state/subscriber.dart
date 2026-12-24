import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';

/// إيميل المشترك على هذا الجهاز. بلا كلمة سر ولا تحقق: الغرض عدد المشتركين.
class Subscriber extends ChangeNotifier {
  Subscriber(this._prefs) : _email = _prefs.getString(_key) ?? '';

  static const String _key = '${AppInfo.storagePrefix}email';

  final SharedPreferences _prefs;
  String _email;

  String get email => _email;
  bool get known => _email.isNotEmpty;

  Future<void> save(String value) async {
    _email = clean(value);
    notifyListeners();
    await _prefs.setString(_key, _email);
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
    if (email.isEmpty) return 'اكتب إيميلك للمتابعة';
    final valid = RegExp(
      r"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$",
    ).hasMatch(email);
    if (!valid || email.contains('..')) {
      return 'الإيميل غير مكتمل. مثال: name@gmail.com';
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
    return typo == null ? null : 'هل تقصد ‎@$typo‎؟ صحّح الكتابة ثم تابع';
  }
}
