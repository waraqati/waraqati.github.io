import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../math/equations.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../models/print_style.dart';
import '../../models/rich_text.dart';
import '../../state/paper_editor.dart';
import '../../widgets/print_fonts.dart';
import 'equation_flow.dart';
import 'image_flow.dart';

enum _Panel { none, format, more }

/// أدوات الكتابة فوق الكيبورد. اللوحة الثانية تفتح داخل الشريط نفسه، لأن أي
/// نافذة منبثقة تُفقد الحقل مؤشره وتحديده.
class TypingBar extends StatefulWidget {
  const TypingBar({super.key, required this.editor});

  final PaperEditor editor;

  @override
  State<TypingBar> createState() => _TypingBarState();
}

class _TypingBarState extends State<TypingBar> {
  static const List<double> _sizes = [
    8, 9, 10, 11, 12, 13, 14, 16, 18, 20, 22, 24, 28, 32, 36, 40, //
  ];

  /// ألوان داكنة تبقى مقروءة عند الطباعة.
  static List<(int?, String)> get _colors => [
    (null, say('أسود', 'Black')),
    (0xC62828, say('أحمر', 'Red')),
    (0x1565C0, say('أزرق', 'Blue')),
    (0x2E7D32, say('أخضر', 'Green')),
    (0xC2410C, say('برتقالي', 'Orange')),
    (0x6A1B9A, say('بنفسجي', 'Purple')),
    (0x5F6368, say('رمادي', 'Gray')),
  ];

  _Panel _panel = _Panel.none;

  PaperEditor get _editor => widget.editor;

  void _toggle(_Panel panel) =>
      setState(() => _panel = _panel == panel ? _Panel.none : panel);

