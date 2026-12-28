import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../math/equations.dart';
import '../models/exam.dart';
import '../models/rich_text.dart';
import 'inline_piece.dart';
import 'print_fonts.dart';

/// يعرض التنسيق أثناء الكتابة، والعلامات باهتة وصغيرة، والمعادلات مرسومة.
///
/// نص المعادلة كله داخل الحقل، لكن المؤشر لا يقف في وسطها.
class RichController extends TextEditingController {
  RichController({super.text});

  @override
  set value(TextEditingValue next) => super.value = _snap(value, next);

  static TextEditingValue _snap(TextEditingValue old, TextEditingValue next) {
    final selection = next.selection;
    if (!selection.isValid) return next;
    var start = selection.start;
    var end = selection.end;
    for (final (from, to, _) in equationsIn(next.text)) {
      if (selection.isCollapsed) {
        if (start > from && start < to) {
          // يتابع اتجاه حركة المؤشر.
          final forward = old.selection.isValid && old.selection.end <= from;
          start = end = forward ? to : from;
        }
      } else {
        if (start > from && start < to) start = from;
        if (end > from && end < to) end = to;
      }
    }
    if (start == selection.start && end == selection.end) return next;
    final reversed = selection.baseOffset > selection.extentOffset;
    return next.copyWith(
      selection: TextSelection(
        baseOffset: reversed ? end : start,
        extentOffset: reversed ? start : end,
      ),
    );
  }

  static bool _thin(String mark) => mark != '*' && mark != '_';

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final parse = RichParse(text);
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    final normal = base.fontSize ?? 17;
    final color = base.color ?? AppColors.ink;

    double sizeAt(int i) => parse.styles[i].size == null
        ? normal
        // نسبة الحجم إلى خط الورقة، بحدود تبقي الحقل صالحاً للكتابة.
        : (normal * parse.styles[i].size! / ExamDraft.defaultFontSize).clamp(
            11.0,
            40.0,
          );
    Color colorAt(int i) => parse.styles[i].color == null
        ? color
        : AppColors.print(parse.styles[i].color!);

    TextStyle at(int i) {
      final s = parse.styles[i];
      final active = i >= composing.start && i < composing.end;
      if (parse.isMarker[i]) {
        return base.copyWith(
          // علامات الحجم واللون طويلة، فتُصغَّر حتى لا تقطع القراءة.
          fontSize: _thin(text[i]) ? 3 : 10,
          fontWeight: FontWeight.w400,
          color: color.withValues(alpha: 0.38),
        );
      }
      return base.copyWith(
        fontWeight: s.bold ? FontWeight.w700 : null,
        color: colorAt(i),
        decoration: s.underline || active ? TextDecoration.underline : null,
        fontSize: sizeAt(i),
        fontFamily: s.font == null ? null : PrintFonts.family(s.font!),
        fontFamilyFallback: s.font == null
            ? PrintFonts.fallback
            : PrintFonts.fallbackOf(s.font!),
      );
    }

    final spans = <InlineSpan>[];
    var start = 0;
    void flush(int end) {
      if (end > start) {
        spans.add(TextSpan(text: text.substring(start, end), style: at(start)));
      }
      start = end;
    }

    for (var i = 1; i <= text.length; i++) {
      final equation = parse.equationAt(start);
      if (equation != null && start == equation.$1) {
        final (from, to, source) = equation;
        spans
          ..add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InlinePiece(
                  source,
                  size: sizeAt(from),
                  color: colorAt(from),
                  short: true,
                ),
              ),
            ),
          )
          // بقية نص المعادلة: موجودة ليبقى طول النص صحيحاً، وغير مرئية.
          ..add(
            TextSpan(
              text: '\u2060' * (to - from - 1),
              style: base.copyWith(
                fontSize: 0.01,
                color: const Color(0x00000000),
              ),
            ),
          );
        start = to;
        i = to;
        continue;
      }
      final same =
          i < text.length &&
          parse.equationAt(i) == null &&
          parse.isMarker[i] == parse.isMarker[start] &&
          (!parse.isMarker[i] || _thin(text[i]) == _thin(text[start])) &&
          parse.styles[i] == parse.styles[start] &&
          (i >= composing.start && i < composing.end) ==
              (start >= composing.start && start < composing.end);
      if (!same) flush(i);
    }
    return TextSpan(style: base, children: spans);
  }
}

/// حذف أي جزء من معادلة يحذفها كلها، فلا تبقى معادلة مكسورة.
class WholeEquationFormatter extends TextInputFormatter {
  const WholeEquationFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final before = oldValue.text;
    final after = newValue.text;
    final equations = equationsIn(before);
    if (equations.isEmpty || before == after) return newValue;
    var start = 0;
    while (start < before.length &&
        start < after.length &&
        before.codeUnitAt(start) == after.codeUnitAt(start)) {
      start++;
    }
    var tail = 0;
    while (tail < before.length - start &&
        tail < after.length - start &&
        before.codeUnitAt(before.length - 1 - tail) ==
            after.codeUnitAt(after.length - 1 - tail)) {
      tail++;
    }
    var from = start;
    var to = before.length - tail;
    if (from == to) {
      // إدراج فقط، ولا يقع داخل معادلة لأن المؤشر لا يقف فيها.
      return newValue;
    }
    for (final (a, b, _) in equations) {
      if (from < b && to > a) {
        if (a < from) from = a;
        if (b > to) to = b;
      }
    }
    if (from == start && to == before.length - tail) return newValue;
    final typed = after.substring(start, after.length - tail);
    return TextEditingValue(
      text: before.replaceRange(from, to, typed),
      selection: TextSelection.collapsed(offset: from + typed.length),
    );
  }
}
