import 'package:material_ui/material_ui.dart';

import '../models/exam.dart';
import '../models/rich_text.dart';

/// يعرض التنسيق أثناء الكتابة، والعلامات باهتة وصغيرة.
class RichController extends TextEditingController {
  RichController({super.text});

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
    final color = base.color ?? const Color(0xFF000000);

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
        color: s.color == null ? null : Color(0xFF000000 | s.color!),
        decoration: s.underline || active ? TextDecoration.underline : null,
        // نسبة الحجم إلى خط الورقة، بحدود تبقي الحقل صالحاً للكتابة.
        fontSize: s.size == null
            ? null
            : (normal * s.size! / ExamDraft.defaultFontSize).clamp(11.0, 40.0),
      );
    }

    final spans = <TextSpan>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      final same =
          i < text.length &&
          parse.isMarker[i] == parse.isMarker[start] &&
          (!parse.isMarker[i] || _thin(text[i]) == _thin(text[start])) &&
          parse.styles[i] == parse.styles[start] &&
          (i >= composing.start && i < composing.end) ==
              (start >= composing.start && start < composing.end);
      if (same) continue;
      spans.add(TextSpan(text: text.substring(start, i), style: at(start)));
      start = i;
    }
    return TextSpan(style: base, children: spans);
  }
}
