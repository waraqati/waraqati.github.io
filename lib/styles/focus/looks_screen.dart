import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/ui_lang.dart';
import '../../models/paper_look.dart';
import '../../widgets/centered_body.dart';

/// اختيار نمط الورقة من صورها. تعيد [PaperLook] أو null.
class LooksScreen extends StatelessWidget {
  const LooksScreen({super.key, required this.current});

  final PaperLook? current;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(say('نمط الورقة', 'Paper style'))),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        CenteredBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                say(
                  'يغيّر الشكل والخط فقط. أسئلتك ودرجاتها تبقى كما هي.',
                  'Changes the look only. Your questions and marks stay.',
                ),
                style: TextStyle(
                  fontSize: 14,
                  height: 1.7,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, box) {
                  final columns = (box.maxWidth / 190).ceil().clamp(2, 4);
                  final width = (box.maxWidth - 12 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 18,
                    children: [
                      for (final look in PaperLook.values)
                        SizedBox(width: width, child: _card(context, look)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _card(BuildContext context, PaperLook look) {
    final chosen = look == current;
    return Semantics(
      button: true,
      selected: chosen,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).pop(look),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              // أعلى الورقة يكفي لمعرفة نمطها، وبحجم يُقرأ.
              aspectRatio: 595 / 520,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: chosen ? accentOf(context) : AppColors.line,
                    width: chosen ? 3 : 1.4,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'assets/looks/${look.name}.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (chosen) ...[
                  Icon(Icons.check_circle, size: 18, color: accentOf(context)),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    look.label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              look.note,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
