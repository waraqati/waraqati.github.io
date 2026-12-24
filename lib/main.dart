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
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Cairo',
    ], await rootBundle.loadString('assets/pdf/Cairo-OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'DejaVu Sans',
    ], await rootBundle.loadString('assets/pdf/DejaVu-LICENSE.txt'));
  });
  final prefs = await SharedPreferences.getInstance();
  runApp(WaraqatiRoot(prefs: prefs));
}
