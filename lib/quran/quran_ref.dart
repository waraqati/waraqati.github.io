/// آيات متتالية من سورة واحدة، أو جزء منها.
///
/// يُخزَّن الموضع في نص السؤال لا الآية نفسها، فلا يمكن أن يتغيّر حرف منها:
/// `⟦q:2:255-257⟧`، ومع كلمات البداية والنهاية `⟦q:2:255-257;w3-9⟧`.
class QuranRef {
  const QuranRef(
    this.sura,
    this.from,
    this.to, {
    this.firstWord = 0,
    this.lastWord,
    this.numbers = true,
    this.name = false,
  });

  static const String prefix = 'q:';

  static final RegExp _pattern = RegExp(
    r'^q:(\d{1,3}):(\d{1,3})-(\d{1,3})(?:;w(\d{1,3})-(\d{1,3})?)?(;x)?(;s)?$',
  );

  static QuranRef? parse(String source) {
    final m = _pattern.firstMatch(source);
    if (m == null) return null;
    final sura = int.parse(m[1]!);
    final from = int.parse(m[2]!);
    final to = int.parse(m[3]!);
    if (sura < 1 || sura > 114 || from < 1 || to < from) return null;
    return QuranRef(
      sura,
      from,
      to,
      firstWord: m[4] == null ? 0 : int.parse(m[4]!),
      lastWord: m[5] == null ? null : int.parse(m[5]!),
      numbers: m[6] == null,
      name: m[7] != null,
    );
  }

  final int sura;
  final int from;
  final int to;

  /// أول كلمة في الآية [from]، من الصفر.
  final int firstWord;

  /// آخر كلمة في الآية [to]، أو null إلى آخرها.
  final int? lastWord;

  /// رقم الآية بعد كل آية مكتملة.
  final bool numbers;

  /// اسم السورة بعد الآيات.
  final bool name;

  bool get whole => firstWord == 0 && lastWord == null;

  String get source =>
      '$prefix$sura:$from-$to'
      '${whole ? '' : ';w$firstWord-${lastWord ?? ''}'}'
      '${numbers ? '' : ';x'}${name ? ';s' : ''}';

  QuranRef copy({
    int? from,
    int? to,
    int? firstWord,
    int? Function()? lastWord,
    bool? numbers,
    bool? name,
  }) => QuranRef(
    sura,
    from ?? this.from,
    to ?? this.to,
    firstWord: firstWord ?? this.firstWord,
    lastWord: lastWord == null ? this.lastWord : lastWord(),
    numbers: numbers ?? this.numbers,
    name: name ?? this.name,
  );
}
