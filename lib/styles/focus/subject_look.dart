import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../models/subject.dart';

/// لون كل مادة ورمزها في نمط التركيز.
class SubjectLook {
  const SubjectLook(
    this.color, {
    this.glyph,
    this.icon,
    this.onColor = AppColors.deepInk,
  });

  final Color color;
  final Color onColor;
  final String? glyph;
  final IconData? icon;

  /// ما يُكتب على اللون فاتح، فاللون نفسه داكن.
  bool get light => onColor.computeLuminance() > 0.4;

  /// يصلح نصاً فوق [onColor].
  Color get onButton => light ? color : Colors.white;

  static SubjectLook of(Subject subject) {
    final base = _base(subject);
    final (color, onColor) = AppColors.palette.tone(base.color, base.onColor);
    return SubjectLook(
      color,
      onColor: onColor,
      glyph: base.glyph,
      icon: base.icon,
    );
  }

  static SubjectLook _base(Subject subject) => switch (subject) {
    Subject.physics => const SubjectLook(
      Color(0xFF5B3FD6),
      icon: Icons.bolt,
      onColor: Colors.white,
    ),
    Subject.arabic => const SubjectLook(Color(0xFFFFC02E), glyph: 'ض'),
    Subject.math => const SubjectLook(Color(0xFFFF7A59), glyph: '√x'),
    Subject.chemistry => const SubjectLook(Color(0xFFC9EA52), glyph: 'H₂O'),
    Subject.computer => const SubjectLook(
      Color(0xFF1C1830),
      glyph: '</>',
      onColor: Colors.white,
    ),
    Subject.english => const SubjectLook(Color(0xFFF9B4DC), glyph: 'Aa'),
    Subject.islamic => const SubjectLook(
      Color(0xFF7FDCC4),
      icon: Icons.mosque_outlined,
    ),
    Subject.biology => const SubjectLook(
      Color(0xFF9BE08A),
      icon: Icons.eco_outlined,
    ),
    Subject.science => const SubjectLook(
      Color(0xFF93CBFF),
      icon: Icons.science_outlined,
    ),
    Subject.social => const SubjectLook(Color(0xFFF5CD94), icon: Icons.public),
    Subject.general => const SubjectLook(
      Color(0xFFE4E0EE),
      icon: Icons.description_outlined,
    ),
  };
}

/// رمز المادة، يصغر ليلائم المساحة المتاحة.
class SubjectMark extends StatelessWidget {
  const SubjectMark({
    super.key,
    required this.look,
    this.alignment = Alignment.center,
  });

  final SubjectLook look;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: look.glyph == null
        ? Icon(look.icon, size: 32, color: look.onColor)
        : Text(
            look.glyph!,
            // الرموز اللاتينية والرياضية تُقرأ من اليسار.
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 28,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: look.onColor,
            ),
          ),
  );
}
