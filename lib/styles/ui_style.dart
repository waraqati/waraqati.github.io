/// طريقة الكتابة. البيانات والتصدير وشريط الأدوات مشتركة بينهما.
/// أسماء القيم تُحفظ على الجهاز، فلا تُغيَّر.
enum UiStyle {
  focus('التركيز', 'سؤال واحد في كل مرة'),
  paper('الورقة', 'تكتب على الورقة نفسها');

  const UiStyle(this.label, this.note);
  final String label;
  final String note;
}
