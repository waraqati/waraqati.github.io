import 'package:material_ui/material_ui.dart';

import '../math/math_view.dart';
import '../quran/quran_ref.dart';
import '../quran/quran_view.dart';

/// ما يُرسم داخل النص كتلة واحدة: معادلة أو آية.
class InlinePiece extends StatelessWidget {
  const InlinePiece(
    this.source, {
    super.key,
    required this.size,
    this.color,
    this.short = false,
  });

  /// داخل حقل كتابة، فتُختصر الآية.
  final bool short;

  final String source;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final verse = QuranRef.parse(source);
    return verse == null
        ? MathView(source, size: size * 1.1, color: color)
        : QuranView(verse, size: size, color: color, short: short);
  }
}
