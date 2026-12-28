import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/ui_lang.dart';
import '../app/theme.dart';
import '../math/equation_names.dart';
import '../math/equations.dart';
import '../math/math_parser.dart';
import '../math/math_view.dart';
import '../models/subject.dart';
import '../widgets/centered_body.dart';

/// يفتح محرر المعادلة. يعيد نص المعادلة، أو null عند الإلغاء.
Future<String?> editEquation(
  BuildContext context, {
  required Subject subject,
  String? source,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute<String>(
    fullscreenDialog: true,
    // بألوان الشاشة التي فتحتها.
    builder: (_) => Theme(
      data: Theme.of(context),
      child: EquationScreen(subject: subject, source: source),
    ),
  ),
);

/// الإدراج والتنقل بين الخانات الفارغة، بمعزل عن الواجهة ليُختبر.
class EquationInput {
  /// يدرج [key] مكان التحديد. النص المحدد يصير في الخانة الأولى.
  static TextEditingValue insert(TextEditingValue value, String key) {
    final text = value.text;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: text.length);
    final chosen = at.textInside(text);
    var piece = key;
    var caret = piece.length;
    final slot = _slot(piece, 0);
    if (slot != null) {
      piece = piece.replaceRange(slot, slot, chosen);
      caret = slot + chosen.length;
      // امتلأت الخانة الأولى، فننتقل إلى التالية إن وُجدت.
      if (chosen.isNotEmpty) caret = _slot(piece, caret) ?? piece.length;
    }
    return TextEditingValue(
      text: text.replaceRange(at.start, at.end, piece),
      selection: TextSelection.collapsed(offset: at.start + caret),
    );
  }

  /// المؤشر إلى الخانة الفارغة التالية، أو إلى خارج القوس الحالي.
  static TextEditingValue next(TextEditingValue value) {
    final text = value.text;
    final from = value.selection.isValid ? value.selection.end : 0;
    var to = _slot(text, from + 1);
    if (to == null) {
      final close = text.indexOf(RegExp(r'[|;,}\])]'), from);
      to = close < 0 ? (_slot(text, 0) ?? text.length) : close + 1;
    }
    return value.copyWith(
      selection: TextSelection.collapsed(offset: to),
      composing: TextRange.empty,
    );
  }

  static final RegExp _empty = RegExp(r'(?<=[{|;,(\[])(?=[}|;,)\]])');

  static int? _slot(String text, int from) => from > text.length
      ? null
      : _empty.allMatches(text, from).firstOrNull?.start;
}

class EquationScreen extends StatefulWidget {
  const EquationScreen({super.key, required this.subject, this.source});

  final Subject subject;
  final String? source;

  @override
  State<EquationScreen> createState() => _EquationScreenState();
}

class _EquationScreenState extends State<EquationScreen> {
  late bool _chemistry =
      widget.source?.startsWith(chemistryPrefix) ??
      widget.subject == Subject.chemistry;
  late final TextEditingController _text = TextEditingController(
    text: (widget.source ?? '').replaceFirst(
      RegExp('^${RegExp.escape(chemistryPrefix)}'),
      '',
    ),
  );
  final FocusNode _focus = FocusNode();
  int _tab = 0;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _source =>
      '${_chemistry ? chemistryPrefix : ''}${_text.text.trim()}';

  void _set(TextEditingValue value) {
    _text.value = value;
    _focus.requestFocus();
  }

  void _press(MathKey key) {
    HapticFeedback.selectionClick();
    _set(EquationInput.insert(_text.value, key.insert));
  }

