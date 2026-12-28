import 'package:flutter/services.dart';

import '../models/print_style.dart';

/// خطوط الورقة على الشاشة. تُحمّل عند الحاجة، كي لا تبطئ فتح التطبيق.
class PrintFonts {
  static final Set<PrintFont> _started = {};

  /// خط الواجهة حتى يكتمل التحميل، وإلا جلب المتصفح خطاً من الإنترنت.
  static const List<String> fallback = ['Alexandria'];

  /// ومعه خط الحروف العربية للخطوط اللاتينية.
  static List<String> fallbackOf(PrintFont font) => [
    if (font.arabic case final arabic?) family(arabic),
    ...fallback,
  ];

  /// اسم الخط للاستعمال في TextStyle. يظهر النص بخط الواجهة حتى يكتمل.
  static String family(PrintFont font) {
    final name = 'Print${font.file}';
    load(font);
    return name;
  }

  static Future<void> load(PrintFont font) => _started.add(font)
      ? _load('Print${font.file}', font)
      : Future<void>.value();

  static Future<void> _load(String name, PrintFont font) async {
    try {
      final loader = FontLoader(name)
        ..addFont(rootBundle.load('assets/pdf/${font.file}-400.ttf'))
        ..addFont(rootBundle.load('assets/pdf/${font.file}-700.ttf'));
      await loader.load();
    } on Object {
      // يبقى خط الواجهة، ونحاول في المرة التالية.
      _started.remove(font);
    }
  }
}
