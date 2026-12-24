import 'package:material_ui/material_ui.dart';

import 'rich_controller.dart';

/// حقل نص يتبع قيمة خارجية، فيتغيّر نصه عند التراجع والإعادة.
class BoundField extends StatefulWidget {
  const BoundField({
    super.key,
    required this.value,
    required this.onChanged,
    this.onFocus,
    this.requestFocus = false,
    this.decoration = const InputDecoration(),
    this.style,
    this.textDirection,
    this.multiline = false,
    this.rich = false,
    this.keyboardType,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final void Function(TextEditingController text, bool focused)? onFocus;
  final bool requestFocus;
  final InputDecoration decoration;
  final TextStyle? style;
  final TextDirection? textDirection;
  final bool multiline;

  /// يعرض الغامق والحجم واللون أثناء الكتابة.
  final bool rich;
  final TextInputType? keyboardType;

  @override
  State<BoundField> createState() => _BoundFieldState();
}

class _BoundFieldState extends State<BoundField> {
  late final TextEditingController _text = widget.rich
      ? RichController(text: widget.value)
      : TextEditingController(text: widget.value);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    if (widget.requestFocus) _grabFocus();
  }

  void _grabFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _focus.requestFocus();
  });

  bool _wasFocused = false;

  void _focusChanged() {
    _wasFocused = _focus.hasFocus;
    widget.onFocus?.call(_text, _wasFocused);
  }

  @override
  void didUpdateWidget(BoundField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) {
      _text.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
    if (widget.requestFocus && !old.requestFocus && !_focus.hasFocus) {
      _grabFocus();
    }
  }

  @override
  void dispose() {
    if (_wasFocused) {
      // حقل حُذف وفيه المؤشر لا يصله حدث فقدانه.
      final left = widget.onFocus;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => left?.call(_text, false),
      );
    }
    _focus
      ..removeListener(_focusChanged)
      ..dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    onChanged: widget.onChanged,
    inputFormatters: widget.rich ? const [WholeEquationFormatter()] : null,
    decoration: widget.decoration,
    style: widget.style,
    textDirection: widget.textDirection,
    // يكبر السطر مع كسر طويل أو آية بدل أن يتداخل مع ما فوقه.
    strutStyle: widget.rich ? StrutStyle.disabled : null,
    minLines: 1,
    maxLines: widget.multiline ? null : 1,
    keyboardType:
        widget.keyboardType ??
        (widget.multiline ? TextInputType.multiline : TextInputType.text),
    textInputAction: widget.multiline
        ? TextInputAction.newline
        : TextInputAction.done,
  );
}

/// زخرفة بلا إطار، للكتابة مباشرة داخل البطاقة.
InputDecoration bareDecoration(String hint) => InputDecoration(
  hintText: hint,
  hintMaxLines: 3,
  filled: false,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(vertical: 10),
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
);
