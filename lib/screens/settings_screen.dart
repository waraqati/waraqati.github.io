import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_info.dart';
import '../app/theme.dart';
import '../widgets/centered_body.dart';
import '../widgets/notify.dart';
import 'about_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _share(BuildContext context) async {
    var url = AppInfo.webUrl;
    if (url.isEmpty && kIsWeb) url = Uri.base.removeFragment().toString();
    if (url.isEmpty) {
      notify(context, 'رابط التطبيق غير متوفر في هذه النسخة');
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) notify(context, 'نُسخ رابط التطبيق');
    } on PlatformException {
      if (context.mounted) notify(context, 'تعذّر النسخ. الرابط: $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        children: [
          CenteredBody(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppColors.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      minTileHeight: 64,
                      leading: const Icon(
                        Icons.share_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text('مشاركة التطبيق'),
                      subtitle: const Text(
                        'نسخ الرابط',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      onTap: () => _share(context),
                    ),
                    const Divider(),
                    ListTile(
                      minTileHeight: 64,
                      leading: const Icon(
                        Icons.info_outline,
                        color: AppColors.primary,
                      ),
                      title: const Text('حول التطبيق'),
                      subtitle: const Text(
                        AppInfo.version,
                        style: TextStyle(color: AppColors.muted),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: AppColors.muted,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AboutScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
