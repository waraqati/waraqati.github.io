import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../images/paper_images.dart';
import 'ui_lang.dart';
import '../state/cloud.dart';
import '../state/home_controller.dart';
import '../state/owner.dart';
import '../state/papers_store.dart';
import '../state/subscriber.dart';
import '../state/templates_store.dart';
import '../styles/focus/focus_home.dart';
import 'app_info.dart';
import 'appearance.dart';
import 'theme.dart';

/// التطبيق مع بياناته المحفوظة.
class WaraqatiRoot extends StatelessWidget {
  const WaraqatiRoot({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<Appearance>(create: (_) => Appearance(prefs)),
      ChangeNotifierProvider<Subscriber>(create: (_) => Subscriber(prefs)),
      ChangeNotifierProvider<Owner>(create: (_) => Owner(prefs)),
      ChangeNotifierProvider<HomeController>(
        create: (_) => HomeController(prefs),
      ),
      ChangeNotifierProvider<PapersStore>(
        create: (_) {
          final store = PapersStore(prefs);
          // ورقة لم تُقرأ قد تكون فيها صور، فلا نحذف شيئاً عندها.
          if (store.unreadable == 0) {
            unawaited(PaperImages.clean(store.imageIds));
          }
          return store;
        },
      ),
      ChangeNotifierProvider<TemplatesStore>(
        create: (_) => TemplatesStore(prefs),
      ),
      ChangeNotifierProvider<Cloud>(
        lazy: false,
        create: (context) => Cloud(prefs, context.read<PapersStore>()),
      ),
    ],
    child: const WaraqatiApp(),
  );
}

class WaraqatiApp extends StatefulWidget {
  const WaraqatiApp({super.key});

  @override
  State<WaraqatiApp> createState() => _WaraqatiAppState();
}

class _WaraqatiAppState extends State<WaraqatiApp> with WidgetsBindingObserver {
  late final Appearance _look = context.read<Appearance>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look.addListener(_apply);
    UiLang.english.addListener(_rebuild);
    AppColors.palette = _palette;
  }

  @override
  void dispose() {
    _look.removeListener(_apply);
    UiLang.english.removeListener(_rebuild);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  AppPalette get _palette => _look.palette(
    WidgetsBinding.instance.platformDispatcher.platformBrightness,
  );

  /// عند العودة نجلب ما عُدّل على جهاز آخر، وعند الخروج نرفع ما بقي.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.hidden) {
      unawaited(context.read<Cloud>().sync());
    }
  }

  @override
  void didChangePlatformBrightness() => _apply();

  /// الألوان تُقرأ مباشرة من [AppColors]، فتبديلها يحتاج إعادة بناء كل
  /// الشاشات المفتوحة. حالتها ونص الحقول يبقيان كما هما.
  void _apply() {
    final next = _palette;
    if (next != AppColors.palette) {
      AppColors.palette = next;
      _rebuild();
    } else {
      setState(() {});
    }
  }

  /// النصوص والألوان تُقرأ مباشرة، فتبديلها يعيد بناء كل الشاشات المفتوحة.
  void _rebuild() {
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // الألوان تتبدل دفعة واحدة، فلا يتأخر جزء منها عن الآخر.
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: _look.scaler(MediaQuery.textScalerOf(context))),
        child: child!,
      ),
      // اللغة العربية تجعل كل الشاشات من اليمين إلى اليسار تلقائياً.
      // والورقة الإنكليزية وحدها تقلبها إلى اليسار ما دامت مفتوحة.
      locale: Locale(UiLang.english.value ? 'en' : 'ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const FocusHome(),
    );
  }
}
