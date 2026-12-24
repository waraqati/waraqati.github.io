import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/palm_mark.dart';
import '../app/app_info.dart';
import '../app/theme.dart';
import '../state/owner.dart';
import 'owner_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حول التطبيق')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),
          const Center(child: PalmLogo()),
          const SizedBox(height: 16),
          const Text(
            AppInfo.name,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
          Text(
            AppInfo.tagline,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          Text(
            AppInfo.version,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 28),
          Text(
            'المطوّر',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const Text(
            AppInfo.developer,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            AppInfo.copyright,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 28),
          Center(
            child: OutlinedButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: AppInfo.name,
                applicationVersion: AppInfo.version,
                applicationLegalese: AppInfo.copyright,
              ),
              child: const Text('تراخيص البرمجيات'),
            ),
          ),
          if (!context.watch<Owner>().signedIn)
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const OwnerScreen()),
                ),
                child: const Text('دخول المالك'),
              ),
            ),
        ],
      ),
    );
  }
}
