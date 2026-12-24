import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/Alexandria-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Alexandria'], text);
  });
  final prefs = await SharedPreferences.getInstance();
  runApp(WaraqatiRoot(prefs: prefs));
}
