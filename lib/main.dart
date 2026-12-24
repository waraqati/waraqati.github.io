import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'state/home_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/Alexandria-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Alexandria'], text);
  });
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider<HomeController>(
      create: (_) => HomeController(prefs),
      child: const WaraqatiApp(),
    ),
  );
}
