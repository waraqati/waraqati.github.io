import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../models/rich_text.dart';
import 'inline_piece.dart';
import 'print_fonts.dart';

/// نص منسّق للقراءة فقط. يتجاهل الأحجام الخاصة، فمكانها المعاينة.
class RichLabel extends StatelessWidget {
  const RichLabel(this.text, {super.key, required this.style, this.lead = ''});

  final String text;
  final String lead;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final parse = RichParse(text);
    var next = 0;
    final spans = <InlineSpan>[if (lead.isNotEmpty) TextSpan(text: lead)];
    for (final (run, s) in parse.runs) {
      final look = TextStyle(
        fontWeight: s.bold ? FontWeight.w700 : null,
        decoration: s.underline ? TextDecoration.underline : null,
        color: s.color == null ? null : AppColors.print(s.color!),
        fontFamily: s.font == null ? null : PrintFonts.family(s.font!),
        fontFamilyFallback: s.font == null
            ? PrintFonts.fallback
            : PrintFonts.fallbackOf(s.font!),
      );
      final parts = run.split(equationMark);
      for (var i = 0; i < parts.length; i++) {
        if (i > 0 && next < parse.equations.length) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: InlinePiece(
                parse.equations[next++].$3,
                size: style.fontSize ?? 15,
                color: look.color ?? style.color ?? AppColors.ink,
              ),
            ),
          );
        }
        if (parts[i].isNotEmpty) {
          spans.add(TextSpan(text: parts[i], style: look));
        }
      }
    }
    return Text.rich(TextSpan(children: spans), style: style);
  }
}
