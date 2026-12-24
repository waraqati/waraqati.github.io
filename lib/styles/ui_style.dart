import 'package:material_ui/material_ui.dart';

import 'focus/focus_home.dart';

/// أنماط الواجهة. كل نمط يملك شاشاته في مجلده، والبيانات والتصدير مشتركة.
/// نمط «الورقة» يُضاف هنا بعد مرحلة PDF، ومعه خيار التبديل في الإعدادات.
enum UiStyle {
  focus;

  Widget get home => switch (this) {
    UiStyle.focus => const FocusHome(),
  };
}
