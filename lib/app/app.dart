import 'package:material_ui/material_ui.dart';

import '../screens/home_screen.dart';
import 'app_info.dart';
import 'theme.dart';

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
      home: const HomeScreen(),
    );
  }
}
