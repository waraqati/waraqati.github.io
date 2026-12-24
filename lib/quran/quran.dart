import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/arabic_text.dart';
import 'quran_ref.dart';

typedef Sura = ({String name, int first, int count});

/// آية في نتائج البحث: رقم السورة ورقم الآية فيها.
typedef Ayah = (int sura, int aya);

/// نص المصحف من «تنزيل» كما هو. يُحمّل عند أول حاجة إليه.
class Quran {
  Quran._(this.suras, this._text, this._plain);

  static Quran? _ready;
  static Future<Quran>? _loading;

  /// الموجود في الذاكرة، أو null قبل التحميل.
  static Quran? get ready => _ready;

  static Future<Quran> load() async {
    final done = _ready;
    if (done != null) return done;
    try {
      return _ready = await (_loading ??= _load());
    } on Object {
      _loading = null;
      rethrow;
    }
  }

  static Future<Quran> _load() async {
    Future<String> file(String name) =>
        rootBundle.loadString('assets/quran/$name', cache: false);
    final list = jsonDecode(await file('suras.json')) as List<dynamic>;
    final suras = <Sura>[];
    var first = 0;
    for (final row in list) {
      final [name as String, count as int] = row as List<dynamic>;
      suras.add((name: name, first: first, count: count));
      first += count;
    }
    final text = (await file('uthmani.txt')).split('\n');
    final plain = [
      for (final line in (await file('search.txt')).split('\n')) fold(line),
    ];
    if (text.length != first || plain.length != first) {
      throw StateError('quran files do not match');
    }
    return Quran._(suras, text, plain);
  }

  final List<Sura> suras;
  final List<String> _text;
  final List<String> _plain;

  Sura sura(int number) => suras[number - 1];

  String text(int sura, int aya) => _text[suras[sura - 1].first + aya - 1];

  bool contains(QuranRef ref) => ref.to <= sura(ref.sura).count;

  /// كلمات الآية، وعلامة الوقف مع الكلمة التي قبلها.
  List<String> words(int sura, int aya) {
    final out = <String>[];
    for (final word in text(sura, aya).split(' ')) {
      if (out.isNotEmpty && word.runes.every(_isPause)) {
        out.last = '${out.last} $word';
      } else {
        out.add(word);
      }
    }
    return out;
  }

  static bool hasPause(String word) => word.runes.any(_isPause);

  static bool _isPause(int r) => (r >= 0x6D6 && r <= 0x6DC) || r == 0x6E9;

  /// ما يُرسم بالترتيب: القوس، والكلمات، وأرقام الآيات. كل عنصر سطر من
  /// أجزاء لا يفصل بينها آخر السطر.
  List<List<String>> pieces(QuranRef ref) {
    final out = <List<String>>[];
    if (!contains(ref)) return out;
    for (var aya = ref.from; aya <= ref.to; aya++) {
      final all = words(ref.sura, aya);
      final start = aya == ref.from
          ? ref.firstWord.clamp(0, all.length - 1)
          : 0;
      final last = aya == ref.to ? ref.lastWord : null;
      final end = last == null
          ? all.length
          : (last + 1).clamp(start + 1, all.length);
      for (var i = start; i < end; i++) {
        out.add([
          if (out.isEmpty) '﴿',
          all[i],
          // الجزء المقطوع من آخره لا يأخذ رقم الآية.
          if (i == all.length - 1 && ref.numbers) '\u06DD${arabicDigits(aya)}',
        ]);
      }
    }
    out.last.add('﴾');
    return out;
  }

  String shown(QuranRef ref) => pieces(ref).map((p) => p.join(' ')).join(' ');

  /// «البقرة: ٢٥٥» أو «البقرة: ٢٥٥-٢٥٧».
  String title(QuranRef ref) =>
      '${sura(ref.sura).name}: ${arabicDigits(ref.from)}'
      '${ref.to > ref.from ? '-${arabicDigits(ref.to)}' : ''}';

  /// يبحث بنص الآية، أو «البقرة 255»، أو «2:255»، أو اسم السورة وحده.
  List<Ayah> search(String query, {int limit = 60}) {
    final wanted = fold(query);
    if (wanted.isEmpty) return const [];
    final place = _place(wanted);
    if (place != null) return place;
    if (wanted.length < 2) return const [];
    final exact = <int>[];
    final near = <int>[];
    final bones = _skeleton(wanted);
    for (var i = 0; i < _plain.length && exact.length < limit; i++) {
      if (_plain[i].contains(wanted)) {
        exact.add(i);
      } else if (bones.length > 3 &&
          near.length < limit &&
          _skeleton(_plain[i]).contains(bones)) {
        // «السماوات» و«السموات»: الألف تُكتب في أحد الرسمين دون الآخر.
        near.add(i);
      }
    }
    return [for (final i in exact.followedBy(near).take(limit)) _at(i)];
  }

  Ayah _at(int index) {
    final sura = suras.lastIndexWhere((s) => s.first <= index);
    return (sura + 1, index - suras[sura].first + 1);
  }

  List<Ayah>? _place(String query) {
    final m = RegExp(r'^(?:سوره )?(.*?)[\s:/،,-]*(\d{1,3})?$')
        .firstMatch(query);
    if (m == null) return null;
    var name = m[1]!.trim();
    final aya = m[2] == null ? null : int.parse(m[2]!);
    int? sura;
    final number = RegExp(r'^\d{1,3}$').hasMatch(name) ? int.parse(name) : null;
    if (number != null) {
      if (number <= 114 && number > 0) sura = number;
    } else {
      name = name
          .replaceFirst(RegExp(r'^سوره '), '')
          .replaceFirst(RegExp(r' ايه$'), '');
      final found = suras.indexWhere(
        (s) => fold(s.name) == name || fold(s.name) == 'ال$name',
      );
      if (found >= 0) sura = found + 1;
    }
    if (sura == null || aya == null) return null;
    return aya >= 1 && aya <= this.sura(sura).count ? [(sura, aya)] : const [];
  }

  /// أرقام السور التي يطابق اسمها ما كُتب.
  List<int> surasNamed(String query) {
    final name = fold(query).replaceFirst(RegExp(r'^سوره '), '');
    return [
      for (final (i, s) in suras.indexed)
        if (name.isEmpty || fold(s.name).contains(name) || '${i + 1}' == name)
          i + 1,
    ];
  }

  /// توحيد الحروف للبحث: بلا تشكيل ولا فرق بين الهمزات.
  static String fold(String text) =>
      normalizeArabic(text)
          .replaceAll('ؤ', 'و')
          .replaceAll('ئ', 'ي')
          .replaceAll('ء', '')
          .replaceAll(RegExp(r'\s+'), ' ');

  static String _skeleton(String folded) => folded.replaceAll('ا', '');
}

String arabicDigits(int value) => String.fromCharCodes([
  for (final c in '$value'.codeUnits) c - 0x30 + 0x660,
]);
