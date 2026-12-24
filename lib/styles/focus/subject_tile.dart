import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/subject.dart';
import 'subject_look.dart';

class SubjectTile extends StatefulWidget {
  const SubjectTile({
    super.key,
    required this.subject,
    required this.onTap,
    this.large = false,
    this.note = '',
  });

  final Subject subject;
  final VoidCallback onTap;
  final bool large;

  /// سطر صغير في البطاقة الكبيرة، مثل «4 أوراق».
  final String note;

  @override
  State<SubjectTile> createState() => _SubjectTileState();
}

class _SubjectTileState extends State<SubjectTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final look = SubjectLook.of(widget.subject);
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && !still ? 0.96 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: Material(
        color: widget.large ? look.color : look.soft,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          child: widget.large ? _large(look) : _small(look),
        ),
      ),
    );
  }

  Widget _label(SubjectLook look, double size) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      widget.subject.label,
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        fontWeight: size > 20 ? FontWeight.w700 : FontWeight.w600,
        color: widget.large ? look.onColor : look.onSoft,
      ),
    ),
  );

  Widget _large(SubjectLook look) => Stack(
    children: [
      Positioned(
        left: -34,
        bottom: -40,
        child: CustomPaint(
          size: Size.square(190),
          painter: _AtomPainter(Color.lerp(look.color, look.onColor, 0.2)!),
        ),
      ),
      if (widget.note.isNotEmpty)
        PositionedDirectional(
          start: 20,
          bottom: 18,
          child: Text(
            widget.note,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: look.onColor,
            ),
          ),
        ),
      Align(
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _label(look, 28),
        ),
      ),
    ],
  );

  Widget _small(SubjectLook look) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ExcludeSemantics(
            child: SubjectMark(
              look: look,
              alignment: AlignmentDirectional.centerStart,
            ),
          ),
        ),
        _label(look, 16),
      ],
    ),
  );
}

class _AtomPainter extends CustomPainter {
  const _AtomPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < 3; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 168, height: 64),
        stroke,
      );
      canvas.rotate(math.pi / 3);
    }
    canvas.drawCircle(Offset.zero, 13, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AtomPainter old) => old.color != color;
}
