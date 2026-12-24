/// كل ما يخص هوية التطبيق في مكان واحد.
abstract final class AppInfo {
  static const String name = 'ورقتي';
  static const String tagline = 'صانع أوراق الأسئلة للمدرسين';
  static const String developer = 'Amer hani';
  static const String copyright = '© 2026 Amer hani';

  /// تُمرَّر من CI عبر ‎--dart-define‎.
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'نسخة تجريبية',
  );
  static const String webUrl = String.fromEnvironment('APP_URL');

  /// بادئة مفاتيح التخزين المحلي. لا تُغيَّر بعد النشر وإلا ضاعت بيانات المستخدم.
  static const String storagePrefix = 'waraqati_exams.';
}
