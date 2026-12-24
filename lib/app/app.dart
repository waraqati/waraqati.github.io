import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/home_controller.dart';
import '../state/papers_store.dart';
import '../styles/ui_style.dart';
import 'app_info.dart';
import 'theme.dart';

/// التطبيق مع بياناته المحفوظة.
class WaraqatiRoot extends StatelessWidget {
  const WaraqatiRoot({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<HomeController>(
        create: (_) => HomeController(prefs),
      ),
      ChangeNotifierProvider<PapersStore>(create: (_) => PapersStore(prefs)),
    ],
    child: const WaraqatiApp(),
  );
}

class WaraqatiApp extends StatelessWidget {
  const WaraqatiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // اللغة العربية تجعل كل الشاشات من اليمين إلى اليسار تلقائياً.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: UiStyle.focus.home,
    );
  }
}
