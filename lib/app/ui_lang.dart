import 'package:flutter/foundation.dart';

/// لغة الشاشات. الورقة الإنكليزية تفتح محررها كله بالإنكليزية من اليسار،
/// وبقية التطبيق عربي دائماً.
abstract final class UiLang {
  static final ValueNotifier<bool> english = ValueNotifier(false);
}

/// النص بلغة الشاشة الحالية.
String say(String ar, String en) => UiLang.english.value ? en : ar;
