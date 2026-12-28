import '../app/ui_lang.dart';

/// خطوط الورقة المطبوعة. اسم القيمة يُحفظ في التخزين، فلا يُغيَّر.
enum PrintFont {
  cairo('كايرو', 'Cairo'),
  naskh('نسخ', 'Naskh'),
  amiri('أميري', 'Amiri'),
  tajawal('تجوال', 'Tajawal'),
  times('نيو رومان', 'Times', arabic: PrintFont.naskh),
  arial('أريال', 'Arial', arabic: PrintFont.almarai),
  almarai('المراعي', 'Almarai'),
  scheherazade('شهرزاد', 'Scheherazade'),
  kufi('كوفي', 'Kufi'),
  ruqaa('رقعة', 'Ruqaa');

  const PrintFont(this._ar, this.file, {this.arabic});
  final String _ar;
  final String file;

  /// خط لاتيني بلا حروف عربية، فتأتي العربية من هذا الخط.
  final PrintFont? arabic;
  String get label => say(_ar, this == times ? 'Times Roman' : file);
}

enum QuestionNumbering {
  short('س1', 'Q1'),
  long('السؤال الأول', 'Question 1'),

  /// ‏س1/ ثم 1. ثم «-» للجواب، كما تُكتب أوراق الإنكليزي عادة.
  slash('س1/', 'Q1/');

  const QuestionNumbering(this._ar, this._en);
  final String _ar;
  final String _en;
  String get label => say(_ar, _en);
}

enum HeaderLook {
  classic('ثلاثة أعمدة', 'Three columns'),
  strip('سطر واحد ومربع للاسم', 'One line and a name box');

  const HeaderLook(this._ar, this._en);
  final String _ar;
  final String _en;
  String get label => say(_ar, _en);
}

/// كيف تُكتب درجة السؤال على الورقة.
enum ScoreLook {
  text('كتابة بجانب السؤال', 'Written beside the question'),
  ovals('دائرة لكل سؤال', 'An oval for each question'),
  ovalsTotal('دوائر مع المجموع', 'Ovals with the total');

  const ScoreLook(this._ar, this._en);
  final String _ar;
  final String _en;
  String get label => say(_ar, _en);
}

/// خط الترويسة أو التذييل وحده. القيمة null تتبع خط الأسئلة.
class ZoneFont {
  ZoneFont({this.font, this.size, this.bold, this.color});

  factory ZoneFont.fromJson(Object? source) {
    final json = source is Map<String, dynamic> ? source : const {};
    final size = json['size'];
    final color = json['color'];
    return ZoneFont(
      font: PrintFont.values.where((f) => f.name == json['font']).firstOrNull,
      size: size is num ? size.toDouble().clamp(minSize, maxSize) : null,
      bold: json['bold'] is bool ? json['bold'] as bool : null,
      color: color is int ? color & 0xFFFFFF : null,
    );
  }

  static const double minSize = 9;
  static const double maxSize = 20;

  PrintFont? font;
  double? size;
  bool? bold;

  /// ‎0xRRGGBB، والأسود صفر.
  int? color;

  Map<String, dynamic> toJson() => {
    'font': ?font?.name,
    'size': ?size,
    'bold': ?bold,
    'color': ?color,
  };
}

/// شكل الورقة المطبوعة. آخر اختيار للمدرس يصير الافتراضي للورقة التالية.
class PrintStyle {
  PrintStyle({
    this.font = PrintFont.cairo,
    this.boldAll = false,
    this.color,
    this.minFontSize = 11,
    this.arabicDigits = false,
    this.numbering = QuestionNumbering.short,
    this.shadedTitles = true,
    this.separators = false,
    this.border = false,
    this.basmala = false,
    this.header = true,
    this.studentLine = true,
    this.signatures = false,
    this.pageNumbers = true,
    this.headerLook = HeaderLook.classic,
    this.scoreLook = ScoreLook.text,
    this.frameColor,
    this.bothNames = false,
    this.italicBold = false,
    this.authority = '',
    this.principal = '',
    this.footerText = '',
    ZoneFont? headerFont,
    ZoneFont? footerFont,
  }) : headerFont = headerFont ?? ZoneFont(),
       footerFont = footerFont ?? ZoneFont();

