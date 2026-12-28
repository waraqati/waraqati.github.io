import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app/ui_lang.dart';
import '../app/theme.dart';
import '../state/cloud.dart';
import '../state/subscriber.dart';
import 'cloud_sheet.dart';

/// قناة نافذة الحسابات في أندرويد. النظام يعرضها، والتطبيق لا يرى إلا
/// الحساب الذي يختاره المدرس، بلا أي صلاحية.
const MethodChannel _accounts = MethodChannel('waraqati/accounts');

/// يكمل فوراً إن كان المدرس داخلاً بحسابه، وإلا يطلب الدخول. false عند الإغلاق.
///
/// حيث يعمل دخول Google لا يكفي إيميل مكتوب، فقد يكون غير صحيح. الكتابة
/// تبقى لجهاز لا يعمل فيه الدخول، كي لا تتوقف طباعة أحد.
Future<bool> ensureEmail(BuildContext context) async {
  final subscriber = context.read<Subscriber>();
  if (cloudAvailable) {
    if (context.read<Cloud>().signedIn) {
      unawaited(subscriber.sync());
      return true;
    }
  } else if (subscriber.known) {
    unawaited(subscriber.sync());
    return true;
  }
  return askEmail(context, action: say('متابعة', 'Continue'));
}

Future<bool> askEmail(BuildContext context, {required String action}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _EmailSheet(action: action),
  );
  return done ?? false;
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet({required this.action});

  final String action;

  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends State<_EmailSheet> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  String? _problem;

  late final bool _google = cloudAvailable && !context.read<Cloud>().signedIn;

  /// تعذّر الدخول، فتظهر الكتابة بديلاً.
  bool _trouble = false;

  /// دخل للتو. في الموقع تلزم ضغطة جديدة، فالمتصفح يمنع الطباعة والمشاركة
  /// إن لم تأتيا من ضغطة مباشرة.
  bool _entered = false;

  bool get _typing => !_google || _trouble;

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    // هنا لا عند أول استعمال، فقد يكون أول استعمال هو الإغلاق.
    _text.text = context.read<Subscriber>().email;
    // أندرويد يعرض حسابات الجهاز مباشرة، فلا يكتب المدرس شيئاً.
    // مع زر Google لا داعي لنافذتين.
    if (_android && !_google && _text.text.isEmpty) unawaited(_choose());
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    try {
      final email = await _accounts.invokeMethod<String>('choose');
      if (!mounted || email == null) return;
      setState(() {
        _text.text = email;
        _problem = null;
      });
    } on PlatformException catch (error) {
      debugPrint('accounts failed: $error');
    } on MissingPluginException {
      // لا نافذة حسابات هنا، والحقل يكفي.
    }
  }

  void _submit() {
    final problem = Subscriber.problem(_text.text);
    if (problem != null) {
      setState(() => _problem = problem);
      _focus.requestFocus();
      return;
    }
    TextInput.finishAutofillContext();
    unawaited(context.read<Subscriber>().save(_text.text));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      24,
      0,
      24,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _entered
                ? say('تم الدخول', 'Signed in')
                : _google
                ? say('ادخل بحسابك للمتابعة', 'Sign in to continue')
                : say('إيميلك', 'Your email'),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            _entered
                ? context.watch<Cloud>().email
                : _google
                ? say(
                    'مرة واحدة على هذا الجهاز، قبل الطباعة أو التنزيل أو '
                        'المشاركة. $cloudNote',
                    'Once on this device, before printing, saving or sharing. $cloudNote',
                  )
                : say(
                    'نطلبه مرة واحدة على هذا الجهاز، بلا كلمة سر. يصل إيميلك إلى '
                        'صاحب التطبيق لمعرفة عدد المشتركين فقط.',
                    'Asked once on this device, no password. Your email reaches the app owner only to count subscribers.',
                  ),
            style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          if (_entered)
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(widget.action),
            )
          else if (_google)
            GoogleButton(
              onDone: () => kIsWeb
                  ? setState(() => _entered = true)
                  : Navigator.of(context).pop(true),
              onTrouble: () => setState(() => _trouble = true),
            ),
          if (_google && _trouble && !_entered) ...[
            const SizedBox(height: 18),
            Text(
              say(
                'أو اكتب إيميلك وأكمل هذه المرة',
                'Or type your email to continue this time',
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_typing && !_entered) ..._field(),
        ],
      ),
    ),
  );

  List<Widget> _field() => [
    TextField(
      controller: _text,
      focusNode: _focus,
      selectAllOnFocus: false,
      onEditingComplete: () {},
      autofocus: !_android && !_google,
      textDirection: TextDirection.ltr,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      enableSuggestions: false,
      onChanged: (_) {
        if (_problem != null) setState(() => _problem = null);
      },
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: say('الإيميل', 'Email'),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: 'name@gmail.com',
        hintTextDirection: TextDirection.ltr,
        errorText: _problem,
        errorMaxLines: 3,
      ),
    ),
    if (_android) ...[
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: _choose,
        icon: const Icon(Icons.account_circle_outlined),
        label: Text(
          say('اختيار من حسابات الجهاز', 'Choose from device accounts'),
        ),
      ),
    ],
    const SizedBox(height: 14),
    if (_google)
      OutlinedButton(onPressed: _submit, child: Text(widget.action))
    else
      FilledButton(onPressed: _submit, child: Text(widget.action)),
  ];
}
