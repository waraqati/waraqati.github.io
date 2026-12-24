import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../quran/quran.dart';
import '../quran/quran_ref.dart';
import '../quran/quran_view.dart';
import '../widgets/centered_body.dart';

/// يفتح اختيار الآيات. يعيد موضعها، أو null عند الإلغاء.
Future<String?> pickVerse(BuildContext context, {String? source}) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => Theme(
          data: Theme.of(context),
          child: QuranScreen(
            start: source == null ? null : QuranRef.parse(source),
          ),
        ),
      ),
    );

/// خطوتان: إيجاد الآية (بالنص أو الرقم أو السورة)، ثم تحديد المدرج منها.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key, this.start});

  final QuranRef? start;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  final TextEditingController _query = TextEditingController();
  Quran? _quran = quranOnScreen;
  bool _failed = false;
  Timer? _pause;
  List<Ayah> _found = const [];

  /// سورة مفتوحة للتصفح.
  int? _sura;
  late QuranRef? _ref = widget.start;

  /// اختار أول كلمة، وننتظر آخر كلمة.
  bool _half = false;

  @override
  void initState() {
    super.initState();
    if (_quran == null) unawaited(_load());
  }

  @override
  void dispose() {
    _pause?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final quran = await loadQuranScreen();
      if (mounted) setState(() => _quran = quran);
    } on Object catch (error) {
      debugPrint('quran failed: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _typed(String text) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 250), () {
      final quran = _quran;
      if (!mounted || quran == null) return;
      setState(() {
        _sura = null;
        _found = quran.search(text);
      });
    });
  }

  void _choose(int sura, int aya) => setState(() {
    FocusManager.instance.primaryFocus?.unfocus();
    _half = false;
    _ref = QuranRef(
      sura,
      aya,
      aya,
      numbers: _ref?.numbers ?? true,
      name: _ref?.name ?? false,
    );
  });

  /// زر الرجوع يعود خطوة قبل أن يغلق الشاشة.
  bool get _inside => _ref != null || _sura != null;

  void _back() => setState(() {
    if (_ref != null) {
      _ref = null;
    } else {
      _sura = null;
    }
  });

  @override
  Widget build(BuildContext context) {
    final quran = _quran;
    final ref = _ref;
    final sura = _sura;
    return PopScope(
      canPop: !_inside,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _inside ? BackButton(onPressed: _back) : null,
          title: Text(
            quran == null
                ? 'آية قرآنية'
                : ref != null
                ? quran.title(ref)
                : sura != null
                ? 'سورة ${quran.sura(sura).name}'
                : 'آية قرآنية',
          ),
          actions: [
            if (ref != null && quran != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(ref.source),
                  child: Text(widget.start == null ? 'إدراج' : 'تم'),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: quran == null
              ? Center(
                  child: _failed
                      ? FilledButton(
                          onPressed: _load,
                          child: const Text('تعذّر التحميل، حاول مرة أخرى'),
                        )
                      : const CircularProgressIndicator(),
                )
              : ref != null && quran.contains(ref)
              ? _compose(quran, ref)
              : sura != null
              ? _ayat(quran, [
                  for (var i = 1; i <= quran.sura(sura).count; i++) (sura, i),
                ], key: 'sura$sura')
              : _browse(quran),
        ),
      ),
    );
  }

  Widget _browse(Quran quran) {
    final query = _query.text.trim();
    final suras = quran.surasNamed(query);
    return Column(
      children: [
        CenteredBody(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _typed,
              decoration: InputDecoration(
                hintText: 'كلمة من الآية، أو «البقرة 255»',
                prefixIcon: Icon(Icons.search, color: AppColors.muted),
              ),
            ),
          ),
        ),
        Expanded(
          child: _found.isNotEmpty && query.isNotEmpty
              ? _ayat(quran, _found, key: query, suras: suras)
              : ListView(
                  children: [
                    if (query.isNotEmpty && suras.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          'لا توجد نتيجة. جرّب كلمتين متتاليتين من الآية بلا تشكيل.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ),
                    for (final number in suras)
                      CenteredBody(child: _suraTile(quran, number)),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _suraTile(Quran quran, int number) => ListTile(
    minTileHeight: 56,
    leading: SizedBox(
      width: 36,
      child: Text(
        '$number',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: accentOf(context),
        ),
      ),
    ),
    title: Text('سورة ${quran.sura(number).name}'),
    subtitle: Text(
      'عدد آياتها ${quran.sura(number).count}',
      style: TextStyle(fontSize: 13, color: AppColors.muted),
    ),
    trailing: Icon(Icons.chevron_right, color: AppColors.muted),
    onTap: () => setState(() {
      FocusManager.instance.primaryFocus?.unfocus();
      _sura = number;
    }),
  );

  Widget _ayat(
    Quran quran,
    List<Ayah> list, {
    required String key,
    List<int> suras = const [],
  }) {
    final shown = suras.length <= 3 ? suras : const <int>[];
    return ListView.builder(
      key: PageStorageKey(key),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: shown.length + list.length,
      itemBuilder: (context, i) {
        if (i < shown.length) {
          return CenteredBody(child: _suraTile(quran, shown[i]));
        }
        final (sura, aya) = list[i - shown.length];
        return CenteredBody(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Material(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _choose(sura, aya),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        quran.text(sura, aya),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: quranStyle(21),
                      ),
                      Text(
                        '${quran.sura(sura).name}، الآية $aya',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _compose(Quran quran, QuranRef ref) {
    final count = quran.sura(ref.sura).count;
    void set(QuranRef next) => setState(() {
      _half = false;
      _ref = next;
    });
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        CenteredBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: _words(quran, ref),
              ),
              const SizedBox(height: 8),
              Text(
                _half
                    ? 'اضغط الآن آخر كلمة تريدها'
                    : 'لأخذ جزء من الآية: اضغط أول كلمة ثم آخر كلمة',
                style: TextStyle(
                  fontSize: 14,
                  color: _half ? accentOf(context) : AppColors.muted,
                  fontWeight: _half ? FontWeight.w600 : null,
                ),
              ),
              if (!ref.whole)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () =>
                        set(ref.copy(firstWord: 0, lastWord: () => null)),
                    child: const Text('إرجاع الآية كاملة'),
                  ),
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (ref.from > 1)
                    OutlinedButton(
                      onPressed: () =>
                          set(ref.copy(from: ref.from - 1, firstWord: 0)),
                      child: const Text('+ الآية السابقة'),
                    ),
                  if (ref.to < count)
                    OutlinedButton(
                      onPressed: () =>
                          set(ref.copy(to: ref.to + 1, lastWord: () => null)),
                      child: const Text('+ الآية التالية'),
                    ),
                  if (ref.to > ref.from)
                    TextButton(
                      onPressed: () =>
                          set(ref.copy(to: ref.to - 1, lastWord: () => null)),
                      child: const Text('حذف الأخيرة'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('أرقام الآيات'),
                value: ref.numbers,
                onChanged: (v) => set(ref.copy(numbers: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('اسم السورة بعد الآية'),
                value: ref.name,
                onChanged: (v) => set(ref.copy(name: v)),
              ),
              const SizedBox(height: 8),
              Text(
                'النص من مشروع تنزيل tanzil.net بالرسم العثماني، ولا يمكن تعديل حروفه.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _words(Quran quran, QuranRef ref) {
    final children = <Widget>[];
    for (var aya = ref.from; aya <= ref.to; aya++) {
      final words = quran.words(ref.sura, aya);
      final first = aya == ref.from ? ref.firstWord : 0;
      final last = aya == ref.to ? ref.lastWord ?? words.length : words.length;
      for (var i = 0; i < words.length; i++) {
        final inside = i >= first && i <= last;
        children.add(
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _tapWord(ref, aya, i, words.length),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                words[i],
                style: quranStyle(
                  25,
                  inside
                      ? AppColors.ink
                      : AppColors.muted.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        );
      }
      if (ref.numbers && last >= words.length - 1) {
        children.add(Text('\u06DD${arabicDigits(aya)}', style: quranStyle(25)));
      }
    }
    return Wrap(
      textDirection: TextDirection.rtl,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }

  /// الضغطة الأولى تحدد البداية، والثانية النهاية.
  void _tapWord(QuranRef ref, int aya, int word, int length) => setState(() {
    final after = aya > ref.from || word >= ref.firstWord;
    if (_half && after) {
      _half = false;
      _ref = ref.copy(
        to: aya,
        lastWord: () => word == length - 1 ? null : word,
      );
    } else {
      _half = true;
      _ref = ref.copy(from: aya, firstWord: word, lastWord: () => null);
    }
  });
}
