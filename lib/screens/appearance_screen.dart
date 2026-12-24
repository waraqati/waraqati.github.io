import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app/appearance.dart';
import '../app/theme.dart';
import '../models/subject.dart';
import '../styles/focus/subject_look.dart';
import '../styles/ui_style.dart';
import '../widgets/centered_body.dart';

/// مظهر التطبيق. كل اختيار يظهر على الشاشة فوراً ويُحفظ.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final look = context.watch<Appearance>();
    return Scaffold(
      appBar: AppBar(title: const Text('مظهر التطبيق')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          CenteredBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Title('طريقة الكتابة'),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final style in UiStyle.values) ...[
                        if (style.index > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _Option(
                            selected: look.style == style,
                            onTap: () => look.style = style,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  style == UiStyle.focus
                                      ? Icons.view_agenda_outlined
                                      : Icons.description_outlined,
                                  size: 30,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  style.label,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  style.note,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const _Title('الألوان'),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final mood in ColorMood.values) ...[
                        if (mood.index > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _Option(
                            selected: look.mood == mood,
                            onTap: () => look.mood = mood,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _Swatches(mood: mood, accent: look.accent),
                                const SizedBox(height: 10),
                                Text(
                                  mood.label,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  mood.note,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (look.mood == ColorMood.calm) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final accent in Accent.values)
                        _Option(
                          selected: look.accent == accent,
                          onTap: () => look.accent = accent,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: accent.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(accent.label),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
                const _Title('الإضاءة'),
                _Group<Lighting>(
                  values: Lighting.values,
                  current: look.lighting,
                  label: (v) => v.label,
                  leading: (v) => Icon(v.icon, color: AppColors.primary),
                  onChanged: (v) => look.lighting = v,
                ),
                const _Title('حجم خط التطبيق'),
                _Group<AppTextSize>(
                  values: AppTextSize.values,
                  current: look.textSize,
                  label: (v) => v.label,
                  leading: (v) => SizedBox(
                    width: 28,
                    child: Text(
                      'أ',
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 17 * v.factor * v.factor,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  onChanged: (v) => look.textSize = v,
                ),
                const SizedBox(height: 16),
                Text(
                  'يغيّر شاشات التطبيق فقط. الورقة المطبوعة لا تتأثر، وخطها من «إعدادات الورقة».',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.8,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    ),
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            width: 2,
            color: selected ? AppColors.primary : AppColors.line,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(padding: const EdgeInsets.all(13), child: child),
          ),
        ),
      ),
    ),
  );
}

/// مربعات مواد مصغّرة بألوان المظهر.
class _Swatches extends StatelessWidget {
  const _Swatches({required this.mood, required this.accent});

  final ColorMood mood;
  final Accent accent;

  static const List<Subject> _samples = [
    Subject.physics,
    Subject.math,
    Subject.arabic,
    Subject.english,
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(
      accent: mood == ColorMood.calm ? accent.color : null,
      dark: AppColors.palette.dark,
    );
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          for (final subject in _samples)
            Expanded(
              child: Container(
                margin: const EdgeInsetsDirectional.only(end: 5),
                decoration: BoxDecoration(
                  color: SubjectLook.of(subject, palette: palette).color,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: mood == ColorMood.calm
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: palette.primary,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _Group<T> extends StatelessWidget {
  const _Group({
    required this.values,
    required this.current,
    required this.label,
    required this.leading,
    required this.onChanged,
  });

  final List<T> values;
  final T current;
  final String Function(T) label;
  final Widget Function(T) leading;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: AppColors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, value) in values.indexed) ...[
          if (i > 0) const Divider(),
          ListTile(
            minTileHeight: 56,
            selected: value == current,
            leading: leading(value),
            title: Text(label(value)),
            trailing: value == current
                ? Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () => onChanged(value),
          ),
        ],
      ],
    ),
  );
}
