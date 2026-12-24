import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app/app_info.dart';
import '../app/theme.dart';
import '../state/home_controller.dart';
import '../widgets/centered_body.dart';
import 'settings_screen.dart';

void _notify(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.only(
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: const [
            _Header(),
            SizedBox(height: 28),
            CenteredBody(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: _MyPapers(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  Future<void> _share(BuildContext context) async {
    var url = AppInfo.webUrl;
    if (url.isEmpty && kIsWeb) url = Uri.base.removeFragment().toString();
    if (url.isEmpty) {
      _notify(context, 'رابط التطبيق غير متوفر في هذه النسخة');
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) _notify(context, 'نُسخ رابط التطبيق');
    } on PlatformException {
      if (context.mounted) _notify(context, 'تعذّر النسخ. الرابط: $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: 60,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: CenteredBody(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          AppInfo.name,
                          style: TextStyle(
                            color: AppColors.tint,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'مشاركة التطبيق',
                        color: Colors.white,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => _share(context),
                        icon: const Icon(Icons.share_outlined),
                      ),
                      IconButton(
                        tooltip: 'الإعدادات',
                        color: Colors.white,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ماذا تريد أن تجهّز اليوم؟',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _QuickActions(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    void soon() => _notify(context, 'هذه الميزة قيد البناء');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickCard(
              icon: Icons.note_add_outlined,
              label: 'ورقة فارغة',
              onTap: soon,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _QuickCard(
              icon: Icons.dashboard_customize_outlined,
              label: 'من قالب',
              onTap: soon,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _QuickCard(
              icon: Icons.upload_file_outlined,
              label: 'استيراد ملف',
              onTap: soon,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: AppColors.primary.withValues(alpha: 0.25),
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.tint,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyPapers extends StatelessWidget {
  const _MyPapers();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'أوراقي',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            PopupMenuButton<PaperSort>(
              tooltip: 'ترتيب الأوراق',
              initialValue: controller.sort,
              onSelected: controller.setSort,
              itemBuilder: (_) => [
                for (final sort in PaperSort.values)
                  PopupMenuItem<PaperSort>(
                    value: sort,
                    child: Text(sort.label),
                  ),
              ],
              child: SizedBox(
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.sort, size: 20, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(
                      controller.sort.label,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const TextField(
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'ابحث في أوراقي',
            prefixIcon: Icon(Icons.search, color: AppColors.muted),
          ),
        ),
        const SizedBox(height: 16),
        const _EmptyPapers(),
      ],
    );
  }
}

class _EmptyPapers extends StatelessWidget {
  const _EmptyPapers();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: const Column(
        children: [
          Icon(Icons.description_outlined, size: 44, color: AppColors.primary),
          SizedBox(height: 12),
          Text(
            'لا توجد أوراق بعد',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'ابدأ بورقة فارغة، وستجدها محفوظة هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.7),
          ),
        ],
      ),
    );
  }
}
