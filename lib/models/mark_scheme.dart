import '../app/ui_lang.dart';

import 'dart:math' as math;

import 'exam.dart';
import 'exam_labels.dart';

/// توزيع درجة الامتحان: ما كتبه المدرس يبقى، والباقي يُقسم تلقائياً.
///
/// التقسيم يعمل حين تُختار درجة للامتحان. الأوراق القديمة بلا درجة امتحان
/// تبقى كما كتبها صاحبها.
class MarkScheme {
  /// [all] يحسب الأسئلة الفارغة أيضاً، أثناء الكتابة. عند الطباعة لا تُحسب.
  factory MarkScheme(ExamDraft paper, {required bool all}) {
    final questions = [
      for (final q in paper.questions)
        if (all || !q.isBlank) q,
    ];
    final required = _need(paper.required, questions.length);
    final values = <String, double>{};
    final problems = <String, String>{};
    final total = paper.total;

    final fixed = [for (final q in questions) _fixed(q, all, total != null)];
    final marks = total == null ? fixed : _share(total, fixed, required);
    for (final (i, q) in questions.indexed) {
      final mark = marks[i];
      if (mark != null) values[q.id] = mark;
      final branches = _branches(q, all);
      final own = [for (final b in branches) b.marks];
      if (branches.length < 2) continue;
      final need = _need(q.answer, branches.length);
      final parts = total == null || mark == null
          ? own
          : _share(mark, own, need);
      for (final (n, b) in branches.indexed) {
        final part = parts[n];
        if (part != null) values[b.id] = part;
      }
      if (total == null || mark == null) continue;
      if (need != null) {
        if (parts.any((p) => p == null || !_same(p * need, mark))) {
          problems[q.id] =
              '${say('السؤال فيه ترك، فدرجة كل فرع ينبغي أن تكون متساوية', 'With a choice, each branch should have equal marks')}: '
              '${formatNumber(_round(mark / need))}';
        }
      } else {
        final sum = parts.fold(0.0, (s, p) => s + (p ?? 0));
        if (!_same(sum, mark) || parts.contains(null)) {
          problems[q.id] = say(
            'مجموع الفروع ${formatNumber(_round(sum))}، '
                'ودرجة السؤال ${formatNumber(mark)}',
            'Branches add up to ${formatNumber(_round(sum))}, but the question is ${formatNumber(mark)}',
          );
        }
      }
    }

    var sum = marks.fold(0.0, (s, m) => s + (m ?? 0));
    String? problem;
    if (required != null) {
      // الطالب يجيب عن بعضها، فالمجموع هو أعلى ما يمكن أن يأخذه.
      final sorted = [for (final m in marks) m ?? 0.0]
        ..sort((a, b) => b.compareTo(a));
      sum = sorted.take(required).fold(0.0, (s, m) => s + m);
      if (total != null &&
          marks.any((m) => m == null || !_same(m * required, total))) {
        problem =
            '${say('الامتحان فيه ترك، فدرجة كل سؤال ينبغي أن تكون متساوية', 'With a choice, each question should have equal marks')}: '
            '${formatNumber(_round(total / required))}';
      }
    } else if (total != null && (!_same(sum, total) || marks.contains(null))) {
      problem = say(
        'مجموع الأسئلة ${formatNumber(_round(sum))}، '
            'ودرجة الامتحان ${formatNumber(total)}',
        'Questions add up to ${formatNumber(_round(sum))}, but the exam is ${formatNumber(total)}',
      );
    }
    return MarkScheme._(values, problems, total, _round(sum), problem);
  }

  MarkScheme._(
    this._values,
    this._problems,
    this.total,
    this.sum,
    this.problem,
  );

  final Map<String, double> _values;
  final Map<String, String> _problems;

  /// ما اختاره المدرس للامتحان.
  final double? total;

  /// مجموع درجات الأسئلة كما هي الآن.
  final double sum;

