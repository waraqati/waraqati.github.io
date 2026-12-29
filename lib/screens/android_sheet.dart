import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import '../app/theme.dart';
import '../state/android_app.dart';

Future<void> showAndroidSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => const _AndroidSheet(),
    );

class _AndroidSheet extends StatefulWidget {
  const _AndroidSheet();

  @override
  State<_AndroidSheet> createState() => _AndroidSheetState();
}

class _AndroidSheetState extends State<_AndroidSheet> {
  String _news = '';

  void _download() {
    AndroidApp.start();
    setState(() => _news = 'بدأ التنزيل. تجد الملف في التنزيلات.');
  }

  Future<void> _copy() async {
    var news = 'نُسخ رابط التنزيل. أرسله لأي مدرس.';
    try {
      await Clipboard.setData(ClipboardData(text: AndroidApp.link));
    } on Object {
      news = 'تعذّر النسخ. الرابط: ${AndroidApp.link}';
    }
    if (mounted) setState(() => _news = news);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'تطبيق ورقتي لأندرويد',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'تثبّته مرة واحدة، وكل تحديث يصل إليه وحده. الحجم 4 ميغابايت.',
          style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.muted),
        ),
        const SizedBox(height: 12),
        for (final (i, step) in const [
          'اضغط تنزيل، ثم افتح الملف بعد اكتماله.',
          'إذا طلب الهاتف الإذن، اسمح للمتصفح بتثبيت التطبيقات.',
          'عندك نسخة أقدم؟ احفظ أوراقك فيها بحساب Google، ثم ثبّته فوقها ولا تحذفها.',
        ].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}.',
                  style: TextStyle(
                    height: 1.7,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(step, style: const TextStyle(height: 1.7)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: _download,
          icon: const Icon(Icons.download),
          label: const Text('تنزيل'),
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: _copy,
          icon: const Icon(Icons.copy_outlined),
          label: const Text('نسخ رابط التنزيل'),
        ),
        if (_news.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _news,
                textAlign: TextAlign.center,
                style: TextStyle(
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// سطر في الرئيسية لمن فتح الموقع من متصفح أندرويد. يُغلق مرة واحدة.
class AndroidInvite extends StatefulWidget {
  const AndroidInvite({super.key});

  @override
  State<AndroidInvite> createState() => _AndroidInviteState();
}

class _AndroidInviteState extends State<AndroidInvite> {
  static const String _key = '${AppInfo.storagePrefix}android.hint';

  // يبقى مخفياً حتى نعرف أن المدرس لم يغلقه سابقاً.
  bool _show = false;

  @override
  void initState() {
    super.initState();
    if (!AndroidApp.forThisPhone) return;
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        if (mounted && prefs.getBool(_key) != true) {
          setState(() => _show = true);
        }
      }),
    );
  }

  Future<void> _hide() async {
    setState(() => _show = false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showAndroidSheet(context),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 6),
            child: Row(
              children: [
                Icon(Icons.android, color: AppColors.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'نزّل تطبيق ورقتي على هاتفك',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'إخفاء دعوة التطبيق',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: _hide,
                  icon: Icon(Icons.close, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
