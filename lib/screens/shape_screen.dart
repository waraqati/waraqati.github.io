import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../app/ui_lang.dart';
import '../shapes/geo_shape.dart';
import '../shapes/shape_painter.dart';
import '../widgets/centered_body.dart';

/// اختيار شكل ثم كتابة رؤوسه وقياساته. تعيد [GeoShape] أو null.
class ShapeScreen extends StatefulWidget {
  const ShapeScreen({super.key, this.initial});

  final GeoShape? initial;

  @override
  State<ShapeScreen> createState() => _ShapeScreenState();
}

class _ShapeScreenState extends State<ShapeScreen> {
  late GeoShape? _shape = widget.initial;

  static GeoShape _fresh(ShapeKind kind) => GeoShape(
    kind,
    points: switch (kind) {
      ShapeKind.axes => const ['x', 'y'],
      ShapeKind.circle || ShapeKind.sphere => const ['O'],
      ShapeKind.semicircle => const ['A', 'B', 'O'],
      _ => 'ABCDEF'.split('').take(kind.points).toList(),
    },
    sides: List.filled(kind.sides, ''),
    start: kind == ShapeKind.numberLine ? -5 : 0,
  );

  @override
  Widget build(BuildContext context) {
    final shape = _shape;
    return PopScope(
      // الرجوع من الكتابة يعيد إلى الأشكال، لا إلى الورقة.
      canPop: shape == null || widget.initial != null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _shape = null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(shape?.kind.label ?? say('شكل هندسي', 'Shape')),
          actions: [
            if (shape != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(shape),
                  child: Text(
                    widget.initial == null
                        ? say('إدراج', 'Insert')
                        : say('تم', 'Done'),
                  ),
                ),
              ),
          ],
        ),
        body: shape == null ? _choose() : _edit(shape),
      ),
    );
  }

  Widget _choose() => ListView(
    padding: EdgeInsets.fromLTRB(
      16,
      4,
      16,
      24 + MediaQuery.paddingOf(context).bottom,
    ),
    children: [
      CenteredBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in ShapeGroup.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
                child: Text(
                  group.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: accentOf(context),
                  ),
                ),
              ),
              GridView.extent(
                maxCrossAxisExtent: 130,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final kind in ShapeKind.values)
                    if (kind.group == group) _tile(kind),
                ],
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _tile(ShapeKind kind) => Material(
    color: AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: AppColors.line),
    ),
    child: InkWell(
      onTap: () => setState(() => _shape = _fresh(kind)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ShapeView(
                  GeoShape(kind),
                  labels: false,
                  color: accentOf(context),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(kind.label, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _edit(GeoShape shape) => Column(
    children: [
      Container(
        // بيضاء دائماً، فهكذا تُطبع.
        color: Colors.white,
        height: MediaQuery.sizeOf(context).height < 620 ? 150 : 230,
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        child: ShapeView(shape),
      ),
      Expanded(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            CenteredBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (shape.kind.points > 0)
                    _labels(
                      shape.kind == ShapeKind.axes
                          ? say('اسم المحورين', 'Axis names')
                          : say('الرؤوس والنقاط', 'Points'),
                      shape.points,
                      shape.kind.points,
                      (v) => shape.copy(points: v),
                      'p',
                    ),
                  if (shape.kind.sides > 0)
                    _labels(
                      say(
                        'القياسات (اتركه فارغاً إن لم ترده)',
                        'Measures (leave blank if not needed)',
                      ),
                      shape.sides,
                      shape.kind.sides,
                      (v) => shape.copy(sides: v),
                      's',
                      marks: true,
                    ),
                  if (shape.kind == ShapeKind.numberLine) ...[
                    _number(
                      say('أول رقم', 'First number'),
                      shape.start,
                      -100,
                      (v) => shape.copy(start: v),
                    ),
                    _number(
                      say('الزيادة', 'Step'),
                      shape.step,
                      1,
                      (v) => shape.copy(step: v),
                    ),
                  ],
                  if (geometryOf(shape.kind).strokes.any((s) => s.fill))
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(say('تظليل الشكل', 'Shade the shape')),
                      value: shape.shaded,
                      onChanged: (v) =>
                          setState(() => _shape = shape.copy(shaded: v)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _labels(
    String title,
    List<String> values,
    int count,
    GeoShape Function(List<String>) set,
    String id, {
    bool marks = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 14, color: AppColors.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(
                width: marks ? 96 : 64,
                child: TextFormField(
                  key: ValueKey('${_shape!.kind.name}.$id$i'),
                  initialValue: i < values.length ? values[i] : '',
                  textAlign: TextAlign.center,
                  maxLength: 12,
                  decoration: InputDecoration(
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    hintText: marks ? '${i + 1}' : null,
                  ),
                  onChanged: (text) {
                    // تُقرأ القيم الأخيرة، فقد كُتب في حقل آخر قبله.
                    final now = id == 'p' ? _shape!.points : _shape!.sides;
                    final next = [
                      for (var n = 0; n < count; n++)
                        n == i ? text : (n < now.length ? now[n] : ''),
                    ];
                    setState(() => _shape = set(next));
                  },
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _number(
    String title,
    int value,
    int lowest,
    GeoShape Function(int) set,
  ) => Row(
    children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
      IconButton.filledTonal(
        tooltip: say('إنقاص', 'Decrease'),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value > lowest
            ? () => setState(() => _shape = set(value - 1))
            : null,
        icon: const Icon(Icons.remove),
      ),
      SizedBox(
        width: 52,
        child: Text(
          '\u200E$value',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton.filledTonal(
        tooltip: say('زيادة', 'Increase'),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value < 100
            ? () => setState(() => _shape = set(value + 1))
            : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}
