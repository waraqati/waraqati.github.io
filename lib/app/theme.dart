import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// ألوان الواجهة في مظهر واحد.
@immutable
class AppPalette {
  const AppPalette({
    required this.dark,
    required this.calm,
    required this.primary,
    required this.onPrimary,
    required this.background,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.tint,
    required this.bar,
    required this.danger,
  });

  /// [accent] لون المظهر الهادئ، أو null للملوّن.
  factory AppPalette.of({Color? accent, required bool dark}) {
    if (accent == null && !dark) return vivid;
    final base = accent ?? vivid.primary;
    Color over(Color under, double share) => Color.lerp(under, base, share)!;
    if (dark) {
      return AppPalette(
        dark: true,
        calm: accent != null,
        primary: Color.lerp(base, Colors.white, 0.6)!,
        onPrimary: AppColors.deepInk,
        background: over(const Color(0xFF131316), 0.05),
        surface: over(const Color(0xFF1D1D21), 0.07),
        ink: const Color(0xFFEDEBF2),
        muted: const Color(0xFFB4B0C0),
        line: over(const Color(0xFF3A3A40), 0.1),
        tint: over(const Color(0xFF2A2A2F), 0.1),
        bar: over(const Color(0xFF3B3B42), 0.14),
        danger: const Color(0xFFF2B8B5),
      );
    }
    return AppPalette(
      dark: false,
      calm: true,
      primary: base,
      onPrimary: Colors.white,
      background: Colors.white,
      surface: Colors.white,
      ink: AppColors.deepInk,
      muted: vivid.muted,
      line: over(const Color(0xFFE6E6E6), 0.08),
      tint: over(const Color(0xFFF7F7F5), 0.05),
      bar: Color.lerp(base, AppColors.deepInk, 0.6)!,
      danger: vivid.danger,
    );
  }

  /// أخضر الشعار، ورماديات تميل إليه قليلاً.
  static const AppPalette vivid = AppPalette(
    dark: false,
    calm: false,
    primary: Color(0xFF0F5A46),
    onPrimary: Colors.white,
    background: Colors.white,
    surface: Colors.white,
    ink: AppColors.deepInk,
    muted: Color(0xFF55625C),
    line: Color(0xFFDFE6E3),
    tint: Color(0xFFF1F5F3),
    bar: Color(0xFF0D3B2E),
    danger: Color(0xFFB3261E),
  );

  final bool dark;
  final bool calm;
  final Color primary;
  final Color onPrimary;
  final Color background;

  /// البطاقات والنوافذ ولوحة الكتابة.
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color tint;

  /// شريط أدوات الكتابة والتنبيهات. داكن دائماً، والكتابة عليه بيضاء.
  final Color bar;
  final Color danger;

  @override
  bool operator ==(Object other) =>
      other is AppPalette &&
      other.dark == dark &&
      other.calm == calm &&
      other.primary == primary;

  @override
  int get hashCode => Object.hash(dark, calm, primary);
}

/// ألوان المظهر الحالي. `WaraqatiApp` يبدّلها ثم يعيد بناء الشاشات كلها.
abstract final class AppColors {
  /// ثابت في كل المظاهر، لما يُكتب فوق لون فاتح.
  static const Color deepInk = Color(0xFF17211D);

  /// شمس الشعار. للزينة فقط، فالكتابة به على الأبيض لا تُقرأ.
  static const Color gold = Color(0xFFF3B335);

  static AppPalette palette = AppPalette.vivid;

  static Color get primary => palette.primary;
  static Color get onPrimary => palette.onPrimary;
  static Color get background => palette.background;
  static Color get surface => palette.surface;
  static Color get ink => palette.ink;
  static Color get muted => palette.muted;
  static Color get line => palette.line;
  static Color get tint => palette.tint;
  static Color get bar => palette.bar;
  static Color get danger => palette.danger;

  /// لون اختاره المدرس للطباعة، بدرجة مقروءة على الشاشة الداكنة.
  static Color print(int rgb) {
    final color = Color(0xFF000000 | rgb);
    return palette.dark ? Color.lerp(color, Colors.white, 0.5)! : color;
  }

  static SystemUiOverlayStyle get overlay =>
      palette.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
}

final Map<(AppPalette, Color), ThemeData> _themes = {};

/// [accent] لون الأزرار والتحديد، ولون التطبيق إن لم يُذكر.
ThemeData buildAppTheme({Color? accent}) {
  if (_themes.length > 40) _themes.clear();
  final color = accent ?? AppColors.primary;
  return _themes[(AppColors.palette, color)] ??= _buildTheme(color);
}

/// لون الأزرار في هذا المكان: لون المادة داخل ورقتها، ولون التطبيق خارجها.
Color accentOf(BuildContext context) => Theme.of(context).colorScheme.primary;

ThemeData _buildTheme(Color accent) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: AppColors.palette.dark ? Brightness.dark : Brightness.light,
    primary: accent,
    onPrimary: AppColors.onPrimary,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.muted,
    outlineVariant: AppColors.line,
  );
  const buttonSize = Size(64, 48);
  const buttonText = TextStyle(
    fontFamily: 'Alexandria',
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: AppColors.line),
  );

  return ThemeData(
    colorScheme: scheme,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: accent,
      selectionHandleColor: accent,
      selectionColor: accent.withValues(alpha: 0.28),
    ),
    fontFamily: 'Alexandria',
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Alexandria',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    ),
    dividerTheme: DividerThemeData(color: AppColors.line, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        side: BorderSide(color: AppColors.line),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: buttonSize,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        textStyle: buttonText,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: TextStyle(color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.bar,
      contentTextStyle: TextStyle(
        fontFamily: 'Alexandria',
        fontSize: 14,
        color: Colors.white,
      ),
    ),
  );
}