  /// ما لا يتفق في درجات الأسئلة، وإلا null.
  final String? problem;

  /// ما يُطبع في الترويسة.
  double get printed => total ?? sum;

  double? question(ExamQuestion question) => _values[question.id];
  double? branch(Branch branch) => _values[branch.id];
  String? problemIn(ExamQuestion question) => _problems[question.id];

  /// كم خياراً للترك في السؤال: فروعه، أو نقاط فرعه الوحيد. صفر إن لم يصلح.
  static int choices(ExamQuestion question, {required bool all}) {
    final branches = _branches(question, all);
    if (branches.length != 1) return branches.length;
    final only = branches.single;
    if (!_countable.contains(only.type)) return 0;
    final items = only.items.where((q) => all || !q.isBlank).length;
    // النص الحر الأول هو السؤال نفسه، وما بعده نقاطه.
    final stem = only.type == BranchType.free && question.title.trim().isEmpty;
    return math.max(0, stem ? items - 1 : items);
  }

  /// العدد المطلوب إن كان أقل من الموجود، وإلا null: يجيب عن الكل.
  static int? needed(ExamQuestion question, {required bool all}) =>
      _need(question.answer, choices(question, all: all));

  static int? neededQuestions(ExamDraft paper, {required bool all}) => _need(
    paper.required,
    paper.questions.where((q) => all || !q.isBlank).length,
  );

  static const Set<BranchType> _countable = {
    BranchType.free,
    BranchType.choice,
    BranchType.trueFalse,
    BranchType.fillBlank,
    BranchType.explain,
    BranchType.problem,
  };

  static List<Branch> _branches(ExamQuestion question, bool all) => [
    for (final b in question.branches)
      if (all || !b.isBlank) b,
  ];

  static int? _need(int? count, int available) =>
      count == null || count < 1 || count >= available ? null : count;

  /// درجة كتبها المدرس للسؤال، أو لكل فروعه.
  static double? _fixed(ExamQuestion question, bool all, bool dividing) {
    if (question.marks != null || !dividing) return question.marks;
    final branches = _branches(question, all);
    if (branches.length < 2 || branches.any((b) => b.marks == null)) {
      return null;
    }
    final need = _need(question.answer, branches.length);
    return need == null
        ? branches.fold<double>(0, (s, b) => s + b.marks!)
        : branches.first.marks! * need;
  }

  static List<double?> _share(double whole, List<double?> fixed, int? need) {
    final open = fixed.where((m) => m == null).length;
    if (open == 0) return fixed;
    final List<double?> parts;
    if (need != null) {
      parts = List.filled(open, _round(whole / need));
    } else {
      final rest = _round(
        whole - fixed.fold<double>(0, (s, m) => s + (m ?? 0)),
      );
      parts = rest <= 0 ? List.filled(open, null) : _split(rest, open);
    }
    var next = 0;
    return [for (final m in fixed) m ?? parts[next++]];
  }

  /// يقسم بأرقام يستعملها المدرس: متساوية إن أمكن، وإلا صحيحة ثم أنصاف.
  static List<double> _split(double whole, int count) {
    bool fits(double value) => _same(value, value.roundToDouble());
    if (fits(whole / count * 2)) return List.filled(count, whole / count);
    for (final step in const [1.0, 0.5]) {
      final units = whole / step;
      if (!fits(units) || units < count) continue;
      final each = units.round() ~/ count;
      final extra = units.round() % count;
      return [
        for (var i = 0; i < count; i++) (each + (i < extra ? 1 : 0)) * step,
      ];
    }
    final each = _round(whole / count);
    return [
      for (var i = 0; i < count - 1; i++) each,
      _round(whole - each * (count - 1)),
    ];
  }

  static double _round(double value) => (value * 100).roundToDouble() / 100;
  // ثلث العشرين 6.67، وثلاثة منها 20.01.
  static bool _same(double a, double b) => (a - b).abs() < 0.03;
}