  factory PrintStyle.fromJson(Object? source) {
    final json = source is Map<String, dynamic> ? source : const {};
    final normal = PrintStyle();
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key] as bool : fallback;
    String text(String key) => json[key] is String ? json[key] as String : '';
    T pick<T extends Enum>(List<T> values, String key, T fallback) =>
        values.firstWhere((v) => v.name == json[key], orElse: () => fallback);
    final color = json['color'];
    final least = json['minFontSize'];
    return PrintStyle(
      font: pick(PrintFont.values, 'font', normal.font),
      boldAll: flag('boldAll', normal.boldAll),
      color: color is int ? color & 0xFFFFFF : null,
      minFontSize: least is num
          ? least.toDouble().clamp(lowestFontSize, 14)
          : normal.minFontSize,
      arabicDigits: flag('arabicDigits', normal.arabicDigits),
      numbering: pick(QuestionNumbering.values, 'numbering', normal.numbering),
      shadedTitles: flag('shadedTitles', normal.shadedTitles),
      separators: flag('separators', normal.separators),
      border: flag('border', normal.border),
      basmala: flag('basmala', normal.basmala),
      header: flag('header', normal.header),
      studentLine: flag('studentLine', normal.studentLine),
      signatures: flag('signatures', normal.signatures),
      pageNumbers: flag('pageNumbers', normal.pageNumbers),
      headerLook: pick(HeaderLook.values, 'headerLook', normal.headerLook),
      scoreLook: pick(ScoreLook.values, 'scoreLook', normal.scoreLook),
      frameColor: json['frameColor'] is int
          ? (json['frameColor'] as int) & 0xFFFFFF
          : null,
      bothNames: flag('bothNames', normal.bothNames),
      italicBold: flag('italicBold', normal.italicBold),
      authority: text('authority'),
      principal: text('principal'),
      footerText: text('footerText'),
      headerFont: ZoneFont.fromJson(json['headerFont']),
      footerFont: ZoneFont.fromJson(json['footerFont']),
    );
  }

  static const double lowestFontSize = 8;

  PrintFont font;
  bool boldAll;

  /// ‎0xRRGGBB، أو null للأسود.
  int? color;

  /// أصغر خط يصل إليه التصغير التلقائي.
  double minFontSize;

  /// أرقام الترقيم والدرجات. أرقام النص تبقى كما كتبها المدرس.
  bool arabicDigits;
  QuestionNumbering numbering;
  bool shadedTitles;
  bool separators;
  bool border;
  bool basmala;
  bool header;
  bool studentLine;
  bool signatures;
  bool pageNumbers;
  HeaderLook headerLook;
  ScoreLook scoreLook;

  /// لون مربع الاسم ودوائر الدرجات. ‎0xRRGGBB، أو null للأسود.
  int? frameColor;

  /// «Name:» و«الاسم:» معاً في مربع الاسم.
  bool bothNames;

  /// الغامق يُطبع مائلاً. لخط نيو رومان فقط.
  bool italicBold;
  bool get slanted => italicBold && font == PrintFont.times;

  /// الجهة فوق اسم المدرسة، مثل «مديرية تربية البصرة».
  String authority;
  String principal;

  /// عبارة في آخر الورقة، مثل «مع تمنياتي لكم بالنجاح».
  String footerText;

  final ZoneFont headerFont;
  final ZoneFont footerFont;

  Map<String, dynamic> toJson() => {
    'font': font.name,
    'boldAll': boldAll,
    'color': ?color,
    'minFontSize': minFontSize,
    'arabicDigits': arabicDigits,
    'numbering': numbering.name,
    'shadedTitles': shadedTitles,
    'separators': separators,
    'border': border,
    'basmala': basmala,
    'header': header,
    'studentLine': studentLine,
    'signatures': signatures,
    'pageNumbers': pageNumbers,
    if (headerLook != HeaderLook.classic) 'headerLook': headerLook.name,
    if (scoreLook != ScoreLook.text) 'scoreLook': scoreLook.name,
    'frameColor': ?frameColor,
    if (bothNames) 'bothNames': true,
    if (italicBold) 'italicBold': true,
    'authority': authority,
    'principal': principal,
    'footerText': footerText,
    'headerFont': headerFont.toJson(),
    'footerFont': footerFont.toJson(),
  };
}
