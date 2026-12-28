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
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Amiri', 'Amiri'),
      ('Noto Naskh Arabic', 'NotoNaskh'),
      ('Tajawal', 'Tajawal'),
      ('Tinos, Arimo', 'Arimo-Tinos'),
      ('Almarai', 'Almarai'),
      ('Scheherazade New', 'Scheherazade'),
      ('Reem Kufi', 'Kufi'),
      ('Aref Ruqaa', 'Ruqaa'),
    ]) {
      final text = await rootBundle.loadString('assets/pdf/$file-OFL.txt');
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'STIX Two Math',
    ], await rootBundle.loadString('assets/math/OFL.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Amiri Quran',
    ], await rootBundle.loadString('assets/quran/AmiriQuran-OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Tanzil Quran Text (tanzil.net)',
    ], await rootBundle.loadString('assets/quran/Tanzil-LICENSE.txt'));
    yield const LicenseEntryWithLineBreaks(
      ['quran-text search index (quran.ws)'],
      'Imlaei search text from the quran-text dataset, @quran.ws/text.\n\n'
      'Creative Commons Attribution 4.0 International.\n'
      'https://creativecommons.org/licenses/by/4.0/',
    );
  });
  final prefs = await SharedPreferences.getInstance();
  runApp(WaraqatiRoot(prefs: prefs));
}
