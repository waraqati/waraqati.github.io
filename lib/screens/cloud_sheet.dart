import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import '../app/theme.dart';
import '../app/ui_lang.dart';
import '../state/cloud.dart';
import '../state/google_door.dart'
    if (dart.library.js_interop) '../state/google_door_web.dart';
import '../state/subscriber.dart';
import '../widgets/notify.dart';

/// يُستبدل في الاختبارات.
@visibleForTesting
bool? googleDoorForTest;

bool get cloudAvailable => googleDoorForTest ?? googleDoorOpens;

/// ضغطة واحدة: تفتح نافذة Google، ويؤخذ الإيميل منها فلا يكتبه المدرس.
/// null عند النجاح، وإلا سبب الفشل. الفارغ يعني أن المدرس أغلقها.
Future<String?> enterCloud(BuildContext context) async {
  final cloud = context.read<Cloud>();
  final subscriber = context.read<Subscriber>();
  try {
    await cloud.signIn();
  } on CloudProblem catch (problem) {
    return problem.message;
  }
  if (cloud.email.isNotEmpty) unawaited(subscriber.save(cloud.email));
  return null;
}

String get cloudNote => say(
  'تُحفظ أوراقك باسم حسابك في قاعدة بيانات التطبيق، ولا يفتحها مستخدم غيرك. '
      'صاحب التطبيق يدير القاعدة. لا نرى كلمة سرك ولا رسائلك.',
  'Papers are saved under your account in the app database. No other user can open them. '
      'The app owner manages the database. We never see your password or messages.',
);

class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key, this.onDone, this.onTrouble});

  final VoidCallback? onDone;

  /// تعذّر الدخول لسبب ليس بيد المدرس.
  final VoidCallback? onTrouble;

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool _busy = false;
  String _problem = '';

  @override
  void initState() {
    super.initState();
    // قبل الضغط: المتصفح يمنع نافذة لا تفتح مع الضغطة مباشرة.
    unawaited(
      prepareGoogleDoor().catchError((Object error) {
        debugPrint('google door not ready: $error');
      }),
    );
  }

  Future<void> _enter() async {
    setState(() {
      _busy = true;
      _problem = '';
    });
    final problem = await enterCloud(context);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem ?? '';
    });
    if (problem == null) {
      widget.onDone?.call();
    } else if (problem.isNotEmpty) {
      widget.onTrouble?.call();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.icon(
        onPressed: _busy ? null : _enter,
        icon: const Icon(Icons.account_circle_outlined),
        label: Text(
          _busy
              ? say('اختر حسابك في نافذة Google', 'Choose your account')
              : say('المتابعة بحساب Google', 'Continue with Google'),
        ),
      ),
      // تحت الزر، فالإشعار أسفل الشاشة تغطيه النافذة.
      if (_problem.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _problem,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.danger,
              ),
            ),
          ),
        ),
    ],
  );
}

/// دعوة قصيرة تحت «أوراقي»، تُغلق مرة واحدة ولا تعود.
class CloudInvite extends StatefulWidget {
  const CloudInvite({super.key});

  @override
  State<CloudInvite> createState() => _CloudInviteState();
}

class _CloudInviteState extends State<CloudInvite> {
  static const String _key = '${AppInfo.storagePrefix}cloud.hint';

  // تبقى مخفية حتى نعرف أن المدرس لم يغلقها سابقاً.
  bool _show = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        if (mounted && prefs.getBool(_key) != true) {
          setState(() => _show = true);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_show || !cloudAvailable || context.watch<Cloud>().signedIn) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 6, 14),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'احفظ أوراقك في حسابك، وتجدها على أي جهاز',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
              ),
              IconButton(
                tooltip: 'إخفاء',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () async {
                  setState(() => _show = false);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool(_key, true);
                },
                icon: Icon(Icons.close, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: GoogleButton(
              onDone: () => notify(context, 'تم. أوراقك تُحفظ في حسابك'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'تُخزَّن في قاعدة بيانات التطبيق باسم حسابك',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// الحساب: الدخول، أو حالة الحفظ والخروج والحذف.
Future<void> showCloudSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  backgroundColor: AppColors.surface,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => const _CloudSheet(),
);

class _CloudSheet extends StatefulWidget {
  const _CloudSheet();

  @override
  State<_CloudSheet> createState() => _CloudSheetState();
}

class _CloudSheetState extends State<_CloudSheet> {
  bool _busy = false;

  Future<void> _leave(Cloud cloud) async {
    final waiting = cloud.waiting > 0;
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('الخروج من الحساب'),
        content: Text(
          waiting
              ? 'بعض الأوراق لم تصل إلى حسابك بعد، وتبقى على هذا الجهاز.'
              : 'أوراقك محفوظة في حسابك. هل تبقى على هذا الجهاز أيضاً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('احذفها من الجهاز'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('أبقِها'),
          ),
        ],
      ),
    );
    if (remove == null) return;
    await _work(() => cloud.signOut(removeHere: remove));
  }

  Future<void> _erase(Cloud cloud) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف أوراقي من الحساب؟'),
        content: const Text(
          'تُحذف كل الأوراق والصور المحفوظة في حسابك نهائياً، ثم تخرج منه. '
          'الأوراق الموجودة على هذا الجهاز تبقى.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (sure == true) await _work(cloud.erase);
  }

  Future<void> _work(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
      if (mounted) Navigator.of(context).pop();
    } on CloudProblem catch (problem) {
      if (mounted) {
        setState(() => _busy = false);
        notify(context, problem.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<Cloud>();
    final expired = cloud.state == CloudState.expired;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'حفظ أوراقي في حسابي',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (cloud.signedIn) ...[
            Text(
              cloud.email,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              cloud.summary,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            cloudNote,
            style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          if (!cloud.signedIn || expired) const GoogleButton(),
          if (cloud.signedIn) ...[
            if (!expired && cloud.waiting > 0)
              FilledButton(
                onPressed: _busy || cloud.state == CloudState.working
                    ? null
                    : cloud.sync,
                child: const Text('احفظ الآن'),
              ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : () => _leave(cloud),
              child: const Text('الخروج من الحساب'),
            ),
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: _busy ? null : () => _erase(cloud),
              child: const Text('حذف أوراقي من الحساب'),
            ),
          ],
        ],
      ),
    );
  }
}
