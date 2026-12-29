import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:provider/provider.dart';

import '../app/app_info.dart';
import '../app/appearance.dart';
import '../app/theme.dart';
import '../widgets/centered_body.dart';
import '../widgets/notify.dart';
import '../state/cloud.dart';
import '../state/owner.dart';
import '../state/subscriber.dart';
import '../state/android_app.dart';
import 'about_screen.dart';
import 'android_sheet.dart';
import 'appearance_screen.dart';
import 'cloud_sheet.dart';
import 'email_sheet.dart';
import 'support_sheet.dart';
import 'owner_screen.dart';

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
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: AppColors.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (context.watch<Owner>().signedIn) ...[
                      ListTile(
                        minTileHeight: 64,
                        leading: Icon(
                          Icons.group_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text('المشتركون'),
                        subtitle: Text(
                          'تظهر لك وحدك',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: AppColors.muted,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const OwnerScreen(),
                          ),
                        ),
                      ),
                      const Divider(),
                    ],
                    if (cloudAvailable) ...[
                      ListTile(
                        minTileHeight: 64,
                        leading: Icon(
                          Icons.cloud_outlined,
                          color: AppColors.primary,
                        ),
                        title: const Text('حفظ أوراقي في حسابي'),
                        subtitle: Text(
                          context.watch<Cloud>().signedIn
                              ? context.watch<Cloud>().summary
                              : 'بحساب Google، وتجدها على أي جهاز',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: AppColors.muted,
                        ),
                        onTap: () => showCloudSheet(context),
                      ),
                      const Divider(),
                    ],
                    ListTile(
                      minTileHeight: 64,
                      leading: Icon(
                        Icons.palette_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text('مظهر التطبيق'),
                      subtitle: Text(
                        context.watch<Appearance>().summary,
                        style: TextStyle(color: AppColors.muted),
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: AppColors.muted,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AppearanceScreen(),
                        ),
                      ),
                    ),
                    const Divider(),
                    // مع دخول Google يكفي سطر الحساب في الأعلى.
                    if (!cloudAvailable) ...[
                      ListTile(
                        minTileHeight: 64,
                        leading: Icon(
                          Icons.alternate_email,
                          color: AppColors.primary,
                        ),
                        title: const Text('إيميلك'),
                        subtitle: Text(
                          context.watch<Subscriber>().known
                              ? context.watch<Subscriber>().email
                              : 'يُطلب عند أول طباعة أو تنزيل',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        onTap: () => askEmail(context, action: 'حفظ'),
                      ),
                      const Divider(),
                    ],
                    ListTile(
                      minTileHeight: 64,
                      leading: Icon(
                        Icons.support_agent,
                        color: AppColors.primary,
                      ),
                      title: const Text('التواصل مع الدعم'),
                      subtitle: Text(
                        'واتساب أو اتصال أو إيميل',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      onTap: () => showSupportSheet(context),
                    ),
                    const Divider(),
                    if (AndroidApp.offered) ...[
                      ListTile(
                        minTileHeight: 64,
                        leading: Icon(Icons.android, color: AppColors.primary),
                        title: const Text('تنزيل تطبيق أندرويد'),
                        subtitle: Text(
                          'مرة واحدة، ثم يتحدث وحده',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        onTap: () => showAndroidSheet(context),
                      ),
                      const Divider(),
                    ],
                    ListTile(
                      minTileHeight: 64,
                      leading: Icon(
                        Icons.share_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text('مشاركة التطبيق'),
                      subtitle: Text(
                        'نسخ الرابط',
                        style: TextStyle(color: AppColors.muted),
                      ),
                      onTap: () => _share(context),
                    ),
                    const Divider(),
                    ListTile(
                      minTileHeight: 64,
                      leading: Icon(
                        Icons.info_outline,
                        color: AppColors.primary,
                      ),
                      title: const Text('حول التطبيق'),
                      subtitle: Text(
                        AppInfo.version,
                        style: TextStyle(color: AppColors.muted),
                      ),
                      trailing: Icon(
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
