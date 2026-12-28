import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../models/exam_labels.dart';
import '../../pdf/paper_pdf.dart';
import '../../pdf/paper_raster.dart';
import '../../pdf/pdf_fonts.dart';
import '../../state/paper_editor.dart';
import '../../widgets/bound_field.dart';
import '../focus/branch_sheet.dart';
import '../focus/image_flow.dart';
import '../focus/item_strip.dart';
import 'paper_target.dart';

/// نمط الورقة: الورقة كما ستُطبع، وكل سطر فيها يُعدَّل بالضغط عليه.
class PaperCanvas extends StatefulWidget {
  const PaperCanvas({
    super.key,
    required this.editor,
    required this.onInfo,
    required this.onFooter,
    required this.onMarks,
    required this.menu,
  });

  final PaperEditor editor;
  final VoidCallback onInfo;
  final VoidCallback onFooter;
  final VoidCallback onMarks;
  final Widget menu;

  @override
  State<PaperCanvas> createState() => _PaperCanvasState();
}

class _PaperCanvasState extends State<PaperCanvas> with WidgetsBindingObserver {
  static const Duration _pause = Duration(milliseconds: 350);
  static const List<double> _zooms = [1, 1.4, 1.8, 2.4];

  List<ui.Image> _pages = const [];
  List<PaperSpot> _spots = const [];
  bool _failed = false;
  int _generation = 0;
  int _zoom = 0;
  Timer? _timer;
  String _drawn = '';
  late int _question = _editor.index;

  /// المكان الذي يُكتب فيه الآن.
  String? _target;
  int _opened = 0;
  final GlobalKey _mark = GlobalKey();

