/// «سؤال واحد»، «سؤالان»، «5 أسئلة»، «12 سؤالاً».
String questionsCount(int n, {bool object = false}) => switch (n) {
  0 => 'بلا أسئلة',
  1 => object ? 'سؤالاً واحداً' : 'سؤال واحد',
  2 => object ? 'سؤالين' : 'سؤالان',
  <= 10 => '$n أسئلة',
  _ => '$n سؤالاً',
};

String papersCount(int n) => switch (n) {
  0 => '',
  1 => 'ورقة واحدة',
  2 => 'ورقتان',
  <= 10 => '$n أوراق',
  _ => '$n ورقة',
};

/// يوحّد أشكال الحروف حتى يجد البحث «الأحياء» عند كتابة «الاحياء».
String normalizeArabic(String input) {
  final out = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        rune == 0x0640) {
      continue; // تشكيل وتطويل
    }
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(rune - 0x0660 + 0x30);
      continue;
    }
    out.write(switch (String.fromCharCode(rune)) {
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ة' => 'ه',
      'ى' => 'ي',
      final other => other,
    });
  }
  return out.toString().trim();
}

String timeAgo(DateTime time, DateTime now) {
  final diff = now.difference(time);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60) {
    return switch (diff.inMinutes) {
      1 => 'قبل دقيقة',
      2 => 'قبل دقيقتين',
      <= 10 => 'قبل ${diff.inMinutes} دقائق',
      _ => 'قبل ${diff.inMinutes} دقيقة',
    };
  }
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(time.year, time.month, time.day)).inDays;
  if (days <= 0) {
    return switch (diff.inHours) {
      1 => 'قبل ساعة',
      2 => 'قبل ساعتين',
      <= 10 => 'قبل ${diff.inHours} ساعات',
      _ => 'قبل ${diff.inHours} ساعة',
    };
  }
  if (days == 1) return 'أمس';
  return '${time.year}/${time.month}/${time.day}';
}
