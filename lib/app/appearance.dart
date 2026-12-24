import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../styles/ui_style.dart';
import 'app_info.dart';
import 'theme.dart';

/// أسماء القيم هنا تُحفظ على الجهاز، فلا تُغيَّر.
enum ColorMood {
  vivid('ملوّن', 'لكل مادة لونها'),
  calm('هادئ', 'لون واحد تختاره');

  const ColorMood(this.label, this.note);
  final String label;
  final String note;
}

enum Accent {
  green('أخضر', Color(0xFF1F6B57)),
  blue('أزرق', Color(0xFF1F5FA8)),
  violet('بنفسجي', Color(0xFF5544A8)),
  maroon('عنابي', Color(0xFF8E2A4B));

  const Accent(this.label, this.color);
  final String label;
  final Color color;
}

enum Lighting {
  light('فاتح', Icons.light_mode_outlined),
  dark('ليلي', Icons.dark_mode_outlined),
  system('حسب الجهاز', Icons.brightness_auto_outlined);

  const Lighting(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum AppTextSize {
  normal('عادي', 1),
  large('كبير', 1.15),
  huge('كبير جداً', 1.3);

  const AppTextSize(this.label, this.factor);
  final String label;
  final double factor;
}

/// مظهر التطبيق كما اختاره المدرس. لا علاقة له بشكل الورقة المطبوعة.
class Appearance extends ChangeNotifier {
  Appearance(this._prefs) {
    T read<T extends Enum>(List<T> values, String key, T fallback) =>
        values.firstWhere(
          (v) => v.name == _prefs.getString('$_prefix$key'),
          orElse: () => fallback,
        );
    _style = read(UiStyle.values, 'style', UiStyle.focus);
    _mood = read(ColorMood.values, 'mood', ColorMood.vivid);
    _accent = read(Accent.values, 'accent', Accent.green);
    _lighting = read(Lighting.values, 'lighting', Lighting.light);
    _textSize = read(AppTextSize.values, 'text', AppTextSize.normal);
  }

  static const String _prefix = '${AppInfo.storagePrefix}look_';

  final SharedPreferences _prefs;
  late UiStyle _style;
  late ColorMood _mood;
  late Accent _accent;
  late Lighting _lighting;
  late AppTextSize _textSize;

  UiStyle get style => _style;
  ColorMood get mood => _mood;
  Accent get accent => _accent;
  Lighting get lighting => _lighting;
  AppTextSize get textSize => _textSize;

  set style(UiStyle v) => _save('style', v, () => _style = v);
  set mood(ColorMood v) => _save('mood', v, () => _mood = v);
  set accent(Accent v) => _save('accent', v, () => _accent = v);
  set lighting(Lighting v) => _save('lighting', v, () => _lighting = v);
  set textSize(AppTextSize v) => _save('text', v, () => _textSize = v);

  void _save(String key, Enum value, VoidCallback change) {
    change();
    notifyListeners();
    _prefs.setString('$_prefix$key', value.name);
  }

  String get summary => [
    'نمط ${_style.label}',
    if (_mood == ColorMood.vivid) _mood.label else 'هادئ ${_accent.label}',
    _lighting.label,
    'خط ${_textSize.label}',
  ].join('، ');

  AppPalette palette(Brightness system) => AppPalette.of(
    accent: _mood == ColorMood.calm ? _accent.color : null,
    dark: switch (_lighting) {
      Lighting.light => false,
      Lighting.dark => true,
      Lighting.system => system == Brightness.dark,
    },
  );

  /// يُضرب بحجم خط الجهاز، بحد لا تنكسر معه الشاشات. من اختار في جهازه
  /// أكبر من ذلك يبقى له اختياره.
  TextScaler scaler(TextScaler system) {
    if (_textSize == AppTextSize.normal) return system;
    final own = system.scale(16) / 16;
    final wanted = own * _textSize.factor;
    return TextScaler.linear(wanted <= 1.6 ? wanted : (own > 1.6 ? own : 1.6));
  }
}