  void _done() =>
      Navigator.of(context).pop(_text.text.trim().isEmpty ? '' : _source);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.source == null
            ? say('معادلة جديدة', 'New equation')
            : say('تعديل المعادلة', 'Edit equation'),
      ),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: FilledButton(
            onPressed: _done,
            child: Text(
              widget.source == null
                  ? say('إدراج', 'Insert')
                  : say('تم', 'Done'),
            ),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _text,
        builder: (context, _) {
          final palettes = palettesFor(widget.subject, chemistry: _chemistry);
          final tab = _tab.clamp(0, palettes.length - 1);
          return CenteredBody(
            // اللمس هنا لا يُخرج المؤشر من الحقل ولا يغلق الكيبورد.
            child: TextFieldTapRegion(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _preview(),
                  _input(),
                  _modes(),
                  _tabs(palettes, tab),
                  Expanded(child: _keys(palettes[tab])),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _preview() => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
    padding: const EdgeInsets.all(8),
    // مع الكيبورد تصغر ليبقى مكان للرموز.
    height:
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
            MediaQuery.sizeOf(context).height < 560
        ? 72
        : 112,
    decoration: BoxDecoration(
      color: AppColors.tint,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Center(
      child: _text.text.trim().isEmpty
          ? Text(
              say(
                'اختر رمزاً من الأسفل، أو اكتب بالكيبورد',
                'Pick a symbol below, or type',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: MathView(_source, size: 30, showSlots: true),
            ),
    ),
  );

  Widget _input() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            focusNode: _focus,
            autofocus: true,
            // وإلا حُدِّد النص كله بعد كل زر، فيمسحه الحرف التالي.
            selectAllOnFocus: false,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _done(),
            style: const TextStyle(
              fontFamily: 'WaraqatiMath',
              fontFamilyFallback: ['Alexandria'],
              fontSize: 20,
            ),
            decoration: InputDecoration(
              hintText: _chemistry ? 'H2SO4 + NaOH -> ' : 'v = {d|t}',
              hintTextDirection: TextDirection.ltr,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: say('الخانة التالية', 'Next box'),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _set(EquationInput.next(_text.value)),
          icon: const Icon(Icons.keyboard_tab),
        ),
        IconButton(
          tooltip: say('مسح', 'Delete'),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _set(TextEditingValue.empty),
          icon: const Icon(Icons.clear),
        ),
      ],
    ),
  );

  /// الوضعان ظاهران معاً، فلا يظن المدرس أن أحدهما غير موجود.
  Widget _modes() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
    child: SegmentedButton<bool>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      segments: [
        ButtonSegment(
          value: false,
          icon: const Icon(Icons.functions, size: 18),
          label: _modeName(say('رياضيات وفيزياء', 'Maths, physics')),
        ),
        ButtonSegment(
          value: true,
          icon: const Icon(Icons.science_outlined, size: 18),
          label: _modeName(say('كيمياء', 'Chemistry')),
        ),
      ],
      selected: {_chemistry},
      onSelectionChanged: (chosen) => setState(() {
        _chemistry = chosen.first;
        _tab = 0;
      }),
    ),
  );

  Widget _modeName(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  Widget _tabs(List<MathPalette> palettes, int tab) => SizedBox(
    height: 60,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      children: [
        for (var i = 0; i < palettes.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(mathName(palettes[i].title)),
              selected: i == tab,
              showCheckmark: false,
              selectedColor: accentOf(context),
              labelStyle: TextStyle(
                fontFamily: 'Alexandria',
                color: i == tab ? AppColors.onPrimary : AppColors.ink,
              ),
              onSelected: (_) => setState(() => _tab = i),
            ),
          ),
      ],
    ),
  );

  Widget _keys(MathPalette palette) => GridView.builder(
    key: PageStorageKey(palette.title),
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: palette.wide ? 340 : 84,
      mainAxisExtent: palette.wide ? 92 : 62,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
    ),
    itemCount: palette.keys.length,
    itemBuilder: (context, i) {
      final key = palette.keys[i];
      return Tooltip(
        message: mathName(key.name ?? key.insert),
        child: Material(
          color: palette.wide ? AppColors.surface : AppColors.tint,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: palette.wide
                ? BorderSide(color: AppColors.line)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            canRequestFocus: false,
            onTap: () => _press(key),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (palette.wide)
                    Text(
                      mathName(key.name ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MathView(key.show ?? key.insert, size: 21),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