  @override
  Widget build(BuildContext context) => _Follow(
    // يتبع تغيّر التحديد لتظهر حالة الغامق والحجم.
    listenable: _editor.active!.text,
    builder: (context) {
      final field = _editor.active;
      if (field == null) return const SizedBox.shrink();
      final value = field.formattable;
      final styles = selectedStyles(
        value.text,
        value.selection.start,
        value.selection.end,
      ).toList();
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: AppColors.palette.dark
              ? AppColors.bar
              : Color.lerp(accentOf(context), Colors.black, 0.4),
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                alignment: Alignment.bottomCenter,
                child: switch (_panel) {
                  _Panel.none => const SizedBox(width: double.infinity),
                  _Panel.format => _formatPanel(styles),
                  _Panel.more => _morePanel(),
                },
              ),
              _tools(styles),
            ],
          ),
        ),
      );
    },
  );

  Widget _tools(List<RichStyle> styles) {
    final found = _editor.findItem(_editor.active?.id);
    final bold = styles.isNotEmpty && styles.every((s) => s.bold);
    final under = styles.isNotEmpty && styles.every((s) => s.underline);
    final any = styles.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          if (found case (final branch, final i))
            _Tool(
              tip: say(
                '${branch.type.itemName} جديد${branch.type.itemName == 'فقرة' ? 'ة' : ''}',
                'New ${branch.type.itemName}',
              ),
              onTap: () => _editor.addItem(branch, afterId: branch.items[i].id),
              child: const Icon(Icons.add),
            ),
          if (found != null && found.$1.type == BranchType.fillBlank)
            _Tool(
              tip: say('إضافة فراغ', 'Add a blank'),
              onTap: _insertBlank,
              child: _ToolText(say('فراغ', 'Blank'), size: 14),
            ),
          if (_editor.paper.subject.usesMath || equationNear(_editor) != null)
            _Tool(
              tip: equationNear(_editor) == null
                  ? say('إدراج معادلة', 'Insert equation')
                  : say('تعديل المعادلة', 'Edit equation'),
              selected: equationNear(_editor) != null,
              onTap: () => insertEquation(context, _editor),
              child: const _ToolText('√x', ltr: true),
            ),
          if (_editor.paper.subject.usesQuran || verseNear(_editor) != null)
            _Tool(
              tip: verseNear(_editor) == null
                  ? say('إدراج آية', 'Insert verse')
                  : say('تعديل الآية', 'Edit verse'),
              selected: verseNear(_editor) != null,
              onTap: () => insertVerse(context, _editor),
              child: _ToolText(say('﴿آية﴾', 'Verse'), size: 14),
            ),
          _Tool(
            tip: say('الخط والحجم واللون', 'Font, size and colour'),
            selected: _panel == _Panel.format,
            onTap: () => _toggle(_Panel.format),
            child: _ToolText(say('الخط', 'Font'), size: 14),
          ),
          _Tool(
            tip: say('غامق', 'Bold'),
            selected: bold,
            onTap: any
                ? () => _editor.formatActive((s) => s.withBold(!bold))
                : null,
            child: const _ToolText('B', weight: FontWeight.w700),
          ),
          _Tool(
            tip: say('خط تحته', 'Underline'),
            selected: under,
            onTap: any
                ? () => _editor.formatActive((s) => s.withUnderline(!under))
                : null,
            child: const _ToolText('U', underline: true),
          ),
          if (found != null)
            _Tool(
              tip: say('أدوات الفقرة', 'Item tools'),
              selected: _panel == _Panel.more,
              onTap: () => _toggle(_Panel.more),
              child: const Icon(Icons.more_horiz),
            ),
          _Tool(
            tip: say('إنهاء الكتابة', 'Hide keyboard'),
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: const Icon(Icons.keyboard_hide_outlined),
          ),
        ],
      ),
    );
  }

  Widget _formatPanel(List<RichStyle> styles) {
    final any = styles.isNotEmpty;
    final paper = _editor.paper.fontSize;
    final first = styles.firstOrNull;
    final sameSize = styles.every((s) => s.size == first?.size);
    final sameFont = styles.every((s) => s.font == first?.font);
    final paperFont = _editor.paper.style.font;
    final sameColor = styles.every((s) => s.color == first?.color);
    final size = first?.size ?? paper;

    final sizes = {..._sizes, paper}.toList()..sort();

    void setSize(double value) => _editor.formatActive(
      // حجم الورقة نفسه يعني «بلا حجم خاص»، فيتبع الورقة إن تغيّرت.
      (s) => s.withSize(value == paper ? null : value),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            any
                ? (_hasSelection
                      ? say('النص المحدد', 'Selected text')
                      : say('نص الحقل كله', 'Whole field'))
                : say('اكتب نصاً أولاً ثم نسّقه', 'Type some text first'),
            style: const TextStyle(fontSize: 13, color: Color(0xFFC9C5D8)),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final font in PrintFont.values)
                  _Tool(
                    tip: '${say('خط', 'Font')} ${font.label}',
                    flexible: false,
                    width: 80,
                    selected:
                        any && sameFont && (first?.font ?? paperFont) == font,
                    // خط الورقة نفسه يعني «بلا خط خاص».
                    onTap: any
                        ? () => _editor.formatActive(
                            (s) => s.withFont(font == paperFont ? null : font),
                          )
                        : null,
                    child: Text(
                      font.label,
                      style: TextStyle(
                        fontFamily: PrintFonts.family(font),
                        fontFamilyFallback: PrintFonts.fallbackOf(font),
                        fontSize: 18,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              _Tool(
                tip: say('تصغير النص', 'Smaller'),
                flexible: false,
                onTap: any && size > minTextSize
                    ? () => setSize(size - 1)
                    : null,
                child: const Icon(Icons.remove),
              ),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: _SizeStrip(
                    // يبدأ عند الحجم الحالي لا عند 8.
                    first: sizes.indexWhere((v) => v >= size) - 1,
                    children: [
                      for (final value in sizes)
                        _Tool(
                          tip: '${say('حجم', 'Size')} ${formatNumber(value)}',
                          flexible: false,
                          selected: any && sameSize && size == value,
                          onTap: any ? () => setSize(value) : null,
                          child: _ToolText(formatNumber(value), size: 16),
                        ),
                    ],
                  ),
                ),
              ),
              _Tool(
                tip: say('تكبير النص', 'Larger'),
                flexible: false,
                onTap: any && size < maxTextSize
                    ? () => setSize(size + 1)
                    : null,
                child: const Icon(Icons.add),
              ),
            ],
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (color, name) in _colors)
                  _Tool(
                    tip: name,
                    flexible: false,
                    selected: any && sameColor && first?.color == color,
                    onTap: any
                        ? () => _editor.formatActive((s) => s.withColor(color))
                        : null,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF000000 | (color ?? 0)),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _morePanel() {
    final found = _editor.findItem(_editor.active?.id);
    if (found == null) return const SizedBox(width: double.infinity);
    final (branch, i) = found;
    final id = branch.items[i].id;
    Expanded action(IconData icon, String label, VoidCallback? onTap) =>
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white38,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
            onPressed: onTap,
            child: Column(
              children: [
                Icon(icon),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        );
    final actions = [
      action(
        Icons.arrow_upward,
        say('نقل لأعلى', 'Move up'),
        i > 0 ? () => _editor.moveItem(id, -1) : null,
      ),
      action(
        Icons.arrow_downward,
        say('نقل لأسفل', 'Move down'),
        i < branch.items.length - 1 ? () => _editor.moveItem(id, 1) : null,
      ),
      if (!_editor.paper.subject.usesMath)
        action(
          Icons.functions,
          say('معادلة', 'Equation'),
          () => insertEquation(context, _editor),
        ),
      if (!_editor.paper.subject.usesQuran)
        action(
          Icons.menu_book_outlined,
          say('آية', 'Verse'),
          () => insertVerse(context, _editor),
        ),
      if (branch.type.allowsImage)
        action(
          Icons.image_outlined,
          say('صورة', 'Image'),
          () => branch.items[i].image == null
              ? addImage(context, _editor, itemId: id)
              : showImageSheet(context, _editor, id),
        ),
      if (branch.type.allowsImage && branch.items[i].image == null)
        action(
          Icons.category_outlined,
          say('شكل', 'Shape'),
          () => addShape(context, _editor, itemId: id),
        ),
      if (branch.type.allowsImage)
        action(
          Icons.table_chart_outlined,
          say('جدول', 'Table'),
          () => addTable(context, _editor, itemId: id),
        ),
      action(
        Icons.delete_outline,
        say(
          branch.type.itemName == 'فقرة'
              ? say('حذف الفقرة', 'Delete item')
              : 'حذف ال${branch.type.itemName}',
          'Delete ${branch.type.itemName}',
        ),
        () => _editor.deleteItem(id),
      ),
    ];
    // أكثر من خمسة أزرار تضيق في صف واحد.
    final half = actions.length > 5
        ? (actions.length + 1) ~/ 2
        : actions.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: actions.sublist(0, half)),
          if (half < actions.length) Row(children: actions.sublist(half)),
        ],
      ),
    );
  }

  bool get _hasSelection {
    final selection = _editor.active!.text.selection;
    return selection.isValid && !selection.isCollapsed;
  }

  /// يدرج نقاط الفراغ مكان المؤشر.
  void _insertBlank() {
    final value = _editor.active!.text.value;
    const dots = ' .............. ';
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _editor.replaceActive(
      TextEditingValue(
        text: value.text.replaceRange(at.start, at.end, dots),
        selection: TextSelection.collapsed(offset: at.start + dots.length),
      ),
    );
  }
}

