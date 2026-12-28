import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app/theme.dart';
import '../state/cloud.dart';
import '../state/google_door.dart'
    if (dart.library.js_interop) '../state/google_door_web.dart';
import '../state/owner.dart';
import '../state/subscriber.dart';
import '../widgets/centered_body.dart';

/// نافذة المالك: دخول أول مرة، ثم عدد المشتركين وإيميلاتهم.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key, this.google});

  /// للاختبارات. وإلا فالموقع بنافذة Google، وأندرويد بكلمة السر.
  final bool? google;

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> {
  late final Owner _owner;
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  List<SubscriberEntry>? _list;
  String _search = '';
  String? _problem;
  String? _news;
  bool _busy = false;
  bool _hidden = true;
  late bool _google;

  @override
  void initState() {
    super.initState();
    _owner = context.read<Owner>();
    _email.text = context.read<Subscriber>().email;
    _google = widget.google ?? googleDoorOpens;
    if (_owner.signedIn) {
      unawaited(_run(_reload));
      return;
    }
    if (context.read<Cloud>().signedIn) unawaited(_run(_enterFromCloud));
    if (_google) {
      unawaited(
        prepareGoogleDoor().catchError(
          (Object error) => debugPrint('google door missing: $error'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _news = null;
    });
    try {
      await work();
    } on OwnerProblem catch (problem) {
      _problem = problem.message;
    } finally {
      _busy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _enterFromCloud() async {
    final session = await context.read<Cloud>().session();
    // عند التعذّر يبقى الدخول العادي أمامه.
    if (session != null) _list = await _owner.enterWith(session);
  }

  Future<void> _reload() async => _list = await _owner.load();

  Future<void> _signIn() => _run(() async {
    _checkEmail();
    if (_google) {
      _list = await _owner.signInWithGoogle(Subscriber.clean(_email.text));
      return;
    }
    if (_password.text.isEmpty) throw const OwnerProblem('اكتب كلمة السر');
    _list = await _owner.signIn(Subscriber.clean(_email.text), _password.text);
    TextInput.finishAutofillContext();
    _password.clear();
  });

  Future<void> _sendLink() => _run(() async {
    _checkEmail();
    await _owner.sendPasswordLink(Subscriber.clean(_email.text));
    _news =
        'أُرسل رابط إلى إيميلك. افتحه واختر كلمة سر، ثم ارجع هنا وادخل بها. '
        'إن لم تجده فابحث في البريد غير المرغوب (Spam).';
  });

  void _checkEmail() {
    final problem = Subscriber.problem(_email.text);
    if (problem != null) throw OwnerProblem(problem);
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<Owner>().signedIn;
    return Scaffold(
      appBar: AppBar(
        title: Text(signedIn ? 'المشتركون' : 'دخول المالك'),
        actions: [
          if (signedIn) ...[
            IconButton(
              tooltip: 'تحديث',
              onPressed: _busy ? null : () => _run(_reload),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'خروج',
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      _list = null;
                      await _owner.signOut();
                    }),
              icon: const Icon(Icons.logout),
            ),
          ],
        ],
      ),
      body: signedIn ? _subscribers() : _login(),
    );
  }

  Widget _message(String text, {required bool bad}) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Text(
      text,
      style: TextStyle(
        height: 1.7,
        color: bad ? AppColors.danger : AppColors.primary,
      ),
    ),
  );

  Widget _login() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      CenteredBody(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _google
                    ? 'لصاحب التطبيق فقط. اكتب إيميلك، ثم تتأكد Google أنه لك '
                          'وتظهر قائمة المشتركين.'
                    : 'هذه الصفحة لصاحب التطبيق فقط، يرى منها من اشترك.',
                style: TextStyle(color: AppColors.muted, height: 1.7),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _email,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.emailAddress,
                textInputAction: _google
                    ? TextInputAction.done
                    : TextInputAction.next,
                onSubmitted: _google ? (_) => _signIn() : null,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'الإيميل'),
              ),
              if (!_google) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  textDirection: TextDirection.ltr,
                  obscureText: _hidden,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _signIn(),
                  decoration: InputDecoration(
                    labelText: 'كلمة السر',
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'إظهار' : 'إخفاء',
                      onPressed: () => setState(() => _hidden = !_hidden),
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
              ],
              if (_problem != null) _message(_problem!, bad: true),
              if (_news != null) _message(_news!, bad: false),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _busy ? null : _signIn,
                child: Text(_busy ? 'لحظة…' : 'دخول'),
              ),
              const SizedBox(height: 8),
              if (_google)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _google = false;
                          _problem = null;
                        }),
                  child: const Text('الدخول بكلمة سر بدلاً من Google'),
                )
              else
                TextButton(
                  onPressed: _busy ? null : _sendLink,
                  child: const Text('أول مرة أو نسيت كلمة السر'),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _subscribers() {
    final list = _list;
    if (list == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _problem == null
              ? const CircularProgressIndicator()
              : _message(_problem!, bad: true),
        ),
      );
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final month = DateTime(now.year, now.month);
    int since(DateTime start) =>
        list.where((entry) => !entry.at.isBefore(start)).length;
    final query = Subscriber.clean(_search);
    final shown = [
      for (final entry in list)
        if (entry.email.contains(query)) entry,
    ];
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: shown.length + 1,
      itemBuilder: (context, index) => CenteredBody(
        child: index > 0
            ? _row(shown[index - 1], today)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_problem != null) _message(_problem!, bad: true),
                  Row(
                    children: [
                      _count('كل المشتركين', list.length),
                      const SizedBox(width: 10),
                      _count('هذا الشهر', since(month)),
                      const SizedBox(width: 10),
                      _count('اليوم', since(today)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (list.isNotEmpty)
                    TextField(
                      textDirection: TextDirection.ltr,
                      onChanged: (value) => setState(() => _search = value),
                      decoration: const InputDecoration(
                        labelText: 'بحث عن إيميل',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        list.isEmpty
                            ? 'لا يوجد مشتركون بعد. يظهر المدرس هنا بعد أول '
                                  'طباعة أو تنزيل.'
                            : 'لا يوجد إيميل بهذا النص',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, height: 1.7),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
      ),
    );
  }

  Widget _count(String label, int value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    ),
  );

  Widget _row(SubscriberEntry entry, DateTime today) {
    final at = entry.at;
    String two(int n) => '$n'.padLeft(2, '0');
    final day = at.isBefore(today)
        ? '${at.year}/${at.month}/${at.day}'
        : 'اليوم ${two(at.hour)}:${two(at.minute)}';
    final from = switch (entry.platform) {
      'android' => 'تطبيق الأندرويد',
      'web' => 'الموقع',
      _ => 'جهاز آخر',
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            entry.email,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          Text(
            '$day، من $from',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
