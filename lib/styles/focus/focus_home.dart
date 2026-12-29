import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/arabic_text.dart';
import '../../models/subject.dart';
import '../../screens/android_sheet.dart';
import '../../screens/cloud_sheet.dart';
import '../../screens/settings_screen.dart';
import '../../state/home_controller.dart';
import '../../state/papers_store.dart';
import '../../widgets/centered_body.dart';
import '../../widgets/notify.dart';
import '../../widgets/palm_mark.dart';
import 'new_paper_screen.dart';
import 'paper_card.dart';
import 'search_screen.dart';
import 'templates_screen.dart';
import 'subject_tile.dart';

void _push(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// الرئيسية في نمط التركيز: اختر المادة لتبدأ ورقتها.
class FocusHome extends StatelessWidget {
  const FocusHome({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.overlay,
      child: Scaffold(
        body: PalmBackdrop(
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                CenteredBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'أي مادة اليوم؟',
                              style: TextStyle(
                                fontSize: 28,
                                height: 1.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton.filled(
                            tooltip: 'الإعدادات',
                            style: IconButton.styleFrom(
                              fixedSize: const Size.square(48),
                              backgroundColor: AppColors.tint,
                              foregroundColor: AppColors.ink,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.tune),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const _SubjectGrid(),
                      const SizedBox(height: 12),
                      const _RecentPapers(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: const _BottomActions(),
      ),
    );
  }
}

class _SubjectGrid extends StatefulWidget {
  const _SubjectGrid();

  @override
  State<_SubjectGrid> createState() => _SubjectGridState();
}

class _SubjectGridState extends State<_SubjectGrid> {
  static const double _gap = 8;
  bool _showAll = false;

  Widget _tile(Subject subject, {bool large = false}) => SubjectTile(
    subject: subject,
    large: large,
    note: large
        ? papersCount(context.watch<PapersStore>().countOf(subject))
        : '',
    onTap: () => _push(context, NewPaperScreen(subject: subject)),
  );

  Widget _row(List<Subject> subjects, double height) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: i < subjects.length
                ? _tile(subjects[i])
                : const SizedBox.shrink(),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    // تكبر البطاقات قليلاً مع خط النظام الكبير.
    final unit = MediaQuery.textScalerOf(context)
        .scale(104)
        .clamp(104.0, 140.0);
    final still = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        SizedBox(
          height: unit * 2 + _gap,
          child: LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _tile(Subject.physics, large: true)),
                const SizedBox(width: _gap),
                SizedBox(
                  width: (box.maxWidth - _gap * 2) / 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _tile(Subject.arabic)),
                      const SizedBox(height: _gap),
                      Expanded(child: _tile(Subject.math)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: _gap),
        _row(const [
          Subject.chemistry,
          Subject.computer,
          Subject.english,
        ], unit),
        AnimatedSize(
          duration: Duration(milliseconds: still ? 0 : 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showAll
              ? Column(
                  children: [
                    const SizedBox(height: _gap),
                    _row(const [
                      Subject.islamic,
                      Subject.biology,
                      Subject.science,
                    ], unit),
                    const SizedBox(height: _gap),
                    _row(const [Subject.social, Subject.general], unit),
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
        TextButton(
          onPressed: () => setState(() => _showAll = !_showAll),
          child: Text(
            _showAll ? 'مواد أقل' : 'كل المواد (${Subject.values.length})',
          ),
        ),
      ],
    );
  }
}

class _RecentPapers extends StatelessWidget {
  const _RecentPapers();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HomeController>();
    final store = context.watch<PapersStore>();
    final papers = store.list(sort: controller.sort);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'أوراقي',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
            ),
            PopupMenuButton<PaperSort>(
              tooltip: 'ترتيب الأوراق',
              initialValue: controller.sort,
              onSelected: controller.setSort,
              itemBuilder: (_) => [
                for (final sort in PaperSort.values)
                  PopupMenuItem<PaperSort>(
                    value: sort,
                    child: Text(sort.label),
                  ),
              ],
              child: SizedBox(
                height: 48,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      controller.sort.label,
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(Icons.expand_more, color: AppColors.primary),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const AndroidInvite(),
        const CloudInvite(),
        if (store.unreadable > 0)
          Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'تعذّرت قراءة بعض الأوراق المحفوظة. لم تُحذف من جهازك.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        for (final paper in papers.take(5))
          PaperCard(key: ValueKey(paper.id), paper: paper),
        if (papers.length > 5)
          TextButton(
            onPressed: () =>
                _push(context, const SearchScreen(focusField: false)),
            child: Text('عرض الكل (${papers.length})'),
          ),
        if (papers.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.tint,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              'لا توجد أوراق بعد. اضغط مادة لتبدأ ورقتك الأولى، وستُحفظ هنا.',
              style: TextStyle(
                fontSize: 15,
                height: 1.8,
                color: AppColors.muted,
              ),
            ),
          ),
      ],
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions();

  @override
  Widget build(BuildContext context) {
    Widget action(IconData icon, String label, [VoidCallback? onTap]) =>
        Expanded(
          child: Material(
            color: AppColors.tint,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap ?? () => notify(context, '$label: قيد البناء'),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        Icon(icon, size: 20, color: AppColors.ink),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: CenteredBody(
          child: Row(
            children: [
              action(
                Icons.search,
                'بحث',
                () => _push(context, const SearchScreen()),
              ),
              const SizedBox(width: 8),
              action(
                Icons.dashboard_customize_outlined,
                'قوالب',
                () => _push(context, const TemplatesScreen()),
              ),
              const SizedBox(width: 8),
              action(Icons.upload_file_outlined, 'استيراد'),
            ],
          ),
        ),
      ),
    );
  }
}
