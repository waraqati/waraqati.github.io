import '../app/ui_lang.dart';

/// المواد المتاحة. اسم القيمة (`name`) يُحفظ في التخزين، فلا يُغيَّر.
enum Subject {
  physics('الفيزياء', 'الفيزياء', 'Physics'),
  arabic('العربي', 'اللغة العربية', 'Arabic'),
  math('الرياضيات', 'الرياضيات', 'Mathematics'),
  chemistry('الكيمياء', 'الكيمياء', 'Chemistry'),
  computer('الحاسوب', 'الحاسوب', 'Computer'),
  english('الإنكليزي', 'اللغة الإنكليزية', 'English'),
  islamic('الإسلامية', 'التربية الإسلامية', 'Islamic Education'),
  biology('الأحياء', 'الأحياء', 'Biology'),
  science('العلوم', 'العلوم', 'Science'),
  social('الاجتماعيات', 'الاجتماعيات', 'Social Studies'),
  general('عامة', 'مادة عامة', 'General');

  const Subject(this._ar, this._full, this.englishName);
  final String _ar;
  final String _full;

  /// اسم المادة في الورقة الإنكليزية.
  final String englishName;

  String get arabicShort => _ar;
  String get label => say(_ar, englishName);
  String get fullName => say(_full, englishName);

  /// اسم المادة في الورقة العربية، مهما كانت لغة الشاشة.
  String get arabicName => _full;
}
