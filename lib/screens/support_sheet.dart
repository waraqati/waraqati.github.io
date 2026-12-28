import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_info.dart';
import '../app/theme.dart';

/// طرق التواصل مع صاحب التطبيق.
abstract final class Support {
  static const String phone = '07717000138';
  static const String email = 'amer.hani86@gmail.com';

  static const String _hello = 'السلام عليكم، عندي ملاحظة على تطبيق ورقتي: ';

  static final Uri whatsapp = Uri.https('wa.me', '/9647717000138', {
    'text': _hello,
  });
  static final Uri call = Uri(scheme: 'tel', path: '+9647717000138');

  /// رقم الإصدار في الموضوع يختصر السؤال عنه.
  static final Uri mail = Uri.parse(
    'mailto:$email?subject='
    '${Uri.encodeComponent('ورقتي ${AppInfo.version}')}'
    '&body=${Uri.encodeComponent(_hello)}',
  );
}

/// يُستبدل في الاختبارات.
@visibleForTesting
Future<bool> Function(Uri uri) openLink = (uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

Future<void> showSupportSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => const _SupportSheet(),
    );

class _SupportSheet extends StatefulWidget {
  const _SupportSheet();

  @override
  State<_SupportSheet> createState() => _SupportSheetState();
}

class _SupportSheetState extends State<_SupportSheet> {
  /// تحت الأزرار، فالإشعار أسفل الشاشة تغطيه النافذة.
  String _news = '';

  Future<void> _open(Uri uri, String value) async {
    var opened = false;
    try {
      opened = await openLink(uri);
    } on Object catch (error) {
      debugPrint('link failed: $error');
    }
    if (!opened) await _copy(value, 'لم يُفتح التطبيق. نُسخ: $value');
  }

  Future<void> _copy(String value, String news) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
    } on Object catch (error) {
      debugPrint('copy failed: $error');
      news = 'تعذّر النسخ. اكتبه يدوياً: $value';
    }
    if (!mounted) return;
    setState(() => _news = news);
  }

  Widget _row(IconData icon, String title, String value, Uri uri) => ListTile(
    contentPadding: EdgeInsets.zero,
    minTileHeight: 64,
    leading: Icon(icon, color: AppColors.primary),
    title: Text(title),
    subtitle: Text(
      value,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      style: TextStyle(color: AppColors.muted),
    ),
    trailing: IconButton(
      tooltip: 'نسخ',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () => _copy(value, 'نُسخ: $value'),
      icon: Icon(Icons.copy_outlined, color: AppColors.muted),
    ),
    onTap: () => _open(uri, value),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'التواصل مع الدعم',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'لأي سؤال أو مشكلة أو اقتراح. صورة الشاشة تساعد على حل المشكلة أسرع.',
          style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        _row(Icons.chat_outlined, 'واتساب', Support.phone, Support.whatsapp),
        _row(Icons.call_outlined, 'اتصال', Support.phone, Support.call),
        _row(Icons.mail_outline, 'إيميل', Support.email, Support.mail),
        if (_news.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _news,
                style: TextStyle(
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