  PaperEditor get _editor => widget.editor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _editor.addListener(_changed);
    unawaited(_draw());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _editor.removeListener(_changed);
    _timer?.cancel();
    for (final page in _pages) {
      page.dispose();
    }
    super.dispose();
  }

  /// ظهور الكيبورد يقصّر الورقة، فيُعاد السطر إلى مكان ظاهر.
  @override
  void didChangeMetrics() => _reveal();

  String _snapshot() => jsonEncode(_editor.paper.toJson()..remove('updatedAt'));

  void _changed() {
    final wanted = _editor.focusRequest;
    // نافذة مفتوحة فوق الورقة لها حقولها، فلا يُسحب المؤشر منها.
    if (wanted != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
      final current = PaperTarget.find(_editor, _target);
      final asked = PaperTarget.find(_editor, wanted);
      if (asked != null) {
        // العودة من محرر المعادلة إلى خيار: معرّف حقله هو معرّف فقرته.
        final same = current != null && current.fieldId == wanted;
        _editor.focusRequest = null;
        _open(same ? current.id : wanted);
      }
    }
    if (_editor.index != _question) {
      _question = _editor.index;
      if (PaperTarget.find(_editor, _target)?.question != _question) {
        _target = null;
      }
      _reveal();
    }
    if (_snapshot() != _drawn) {
      _timer?.cancel();
      _timer = Timer(_pause, () => unawaited(_draw()));
    }
    if (mounted) setState(() {});
  }

  Future<void> _draw() async {
    final generation = ++_generation;
    bool stale() => !mounted || generation != _generation;
    _drawn = _snapshot();
    var images = <ui.Image>[];
    try {
      final paper = _editor.paper;
      final pdf = await buildPaperPdf(
        paper,
        await PdfFontFiles.forPaper(paper),
        draft: true,
      );
      if (stale()) return;
      images = await rasterPages(
        pdf.bytes,
        dpi: _zoom == 0 ? 144 : 216,
        stale: stale,
      );
      if (stale()) {
        _release(images);
        return;
      }
      if (images.isEmpty) throw StateError('no pages');
      final old = _pages;
      setState(() {
        _pages = images;
        _spots = pdf.spots;
        _failed = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _release(old));
      _reveal();
    } on Object catch (error) {
      debugPrint('paper canvas failed: $error');
      _release(images);
      // إن وُجدت صورة سابقة تبقى، ويستمر التعديل عليها.
      if (!stale()) setState(() => _failed = true);
    }
  }

  static void _release(List<ui.Image> images) {
    for (final image in images) {
      image.dispose();
    }
  }

  void _open(String id) {
    _target = id;
    _opened++;
    _reveal();
  }

  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _target = null);
  }

  void _tapped(int page, Offset at, Size size) {
    PaperSpot? best;
    var least = 28.0;
    for (final spot in _spots.where((s) => s.page == page)) {
      final area = Rect.fromLTRB(
        spot.area.left * size.width,
        spot.area.top * size.height,
        spot.area.right * size.width,
        spot.area.bottom * size.height,
      );
      final dx = math.max(0, math.max(area.left - at.dx, at.dx - area.right));
      final dy = math.max(0, math.max(area.top - at.dy, at.dy - area.bottom));
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance < least) {
        least = distance;
        best = spot;
      }
    }
    if (best == null) {
      if (_target != null) _close();
    } else {
      _choose(best.id);
    }
  }

  void _choose(String id) {
    if (id == PaperSpot.header) {
      widget.onInfo();
      return;
    }
    if (id == PaperSpot.footer) {
      widget.onFooter();
      return;
    }
    if (PaperSpot.itemOfImage(id) case final item?) {
      final owner = PaperTarget.find(_editor, item);
      if (owner == null) return;
      setState(() => _target = null);
      if (owner.question != _editor.index) _editor.show(owner.question);
      unawaited(showImageSheet(context, _editor, item));
      return;
    }
    if (PaperSpot.itemOfTable(id) case final item?) {
      final owner = PaperTarget.find(_editor, item);
      if (owner == null) return;
      setState(() => _target = null);
      if (owner.question != _editor.index) _editor.show(owner.question);
      unawaited(addTable(context, _editor, itemId: item));
      return;
    }
    final target = PaperTarget.find(_editor, id);
    if (target == null) return;
    setState(() => _open(id));
    if (target.question != _editor.index) _editor.show(target.question);
  }

  /// أول مكان في السؤال الظاهر، أو المكان المفتوح.
  String? get _marked {
    if (_target != null) return _target;
    return _spots
        .where((s) => PaperTarget.find(_editor, s.id)?.question == _question)
        .firstOrNull
        ?.id;
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final place = _mark.currentContext;
      if (!mounted || place == null || !place.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          place,
          alignment: 0.35,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _setZoom(int value) {
    final sharper = _zoom == 0 || value == 0;
    setState(() => _zoom = value);
    if (sharper) unawaited(_draw());
    _reveal();
  }

  @override
  Widget build(BuildContext context) {
    final target = PaperTarget.find(_editor, _target);
    return Column(
      children: [
        // أثناء الكتابة يأخذ الكيبورد نصف الشاشة، فالمكان كله للورقة.
        if (_editor.active == null) _tools(),
        Expanded(
          child: ColoredBox(color: AppColors.tint, child: _paper()),
        ),
        if (target != null) _dock(target),
      ],
    );
  }

  Widget _tools() {
    final marks = _editor.scheme.question(_editor.question);
    Widget zoom(IconData icon, String tip, int to) => IconButton(
      tooltip: tip,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
      onPressed: to < 0 || to >= _zooms.length ? null : () => _setZoom(to),
      icon: Icon(icon),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 6, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              say('اضغط أي سطر لتعديله', 'Tap any line to edit it'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
          zoom(Icons.zoom_out, say('تصغير العرض', 'Zoom out'), _zoom - 1),
          zoom(Icons.zoom_in, say('تكبير العرض', 'Zoom in'), _zoom + 1),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: AppColors.tint,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: widget.onMarks,
            child: Text(
              marks == null
                  ? say('الدرجة', 'Marks')
                  : ExamLabels.of(_editor.paper).marks(marks),
            ),
          ),
          widget.menu,
        ],
      ),
    );
  }

  Widget _paper() {
    if (_pages.isEmpty) {
      return Center(
        child: _failed
            ? Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      say(
                        'تعذّر عرض الورقة على هذا الجهاز. يمكنك الرجوع إلى نمط «التركيز» من إعدادات مظهر التطبيق.',
                        'The page cannot be shown on this device. Switch to Focus style in the app appearance settings.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _draw,
                      child: Text(say('حاول مرة أخرى', 'Try again')),
                    ),
                  ],
                ),
              )
            : const CircularProgressIndicator(),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = (math.min(box.maxWidth, 760) - 20) * _zooms[_zoom];
        return SingleChildScrollView(
          key: const PageStorageKey('paper-canvas'),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth - 20),
              child: Column(
                children: [
                  for (var i = 0; i < _pages.length; i++) _page(i, width),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _page(int i, double width) {
    final image = _pages[i];
    final size = Size(width, width * image.height / image.width);
    final marked = _marked;
    final english = ExamLabels.of(_editor.paper).english;
    Rect place(Rect area) => Rect.fromLTRB(
      area.left * size.width - 4,
      area.top * size.height - 1,
      area.right * size.width + 4,
      area.bottom * size.height + 1,
    );
    // المكان المقسوم بين صفحتين يُعلَّم أوله فقط بالمفتاح.
    final first = _spots.where((s) => s.id == marked).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (tap) => _tapped(i, tap.localPosition, size),
        child: Container(
          width: size.width,
          height: size.height,
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x24101816),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RawImage(
                  image: image,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              // عند أول السطر، ليبدأ العرض المكبَّر من حيث تبدأ القراءة.
              if (first != null && first.page == i)
                Positioned(
                  key: _mark,
                  left: english
                      ? first.area.left * size.width
                      : first.area.right * size.width - 40,
                  top: first.area.top * size.height,
                  width: 40,
                  height: first.area.height * size.height,
                  child: const SizedBox.shrink(),
                ),
              for (final spot in _spots.where((s) => s.page == i))
                Positioned.fromRect(
                  rect: place(spot.area),
                  child: Semantics(
                    button: true,
                    label: _name(spot.id),
                    onTap: () => _choose(spot.id),
                    child: spot.id == _target
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              // الورقة بيضاء دائماً، فاللون للورق لا للمظهر.
                              color: const Color(0x140F5A46),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFF0F5A46),
                                width: 1.6,
                              ),
                            ),
                          )
                        : const SizedBox.expand(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _name(String id) {
    if (id == PaperSpot.header) return say('ترويسة الورقة', 'Paper header');
    if (id == PaperSpot.footer) return say('تذييل الورقة', 'Paper footer');
    if (PaperSpot.itemOfImage(id) != null) return say('صورة', 'Image');
    if (PaperSpot.itemOfTable(id) != null) return say('جدول', 'Table');
    final target = PaperTarget.find(_editor, id);
    return target == null
        ? ''
        : '${say('السؤال', 'Question')} ${target.question + 1}${say('، ', ', ')}${target.label}: ${target.value}';
  }

  /// حقل الكتابة أسفل الورقة، بحجم مريح مهما صغر خط الورقة.
  Widget _dock(PaperTarget target) {
    final english = ExamLabels.of(_editor.paper).english;
    final branch = target.branch;
    final item = _editor.item(target.fieldId ?? target.id);
    final next = PaperTarget.next(_editor, target.id, _spots);
    void save(String text) => _editor.edit(
      field: target.id,
      () => PaperTarget.find(_editor, target.id)?.write(text),
    );
    return TextFieldTapRegion(
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 16, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    target.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: accentOf(context),
                    ),
                  ),
                ),
                if (branch != null)
                  IconButton(
                    tooltip: say('خيارات السؤال', 'Question options'),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 44,
                    ),
                    onPressed: () =>
                        showBranchSheet(context, _editor, branch.id),
                    icon: const Icon(Icons.tune),
                  ),
                if (next != null)
                  TextButton(
                    onPressed: () => _choose(next),
                    child: Text(say('التالي', 'Next')),
                  ),
                IconButton(
                  tooltip: say('إغلاق', 'Close'),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 44,
                  ),
                  onPressed: _close,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 118),
              child: BoundField(
                key: ValueKey('${target.id}#$_opened'),
                value: target.value,
                rich: true,
                requestFocus: true,
                multiline: target.multiline,
                textDirection: english ? TextDirection.ltr : null,
                style: const TextStyle(fontSize: 17, height: 1.5),
                onChanged: save,
                onFocus: (text, focused) => _editor.setActive(
                  ActiveField(
                    target.fieldId ?? target.id,
                    text,
                    save,
                    placeholder: target.placeholder,
                  ),
                  focused: focused,
                ),
                decoration: InputDecoration(
                  hintText: target.placeholder ?? say('اكتب هنا', 'Type here'),
                ),
              ),
            ),
            if (branch != null && item != null)
              ItemStrip(editor: _editor, branch: branch, item: item),
          ],
        ),
      ),
    );
  }
}
