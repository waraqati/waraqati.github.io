import '../app/ui_lang.dart';
import 'exam.dart';
import 'print_style.dart';
import 'subject.dart';

/// تسميات الورقة بحسب لغتها. ورقة الإنكليزي من اليسار وبعناوين إنكليزية.
class ExamLabels {
  const ExamLabels({required this.english});

  factory ExamLabels.of(ExamDraft paper) => ExamLabels(english: paper.english);

  final bool english;

  static const _arabicLetters = 'أبجدهوزحطي';
  static const _latinLetters = 'ABCDEFGHIJ';

  String kind(PaperKind kind) => !english ? kind.arabic : kind.english;

  String subject(Subject subject) =>
      english ? subject.englishName : subject.arabicName;

  String grade(String grade) => english ? _grades[grade] ?? grade : grade;

  static const Map<String, String> _grades = {
    'الأول الابتدائي': 'First Primary',
    'الثاني الابتدائي': 'Second Primary',
    'الثالث الابتدائي': 'Third Primary',
    'الرابع الابتدائي': 'Fourth Primary',
    'الخامس الابتدائي': 'Fifth Primary',
    'السادس الابتدائي': 'Sixth Primary',
    'الأول المتوسط': 'First Intermediate',
    'الثاني المتوسط': 'Second Intermediate',
    'الثالث المتوسط': 'Third Intermediate',
    'الرابع العلمي': 'Fourth Scientific',
    'الخامس العلمي': 'Fifth Scientific',
    'السادس العلمي': 'Sixth Scientific',
    'الرابع الأدبي': 'Fourth Literary',
    'الخامس الأدبي': 'Fifth Literary',
    'السادس الأدبي': 'Sixth Literary',
  };

  String marks(double value) => english
      ? '${formatNumber(value)} ${value == 1 ? 'mark' : 'marks'}'
      : marksCount(value);

  /// «أجب عن فرعين فقط».
  String answerOnly(int count, {required bool branches, bool short = false}) =>
      english && short
      ? 'Do $count only'
      : english
      ? 'Answer $count ${branches ? 'branch' : 'point'}'
            '${count == 1
                ? ''
                : branches
                ? 'es'
                : 's'} only'
      : branches
      ? 'أجب عن ${_masculine(count, 'فرع', 'فرعين', 'فروع')} فقط'
      : 'أجب عن ${switch (count) {
          1 => 'نقطة واحدة',
          2 => 'نقطتين',
          >= 3 && <= 10 => '${_fewPoints[count - 3]} نقاط',
          _ => '$count نقطة',
        }} فقط';

  /// «ملاحظة: الإجابة عن أربعة أسئلة فقط».
  String answerQuestions(int count) => english
      ? 'Note: Answer $count question${count == 1 ? '' : 's'} only'
      : 'ملاحظة: الإجابة عن ${_masculine(count, 'سؤال', 'سؤالين', 'أسئلة')} فقط';

  static const List<String> _few = [
    'ثلاثة', 'أربعة', 'خمسة', 'ستة', 'سبعة', 'ثمانية', 'تسعة', 'عشرة', //
  ];

  static const List<String> _fewPoints = [
    'ثلاث', 'أربع', 'خمس', 'ست', 'سبع', 'ثماني', 'تسع', 'عشر', //
  ];

  static String _masculine(int n, String one, String two, String many) =>
      switch (n) {
        1 => '$one واحد',
        2 => two,
        >= 3 && <= 10 => '${_few[n - 3]} $many',
        _ => '$n $one',
      };

  String question(int index) => english ? 'Q${index + 1}' : 'س${index + 1}';

  static const List<String> _ordinals = [
    'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', //
    'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر',
  ];

  /// رقم السؤال كما يُطبع.
  String printedQuestion(int index, QuestionNumbering numbering) =>
      switch (numbering) {
        QuestionNumbering.short || QuestionNumbering.slash => question(index),
        QuestionNumbering.long when english => 'Question ${index + 1}',
        QuestionNumbering.long =>
          'السؤال ${index < _ordinals.length ? _ordinals[index] : index + 1}',
      };

  String letter(int index) {
    final letters = english ? _latinLetters : _arabicLetters;
    return index < letters.length ? letters[index] : '${index + 1}';
  }

  /// الصيغة التي تظهر إن لم يكتب المدرس صيغة للفرع.
  String defaultPrompt(BranchType type) => switch (type) {
    BranchType.free => '',
    BranchType.choice =>
      english ? 'Choose the correct answer' : 'اختر الإجابة الصحيحة',
    BranchType.trueFalse =>
      english
          ? 'Write (True) or (False)'
          : 'ضع كلمة (صح) أو (خطأ) أمام كل عبارة',
    BranchType.fillBlank =>
      english ? 'Fill in the blanks' : 'أكمل الفراغات الآتية',
    BranchType.explain => english ? 'Give reasons' : 'علّل ما يأتي',
    BranchType.problem => english ? 'Solve the following' : 'حل المسائل الآتية',
    BranchType.poem => english ? 'Read the poem' : 'اقرأ الأبيات الآتية',
    BranchType.passage => english ? 'Read the passage' : 'اقرأ النص الآتي',
    BranchType.verse => english ? 'Read the text' : 'اقرأ النص الكريم',
    BranchType.matching => english ? 'Match the columns' : 'صل بين العمودين',
    BranchType.table => english ? 'Complete the table' : 'أكمل الجدول الآتي',
  };
}

/// اسم الصف بلغة الشاشة. المحفوظ في الورقة هو العربي دائماً.
String gradeName(String grade) =>
    ExamLabels(english: UiLang.english.value).grade(grade);

String formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

String marksCount(double value) => switch (value) {
  1 => 'درجة واحدة',
  2 => 'درجتان',
  >= 3 && <= 10 => '${formatNumber(value)} درجات',
  _ => '${formatNumber(value)} درجة',
};

/// يقبل الأرقام العربية والفاصلة العشرية. يعيد null إن لم يكن رقماً موجباً.
double? parseNumber(String input) {
  final latin = StringBuffer();
  for (final rune in input.trim().runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      latin.writeCharCode(rune - 0x0660 + 0x30);
    } else if (rune == 0x066B || rune == 0x060C || rune == 0x2C) {
      latin.write('.');
    } else {
      latin.writeCharCode(rune);
    }
  }
  final value = double.tryParse(latin.toString());
  return value == null || !value.isFinite || value <= 0 || value > 1000
      ? null
      : (value * 100).roundToDouble() / 100;
}
