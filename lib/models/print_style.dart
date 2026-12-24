/// خطوط الورقة المطبوعة. اسم القيمة يُحفظ في التخزين، فلا يُغيَّر.
enum PrintFont {
  cairo('كايرو', 'Cairo'),
  naskh('نسخ', 'Naskh'),
  amiri('أميري', 'Amiri'),
  tajawal('تجوال', 'Tajawal');

  const PrintFont(this.label, this.file);
  final String label;
  final String file;
}

enum QuestionNumbering {
  short('س1'),
  long('السؤال الأول');

  const QuestionNumbering(this.label);
  final String label;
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
    this.authority = '',
    this.principal = '',
    this.footerText = '',
  });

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
      authority: text('authority'),
      principal: text('principal'),
      footerText: text('footerText'),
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

  /// الجهة فوق اسم المدرسة، مثل «مديرية تربية البصرة».
  String authority;
  String principal;

  /// عبارة في آخر الورقة، مثل «مع تمنياتي لكم بالنجاح».
  String footerText;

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
    'authority': authority,
    'principal': principal,
    'footerText': footerText,
  };
}
