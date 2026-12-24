import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/rich_text.dart';

void main() {
  RichStyle bold(RichStyle s) => s.withBold(true);

  test('قراءة العلامات', () {
    final runs = RichParse('أ **ب** __ج__ [[18:د]] [[#C62828:هـ]]').runs;
    expect(runs.map((r) => r.$1).join(), 'أ ب ج د هـ');
    expect(runs.firstWhere((r) => r.$1 == 'ب').$2.bold, isTrue);
    expect(runs.firstWhere((r) => r.$1 == 'ج').$2.underline, isTrue);
    expect(runs.firstWhere((r) => r.$1 == 'د').$2.size, 18);
    expect(runs.firstWhere((r) => r.$1 == 'هـ').$2.color, 0xC62828);
  });

  test('ما ليس تنسيقاً يبقى كما كتبه المدرس', () {
    for (final text in [
      'عاصمة العراق ______ وهي',
      '2 ** 3',
      'أ __ ب',
      '[[س]]',
      '[[18:بلا إغلاق',
      '**سطر\nآخر**',
      '****',
      ']]',
    ]) {
      expect(RichParse(text).plain, text);
    }
  });

  test('التحديد ينتقل مع النص والتطبيق مرتين يلغي', () {
    final on = restyle('قوة الجسم', 4, 9, bold);
    expect(on, (text: 'قوة **الجسم**', start: 6, end: 11));
    final off = restyle(on.text, on.start, on.end, (s) => s.withBold(false));
    expect(off, (text: 'قوة الجسم', start: 4, end: 9));
  });

  test('بلا تحديد يُنسَّق النص كله، وكل سطر وحده', () {
    expect(restyle('أب\nجد', 1, 1, bold).text, '**أب**\n**جد**');
  });

  test('الغامق داخل خط تحته لا يكسر العلامات', () {
    final a = restyle('واحد اثنان', 0, 10, (s) => s.withUnderline(true));
    final b = restyle(a.text, a.start + 5, a.end, bold);
    expect(b.text, '__واحد **اثنان**__');
  });

  test('عمليات عشوائية: النص الظاهر لا يتغير والنمط يُطبَّق تماماً', () {
    final random = Random(7);
    const plain = 'قوة الجسم 20 N\nتساوي ....... وحدة (SI)';
    for (var round = 0; round < 300; round++) {
      var raw = plain;
      final expected = List.filled(plain.length, RichStyle.plain);
      for (var step = 0; step < 8; step++) {
        final a = random.nextInt(plain.length);
        final b = a + 1 + random.nextInt(plain.length - a);
        if (plain.substring(a, b).trim().isEmpty) continue;
        final change = <RichStyle Function(RichStyle)>[
          bold,
          (s) => s.withBold(false),
          (s) => s.withUnderline(true),
          (s) => s.withSize(18),
          (s) => s.withSize(null),
          (s) => s.withColor(0x1565C0),
        ][random.nextInt(6)];
        final parse = RichParse(raw);
        final at = [
          for (var i = 0; i < raw.length; i++)
            if (!parse.isMarker[i]) i,
        ];
        final edit = restyle(raw, at[a], at[b - 1] + 1, change);
        raw = edit.text;
        for (var i = a; i < b; i++) {
          expected[i] = change(expected[i]);
        }
        final result = RichParse(raw);
        expect(result.plain, plain);
        expect(
          RichParse(raw.substring(0, edit.start)).raw.length <= edit.end,
          isTrue,
        );
        final styles = [
          for (var i = 0; i < raw.length; i++)
            if (!result.isMarker[i]) result.styles[i],
        ];
        for (var i = 0; i < plain.length; i++) {
          if (plain[i] != '\n') expect(styles[i], expected[i], reason: raw);
        }
      }
    }
  });

  test('نوع الخط لجزء من النص', () {
    final edit = restyle(
      'اقرأ النص الآتي',
      5,
      9,
      (s) => s.withFont(PrintFont.amiri),
    );
    expect(edit.text, 'اقرأ [[@amiri:النص]] الآتي');
    final both = restyle(edit.text, 0, 0, (s) => s.withSize(18));
    final parse = RichParse(both.text);
    expect(parse.plain, 'اقرأ النص الآتي');
    expect(parse.runs.map((r) => r.$2.font), [null, PrintFont.amiri, null]);
    expect(parse.runs.every((r) => r.$2.size == 18), isTrue);
    expect(
      restyle(both.text, 0, 0, (_) => RichStyle.plain).text,
      'اقرأ النص الآتي',
    );
  });
}