/// يعيد البناء عند تغيّر النص أو التحديد. التراجع يغيّر النص أثناء بناء
/// الشاشة، فيُؤجَّل التحديث إلى ما بعد الإطار.
class _Follow extends StatefulWidget {
  const _Follow({required this.listenable, required this.builder});

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  State<_Follow> createState() => _FollowState();
}

class _FollowState extends State<_Follow> {
  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(_Follow old) {
    super.didUpdateWidget(old);
    if (!identical(old.listenable, widget.listenable)) {
      old.listenable.removeListener(_changed);
      widget.listenable.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _SizeStrip extends StatefulWidget {
  const _SizeStrip({required this.first, required this.children});

  final int first;
  final List<Widget> children;

  @override
  State<_SizeStrip> createState() => _SizeStripState();
}

class _SizeStripState extends State<_SizeStrip> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.first > 0 ? widget.first * 48.0 : 0,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    child: Row(children: widget.children),
  );
}

class _ToolText extends StatelessWidget {
  const _ToolText(
    this.text, {
    this.size = 18,
    this.weight = FontWeight.w600,
    this.underline = false,
    this.ltr = false,
  });

  final bool ltr;
  final String text;
  final double size;
  final FontWeight weight;
  final bool underline;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(
        fontSize: size,
        fontWeight: weight,
        decoration: underline ? TextDecoration.underline : null,
      ),
    ),
  );
}

class _Tool extends StatelessWidget {
  const _Tool({
    required this.tip,
    required this.onTap,
    required this.child,
    this.selected = false,
    this.flexible = true,
    this.width = 48,
  });

  final String tip;
  final VoidCallback? onTap;
  final Widget child;
  final bool selected;

  /// يتقاسم عرض الشريط مع إخوته، أو يأخذ 48 ثابتة داخل قائمة أفقية.
  final bool flexible;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null
        ? Colors.white38
        : selected
        ? AppColors.deepInk
        : Colors.white;
    final button = Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onTap != null,
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            canRequestFocus: false,
            onTap: onTap,
            child: SizedBox(
              height: 48,
              width: flexible ? null : width,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: color),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: color),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return flexible ? Expanded(child: button) : button;
  }
}
