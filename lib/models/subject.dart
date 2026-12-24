/// المواد المتاحة. اسم القيمة (`name`) يُحفظ في التخزين، فلا يُغيَّر.
enum Subject {
  physics('الفيزياء'),
  arabic('العربي'),
  math('الرياضيات'),
  chemistry('الكيمياء'),
  computer('الحاسوب'),
  english('الإنكليزي'),
  islamic('الإسلامية'),
  biology('الأحياء'),
  science('العلوم'),
  social('الاجتماعيات'),
  general('عامة');

  const Subject(this.label);
  final String label;
}
