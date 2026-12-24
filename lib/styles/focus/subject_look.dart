import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tones.dart';
import '../../models/subject.dart';

/// ألوان كل مادة ورمزها في نمط التركيز.
///
/// لكل مادة صبغة فقط، من عائلة الشعار: أخضر النخلة وما يجاوره إلى الأزرق،
/// وذهب الشمس وما يجاوره إلى الطيني. السطوع متقارب للجميع، فلا يصرخ لون على آخر.
class SubjectLook {
  const SubjectLook._({
    required this.color,
    required this.onColor,
    required this.soft,
    required this.onSoft,
    required this.accent,
    this.glyph,
    this.icon,
  });

  factory SubjectLook.of(Subject subject, {AppPalette? palette}) {
    final p = palette ?? AppColors.palette;
    final (hue, chroma, glyph, icon) = _identity(subject);
    final Color color, onColor, soft, onSoft, accent;
    if (p.calm) {
      accent = onColor = onSoft = p.primary;
      color = soft = p.dark
          ? Color.lerp(p.surface, p.primary, 0.16)!
          : Color.lerp(Colors.white, p.primary, 0.12)!;
    } else if (p.dark) {
      color = tone(0.33, chroma * 0.7, hue);
      onColor = tone(0.95, chroma * 0.12, hue);
      soft = tone(0.29, chroma * 0.4, hue);
      onSoft = tone(0.86, chroma * 0.7, hue);
      accent = tone(0.8, chroma * 0.9, hue);
    } else {
      // الذهبي بسطوع الأخضر نفسه يصير بنياً باهتاً، فيُرفع قليلاً.
      final warm = hue > 20 && hue < 100;
      color = accent = tone(warm ? 0.49 : 0.42, chroma, hue);
      onColor = Colors.white;
      soft = tone(0.94, chroma * 0.34, hue);
      onSoft = tone(0.4, chroma, hue);
    }
    return SubjectLook._(
      color: color,
      onColor: onColor,
      soft: soft,
      onSoft: onSoft,
      accent: accent,
      glyph: glyph,
      icon: icon,
    );
  }

  /// لون رأس الورقة وما يُكتب عليه.
  final Color color;
  final Color onColor;

  /// البطاقات الصغيرة.
  final Color soft;
  final Color onSoft;

  /// الأزرار والتحديد داخل الورقة.
  final Color accent;
  final String? glyph;
  final IconData? icon;

  /// ما يُكتب على اللون فاتح، فاللون نفسه داكن.
  bool get light => onColor.computeLuminance() > 0.4;

  /// يصلح نصاً فوق [onColor].
  Color get onButton => light ? color : Colors.white;

  static (double hue, double chroma, String?, IconData?) _identity(
    Subject subject,
  ) => switch (subject) {
    Subject.physics => (168, 0.08, null, Icons.bolt),
    Subject.chemistry => (200, 0.075, 'H₂O', null),
    Subject.math => (248, 0.09, '√x', null),
    Subject.science => (225, 0.08, null, Icons.science_outlined),
    Subject.computer => (255, 0.035, '</>', null),
    Subject.islamic => (152, 0.085, null, Icons.mosque_outlined),
    Subject.biology => (130, 0.085, null, Icons.eco_outlined),
    Subject.arabic => (74, 0.11, 'ض', null),
    Subject.social => (50, 0.115, null, Icons.public),
    Subject.english => (25, 0.115, 'Aa', null),
    Subject.general => (168, 0.015, null, Icons.description_outlined),
  };
}

/// يلوّن الأزرار والحقول والتحديد في الشاشة بلون المادة.
class SubjectTheme extends StatelessWidget {
  const SubjectTheme({super.key, required this.subject, required this.child});

  final Subject subject;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: buildAppTheme(accent: SubjectLook.of(subject).accent),
    child: child,
  );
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
        ? Icon(look.icon, size: 32, color: look.onSoft)
        : Text(
            look.glyph!,
            // الرموز اللاتينية والرياضية تُقرأ من اليسار.
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 28,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: look.onSoft,
            ),
          ),
  );
}
