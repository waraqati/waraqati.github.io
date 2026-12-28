import 'dart:convert';

import '../app/ui_lang.dart';
import 'exam.dart';
import 'print_style.dart';

/// نمط جاهز: شكل الورقة كله بضغطة. لا يمس الأسئلة ولا ما كتبه المدرس.
enum PaperLook {
  classic(
    'كلاسيكي',
    'Classic',
    'عناوين مظللة وترويسة بثلاثة أعمدة',
    'Shaded titles and a three-column header',
  ),
  ministry(
    'على نمط الوزاري',
    'Ministry style',
    'خط نسخ وأرقام عربية وفاصل بين الأسئلة، بلا شعار رسمي',
    'Naskh font with separators, no official emblem',
  ),
  monthly(
    'شهري',
    'Monthly',
    'إطار ومربع للاسم ودائرة لكل درجة',
    'Border, name box and score ovals',
  ),
  formal(
    'نهائي رسمي',
    'Formal final',
    'إطار و«السؤال الأول» وتواقيع',
    'Border, long numbering and signatures',
  ),
  heritage(
    'تراثي',
    'Heritage',
    'خط أميري وإطار، للعربية والإسلامية',
    'Amiri font with a border',
  ),
  modern(
    'عصري',
    'Modern',
    'خط تجوال وترويسة بسطر واحد وفواصل خفيفة',
    'Tajawal font, one-line header, light separators',
  ),
  english(
    'إنكليزي',
    'English',
    'نيو رومان مائل و Q1/A/ ودوائر درجات',
    'Slanted Times, Q1/A/ and score ovals',
  ),
  saver(
    'توفير الورق',
    'Paper saver',
    'خط 12 وبلا تظليل، يتسع لأسئلة أكثر',
    'Size 12, no shading, fits more questions',
  );

  const PaperLook(this._ar, this._en, this._noteAr, this._noteEn);
  final String _ar;
  final String _en;
  final String _noteAr;
  final String _noteEn;
  String get label => say(_ar, _en);
  String get note => say(_noteAr, _noteEn);

  void apply(ExamDraft paper) {
    final style = paper.style;
    // كل نمط يبدأ من الأصل، فلا تختلط بقايا نمط سابق.
    style
      ..font = PrintFont.cairo
      ..boldAll = false
      ..arabicDigits = false
      ..numbering = QuestionNumbering.short
      ..shadedTitles = true
      ..separators = false
      ..border = false
      ..signatures = false
      ..headerLook = HeaderLook.classic
      ..scoreLook = ScoreLook.text
      ..frameColor = null
      ..bothNames = false
      ..italicBold = false
      ..minFontSize = 11;
    paper.fontSize = 14;
    switch (this) {
      case classic:
        break;
      case ministry:
        style
          ..font = PrintFont.naskh
          ..arabicDigits = !paper.english
          ..shadedTitles = false
          ..separators = true;
      case monthly:
        style
          ..border = true
          ..headerLook = HeaderLook.strip
          ..scoreLook = ScoreLook.ovals
          ..frameColor = 0x2E75B6;
      case formal:
        style
          ..border = true
          ..numbering = QuestionNumbering.long
          ..signatures = true;
      case heritage:
        style
          ..font = PrintFont.amiri
          ..border = true
          ..shadedTitles = false
          ..numbering = QuestionNumbering.long;
        paper.fontSize = 16;
      case modern:
        style
          ..font = PrintFont.tajawal
          ..headerLook = HeaderLook.strip
          ..shadedTitles = false
          ..separators = true
          ..frameColor = 0x2E8B57;
      case english:
        style
          ..font = PrintFont.times
          ..italicBold = true
          ..numbering = QuestionNumbering.slash
          ..shadedTitles = false
          ..border = true
          ..headerLook = HeaderLook.strip
          ..scoreLook = ScoreLook.ovals
          ..frameColor = 0xD9782D
          ..bothNames = true
          ..minFontSize = 10;
      case saver:
        style
          ..shadedTitles = false
          ..headerLook = HeaderLook.strip
          ..minFontSize = 9;
        paper.fontSize = 12;
    }
  }

  /// النمط المطابق لشكل الورقة الآن، أو null إن عدّله المدرس.
  static PaperLook? of(ExamDraft paper) {
    String shape(ExamDraft p) => '${p.fontSize}${jsonEncode(p.style.toJson())}';
    final now = shape(paper);
    for (final look in values) {
      final copy = ExamDraft.fromJson(
        jsonDecode(jsonEncode(paper.toJson())) as Map<String, dynamic>,
      );
      look.apply(copy);
      if (shape(copy) == now) return look;
    }
    return null;
  }
}
