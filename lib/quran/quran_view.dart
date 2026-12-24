import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../widgets/print_fonts.dart';
import 'quran.dart';
import 'quran_ref.dart';

/// خط المصحف على الشاشة، يُحمّل مع نصه.
const String quranFamily = 'WaraqatiQuran';

Future<Quran>? _screen;
bool _fontReady = false;

/// النص والخط معاً في الذاكرة، فيُعرضان بلا انتظار.
Quran? get quranOnScreen => _fontReady ? Quran.ready : null;

Future<Quran> loadQuranScreen() => _screen ??= () async {
  try {
    final quran = await Quran.load();
    final font = FontLoader(quranFamily)
      ..addFont(rootBundle.load('assets/quran/AmiriQuran.ttf'));
    await font.load();
    _fontReady = true;
    return quran;
  } on Object {
    _screen = null;
    rethrow;
  }
}();

TextStyle quranStyle(double size, [Color? color]) => TextStyle(
  fontFamily: quranFamily,
  fontFamilyFallback: PrintFonts.fallback,
  fontSize: size,
  height: 2,
  fontWeight: FontWeight.w400,
  color: color ?? AppColors.ink,
);

/// آية داخل حقل الكتابة أو نص السؤال.
class QuranView extends StatefulWidget {
  const QuranView(
    this.ref, {
    super.key,
    this.size = 18,
    this.color,
    this.short = false,
  });

  /// سطر واحد داخل حقل الكتابة: أول الآية واسم سورتها.
  final bool short;

  final QuranRef ref;
  final double size;
  final Color? color;

  @override
  State<QuranView> createState() => _QuranViewState();
}

class _QuranViewState extends State<QuranView> {
  @override
  void initState() {
    super.initState();
    if (quranOnScreen == null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await loadQuranScreen();
      if (mounted) setState(() {});
    } on Object catch (error) {
      debugPrint('quran failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final quran = quranOnScreen;
    final ref = widget.ref;
    if (quran == null) {
      return Text(
        '﴿ … ﴾',
        style: TextStyle(fontSize: widget.size, color: widget.color),
      );
    }
    if (widget.short) {
      final pieces = quran.pieces(ref);
      final all = pieces.length <= 5;
      final words = all ? pieces : pieces.take(3);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.muted.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text:
                    '${words.map((p) => p.join(' ')).join(' ')}'
                    '${all ? '' : ' … ﴾'}',
                style: quranStyle(widget.size * 1.05, widget.color),
              ),
              TextSpan(
                text: ' ${quran.title(ref)}',
                style: TextStyle(
                  fontFamily: 'Alexandria',
                  fontSize: widget.size * 0.72,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
          textDirection: TextDirection.rtl,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: quran.shown(ref)),
          if (ref.name)
            TextSpan(
              text: ' [${quran.title(ref)}]',
              style: TextStyle(
                fontFamily: 'Alexandria',
                fontSize: widget.size * 0.75,
              ),
            ),
        ],
      ),
      textDirection: TextDirection.rtl,
      style: quranStyle(widget.size * 1.12, widget.color),
    );
  }
}
