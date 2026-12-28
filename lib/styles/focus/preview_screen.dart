import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../models/arabic_text.dart';
import '../../models/exam.dart';
import '../../models/exam_labels.dart';
import '../../pdf/paper_pdf.dart';
import '../../pdf/pdf_fonts.dart';
import '../../screens/email_sheet.dart';
import '../../state/gmail_door.dart'
    if (dart.library.js_interop) '../../state/gmail_door_web.dart';
import '../../state/paper_editor.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/notify.dart';
import 'paper_settings_screen.dart';
import 'subject_look.dart';

/// معاينة الورقة كما ستُطبع، مع الطباعة والمشاركة.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key, required this.editor});

  final PaperEditor editor;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  static const double _dpi = 144;

  PaperPdf? _pdf;
  List<ui.Image> _pages = const [];
  bool _failed = false;
  bool _imagesFailed = false;
  bool _busy = false;
  int _generation = 0;

  ExamDraft get _paper => widget.editor.paper;

  @override
  void initState() {
    super.initState();
    unawaited(_build());
  }

  @override
  void dispose() {
    for (final page in _pages) {
      page.dispose();
    }
    super.dispose();
  }

  Future<void> _build() async {
    // تغيير الإعداد أثناء التجهيز يُلغي النتيجة القديمة.
    final generation = ++_generation;
    bool stale() => !mounted || generation != _generation;
    setState(() => _failed = false);
    final PaperPdf pdf;
    try {
      pdf = await buildPaperPdf(_paper, await PdfFontFiles.forPaper(_paper));
    } on Object catch (error, stack) {
      debugPrint('pdf failed: $error\n$stack');
      if (!stale()) setState(() => _failed = true);
      return;
    }
    if (stale()) return;
    setState(() => _pdf = pdf);

    final images = <ui.Image>[];
    var failed = false;
    try {
      // بعض الأجهزة لا ترد إطلاقاً، فالمهلة تمنع انتظاراً بلا نهاية.
      final raster = Printing.raster(
        pdf.bytes,
        dpi: _dpi,
      ).timeout(const Duration(seconds: 20));
      await for (final page in raster) {
        images.add(await page.toImage());
        if (stale()) break;
      }
    } on Object catch (error) {
      debugPrint('preview failed: $error');
      failed = true;
    }
    if (stale()) {
      for (final image in images) {
        image.dispose();
      }
      return;
    }
    final old = _pages;
    setState(() {
      _pages = images;
      _imagesFailed = failed || images.isEmpty;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final image in old) {
        image.dispose();
      }
    });
  }

  void _change(VoidCallback change) {
    widget.editor.edit(change);
    unawaited(_build());
  }

  Future<void> _openStyle() async {
    final before = jsonEncode(_paper.toJson()..remove('updatedAt'));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListenableBuilder(
          listenable: widget.editor,
          builder: (_, _) => SubjectTheme(
            subject: widget.editor.paper.subject,
            child: PaperSettingsScreen(
              editor: widget.editor,
              open: PaperSection.font,
            ),
          ),
        ),
      ),
    );
    if (mounted && jsonEncode(_paper.toJson()..remove('updatedAt')) != before) {
      unawaited(_build());
    }
  }

  String get _fileName {
    // الرمز في اسم الملف، كي لا يستبدل نموذج نموذجاً عند التنزيل.
    final form = _paper.form.isEmpty ? '' : ' - ${_paper.form}';
    final name = '${_paper.displayTitle}$form'
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return name.isEmpty ? say('ورقة', 'Paper') : name;
  }

  Future<void> _run(Future<Object?> Function(Uint8List bytes) action) async {
    final pdf = _pdf;
    if (pdf == null || _busy) return;
    // الطباعة والتنزيل للمشتركين: يُطلب الإيميل مرة، ثم تكمل العملية نفسها.
    if (!await ensureEmail(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      await action(pdf.bytes);
    } on Object catch (error) {
      debugPrint('output failed: $error');
      if (mounted) {
        notify(
          context,
          say(
            'تعذّر إكمال العملية على هذا الجهاز',
            'This could not be completed on this device',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gmail(Uint8List bytes) async {
    final result = await sendByGmail(
      bytes: bytes,
      fileName: '$_fileName.pdf',
      subject: _fileName,
      body: say(
        'السلام عليكم، مرفق نسخة من: $_fileName',
        'Hello, please find attached: $_fileName',
      ),
    );
    if (result == GmailResult.attachYourself && mounted) {
      notify(
        context,
        say(
          'نُزّل الملف وفُتح Gmail. أرفق الملف من التنزيلات ثم أرسل',
          'The file is downloaded and Gmail is open. Attach it, then send',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(say('المعاينة', 'Preview'))),
    backgroundColor: AppColors.tint,
    body: Column(
      children: [
        Expanded(child: _preview()),
        Material(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: SafeArea(top: false, child: _controls()),
        ),
      ],
    ),
  );

  Widget _preview() {
    if (_failed) {
      return _Message(
        text: say('تعذّر تجهيز الورقة.', 'The paper could not be prepared.'),
        action: say('حاول مرة أخرى', 'Try again'),
        onAction: _build,
      );
    }
    if (_imagesFailed && _pages.isEmpty) {
      return _Message(
        text: say(
          'تعذّر عرض الصورة على هذا الجهاز، لكن الورقة جاهزة للطباعة.',
          'No preview on this device, but the paper is ready to print.',
        ),
      );
    }
    if (_pages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return InteractiveViewer(
      maxScale: 5,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < _pages.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: CenteredBody(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x291C1830),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: AspectRatio(
                    aspectRatio: _pages[i].width / _pages[i].height,
                    child: RawImage(
                      image: _pages[i],
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// سطر يشرح النتيجة الفعلية للمدرس.
  String get _summary {
    final pdf = _pdf;
    if (pdf == null) return say('جارٍ تجهيز الورقة…', 'Preparing the paper…');
    final used = formatNumber(pdf.fontSize);
    if (UiLang.english.value) {
      final pages = pdf.pages == 1 ? 'One page' : '${pdf.pages} pages';
      if (pdf.fontSize < _paper.fontSize) {
        return '$pages, font reduced to $used';
      }
      if (_paper.onePage && pdf.pages > 1) {
        return '$pages. It does not fit one page even at size '
            '${formatNumber(_paper.style.minFontSize)}';
      }
      return '$pages at size $used';
    }
    final pages = switch (pdf.pages) {
      1 => say('صفحة واحدة', 'One page'),
      2 => 'صفحتان',
      <= 10 => '${pdf.pages} صفحات',
      _ => '${pdf.pages} صفحة',
    };
    if (pdf.fontSize < _paper.fontSize) {
      return '$pages، وصُغّر الخط إلى $used';
    }
    if (_paper.onePage && pdf.pages > 1) {
      return '$pages. لا تتسع في صفحة واحدة حتى بخط '
          '${formatNumber(_paper.style.minFontSize)}';
    }
    return '$pages بخط $used';
  }

  Widget _controls() {
    final blank = _paper.questions.where((q) => q.isBlank).length;
    final missing = _pdf?.missing ?? const <String>{};
    final ready = _pdf != null && !_busy;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: CenteredBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _summary,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (blank > 0)
              Text(
                say(
                  'لن يُطبع الفارغ: ${questionsCount(blank)}',
                  'Empty questions will not print: $blank',
                ),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.7,
                  color: AppColors.muted,
                ),
              ),
            if ((_pdf?.lostImages ?? 0) > 0)
              Text(
                say(
                  'في الورقة صور غير موجودة على هذا الجهاز، ولن تُطبع.',
                  'Some images are not on this device and will not print.',
                ),
                style: TextStyle(fontSize: 13, color: AppColors.danger),
              ),
            if (missing.isNotEmpty)
              Text(
                '${say('رموز لا يدعمها خط الطباعة', 'Symbols the font lacks')}: ${missing.take(8).join(' ')}',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.7,
                  color: AppColors.danger,
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                say('صفحة واحدة', 'One page'),
                style: TextStyle(fontSize: 16),
              ),
              subtitle: Text(
                '${say('يصغّر الخط حتى تتسع الورقة، ولا ينزل عن', 'Shrinks the font to fit, not below')} '
                '${formatNumber(_paper.style.minFontSize)}',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              value: _paper.onePage,
              onChanged: (v) => _change(() => _paper.onePage = v),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    say('حجم الخط', 'Font size'),
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                _SizeButton(
                  icon: Icons.remove,
                  tip: say('تصغير الخط', 'Smaller font'),
                  onTap: _paper.fontSize > ExamDraft.minFontSize
                      ? () => _change(() => _paper.fontSize -= 1)
                      : null,
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    formatNumber(_paper.fontSize),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _SizeButton(
                  icon: Icons.add,
                  tip: say('تكبير الخط', 'Larger font'),
                  onTap: _paper.fontSize < ExamDraft.maxFontSize
                      ? () => _change(() => _paper.fontSize += 1)
                      : null,
                ),
              ],
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 52,
              title: Text(say('إعدادات الورقة', 'Paper settings')),
              subtitle: Text(
                printStyleSummary(_paper.style),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              trailing: Icon(Icons.chevron_right, color: AppColors.muted),
              onTap: _openStyle,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _OutputButton(
                    icon: Icons.print_outlined,
                    label: say('طباعة', 'Print'),
                    main: true,
                    onTap: ready
                        ? () => _run(
                            (bytes) => Printing.layoutPdf(
                              name: _fileName,
                              format: PdfPageFormat.a4,
                              dynamicLayout: false,
                              onLayout: (_) => bytes,
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _OutputButton(
                    icon: kIsWeb
                        ? Icons.download_outlined
                        : Icons.share_outlined,
                    label: kIsWeb
                        ? say('تنزيل PDF', 'Download PDF')
                        : say('مشاركة PDF', 'Share PDF'),
                    onTap: ready
                        ? () => _run(
                            (bytes) => Printing.sharePdf(
                              bytes: bytes,
                              filename: '$_fileName.pdf',
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _OutputButton(
                    icon: Icons.mail_outline,
                    label: say('Gmail للطالب', 'Gmail to student'),
                    onTap: ready ? () => _run(_gmail) : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// زر إخراج: رمز فوق اسمه، لتتسع الثلاثة في صف واحد.
class _OutputButton extends StatelessWidget {
  const _OutputButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.main = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: const TextStyle(fontSize: 14, height: 1.3)),
        ),
      ],
    );
    const padding = EdgeInsets.symmetric(horizontal: 6, vertical: 8);
    const size = Size(48, 62);
    return main
        ? FilledButton(
            style: FilledButton.styleFrom(
              padding: padding,
              minimumSize: size,
              visualDensity: VisualDensity.standard,
            ),
            onPressed: onTap,
            child: child,
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: padding,
              minimumSize: size,
              visualDensity: VisualDensity.standard,
            ),
            onPressed: onTap,
            child: child,
          );
  }
}

class _SizeButton extends StatelessWidget {
  const _SizeButton({required this.icon, required this.tip, this.onTap});

  final IconData icon;
  final String tip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tip,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    onPressed: onTap,
    icon: Icon(icon),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}
