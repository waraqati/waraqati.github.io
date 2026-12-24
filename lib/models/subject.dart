/// المواد المتاحة. اسم القيمة (`name`) يُحفظ في التخزين، فلا يُغيَّر.
enum Subject {
  physics('الفيزياء', 'الفيزياء'),
  arabic('العربي', 'اللغة العربية'),
  math('الرياضيات', 'الرياضيات'),
  chemistry('الكيمياء', 'الكيمياء'),
  computer('الحاسوب', 'الحاسوب'),
  english('الإنكليزي', 'اللغة الإنكليزية'),
  islamic('الإسلامية', 'التربية الإسلامية'),
  biology('الأحياء', 'الأحياء'),
  science('العلوم', 'العلوم'),
  social('الاجتماعيات', 'الاجتماعيات'),
  general('عامة', 'مادة عامة');

  const Subject(this.label, this.fullName);
  final String label;
  final String fullName;
}
