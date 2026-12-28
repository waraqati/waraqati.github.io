import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../math/equations.dart';
import '../models/exam.dart';
import '../models/exam_table.dart';
import '../models/mark_scheme.dart';
import '../models/rich_text.dart';
import 'papers_store.dart';

enum SaveState { saved, saving, failed }

/// الحقل الذي يكتب فيه المدرس الآن.
class ActiveField {
  const ActiveField(
    this.id,
    this.text,
    this.commit, {
    this.inSheet = false,
    this.placeholder,
  });

  /// الحقل داخل نافذة لها شريطها، فلا يظهر الشريط في الشاشة خلفها.
  final bool inSheet;

  /// ما يُطبع إن تُرك الحقل فارغاً. تنسيق حقل فارغ يبدأ منه.
  final String? placeholder;

  final String id;
  final TextEditingController text;

  /// يحفظ نص الحقل في الورقة بعد تعديل لم يأتِ من الكيبورد.
  final ValueChanged<String> commit;

  TextEditingValue get formattable => text.text.isEmpty && placeholder != null
      ? TextEditingValue(
          text: placeholder!,
          selection: TextSelection.collapsed(offset: placeholder!.length),
        )
      : text.value;
}

/// حالة ورقة مفتوحة: التعديل، والتراجع والإعادة، والحفظ التلقائي.
///
/// كل تغيير يمر عبر [edit]. التراجع يستبدل [paper] كاملة، لذلك تحتفظ
/// الواجهة بالمعرّفات لا بالكائنات.
class PaperEditor extends ChangeNotifier {
  PaperEditor(this._store, this._paper) {
    if (_paper.questions.isEmpty) _paper.questions.add(ExamQuestion());
    _current = _snapshot();
  }

  static const Duration _saveDelay = Duration(milliseconds: 500);
  static const Duration _typingPause = Duration(milliseconds: 1200);
  static const int _historyLimit = 100;

  final PapersStore _store;
  ExamDraft _paper;
  late String _current;
  final List<(String, int)> _undo = [];
  final List<(String, int)> _redo = [];
  String? _lastField;
  Timer? _pause;
  Timer? _saveTimer;
  bool _disposed = false;
  int _index = 0;

  SaveState saveState = SaveState.saved;
  ActiveField? active;

  /// الحقل الذي ينبغي أن يأخذ المؤشر عند ظهوره.
  String? focusRequest;

  ExamDraft get paper => _paper;
  int get index => _index;
  ExamQuestion get question => _paper.questions[_index];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// الدرجات كما تظهر أثناء الكتابة، ومعها الأسئلة التي لم تُكتب بعد.
  MarkScheme get scheme => MarkScheme(_paper, all: true);

  Branch? branch(String id) {
    for (final b in question.branches) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// الفرع والفقرة اللذان يملكان المعرّف [itemId] في السؤال الظاهر.
  (Branch, int)? findItem(String? itemId) {
    for (final b in question.branches) {
      final i = b.items.indexWhere((q) => q.id == itemId);
      if (i >= 0) return (b, i);
    }
    return null;
  }

  Question? item(String id) {
    final found = findItem(id);
    return found?.$1.items[found.$2];
  }

  /// يضع [image] في الفقرة [itemId]، أو في آخر فقرة تقبل صورة وليس فيها
  /// واحدة، وإلا ففقرة جديدة.
  void setImage(String? itemId, ExamImage image) => edit(() {
    final own = itemId == null ? null : item(itemId);
    if (own != null) {
      own.image = image;
      return;
    }
    final last = question.branches.last;
    if (!last.type.allowsImage) {
      question.branches.add(Branch(items: [Question(image: image)]));
    } else if (last.items.last.image == null) {
      last.items.last.image = image;
    } else {
      last.items.add(Question(image: image));
    }
  });

  /// [field] يجمع الكتابة المتتابعة في الحقل نفسه بخطوة تراجع واحدة.
  void edit(VoidCallback change, {String? field}) {
    final indexBefore = _index;
    change();
    _index = _index.clamp(0, _paper.questions.length - 1);
    final after = _snapshot();
    if (after != _current) {
      if (field == null || field != _lastField) {
        _undo.add((_current, indexBefore));
        if (_undo.length > _historyLimit) _undo.removeAt(0);
      }
      _redo.clear();
      _current = after;
      _lastField = field;
      _pause?.cancel();
      _pause = field == null ? null : Timer(_typingPause, _endTyping);
      _scheduleSave();
    }
    notifyListeners();
  }

  void _endTyping() => _lastField = null;

  /// يغيّر نص الحقل النشط بخطوة تراجع مستقلة عن الكتابة.
  void replaceActive(TextEditingValue value) {
    final field = active;
    if (field == null) return;
    final changed = value.text != field.text.text;
    field.text.value = value;
    if (!changed) return;
    _endTyping();
    field.commit(value.text);
    _endTyping();
  }

  /// يكتب [text] في حقل فقد المؤشر، ثم يعيده إليه.
  void commitTo(ActiveField field, String text) {
    _endTyping();
    focusRequest = field.id;
    field.commit(text);
    _endTyping();
  }

  void setItemText(String itemId, String text) {
    final found = findItem(itemId);
    if (found == null) return;
    edit(() {
      found.$1.items[found.$2].text = text;
      focusRequest = itemId;
    });
  }

  /// المعادلة الملاصقة للمؤشر أو المحددة في الحقل النشط.
  (int, int, String)? get equationAtCaret {
    final value = active?.text.value;
    if (value == null || !value.selection.isValid) return null;
    final selection = value.selection;
    for (final e in equationsIn(value.text)) {
      if (selection.start <= e.$2 && selection.end >= e.$1) return e;
    }
    return null;
  }

  /// ينسّق التحديد، أو نص الحقل كله إن لم يوجد تحديد.
  void formatActive(RichStyle Function(RichStyle) change) {
    final value = active?.formattable;
    if (value == null) return;
    final result = restyle(
      value.text,
      value.selection.start,
      value.selection.end,
      change,
    );
    replaceActive(
      TextEditingValue(
        text: result.text,
        selection: TextSelection(
          baseOffset: result.start.clamp(0, result.text.length),
          extentOffset: result.end.clamp(0, result.text.length),
        ),
      ),
    );
  }

  void undo() => _travel(_undo, _redo);
  void redo() => _travel(_redo, _undo);

  void _travel(List<(String, int)> from, List<(String, int)> to) {
    if (from.isEmpty) return;
    final (json, index) = from.removeLast();
    to.add((_current, _index));
    final restored = jsonDecode(json) as Map<String, dynamic>;
    restored['updatedAt'] = _paper.updatedAt.toIso8601String();
    _paper = ExamDraft.fromJson(restored);
    _current = json;
    _index = index.clamp(0, _paper.questions.length - 1);
    _lastField = null;
    _scheduleSave();
    notifyListeners();
  }

  String _snapshot() => jsonEncode(_paper.toJson()..remove('updatedAt'));

  void show(int index) {
    if (index == _index) return;
    _index = index;
    active = null;
    _lastField = null;
    notifyListeners();
  }

  void setActive(ActiveField field, {required bool focused}) {
    if (_disposed) return;
    if (focused) {
      if (focusRequest == field.id) focusRequest = null;
      active = field;
    } else if (identical(active?.text, field.text)) {
      // لا نكتفي بالمعرّف: خيارات الفقرة الواحدة تتشارك معرّفها.
      active = null;
    } else {
      return;
    }
    notifyListeners();
  }

  // ---- الأسئلة ----

  void addQuestion() {
    edit(() {
      final question = ExamQuestion();
      _paper.questions.add(question);
      _index = _paper.questions.length - 1;
      focusRequest = question.branches.first.items.first.id;
    });
  }

  void moveQuestion(int step) {
    final target = _index + step;
    if (target < 0 || target >= _paper.questions.length) return;
    edit(() {
      _paper.questions.insert(target, _paper.questions.removeAt(_index));
      _index = target;
    });
  }

  void duplicateQuestion() {
    edit(() {
      final source = question;
      _paper.questions.insert(
        _index + 1,
        ExamQuestion(
          title: source.title,
          marks: source.marks,
          answer: source.answer,
          branches: [for (final b in source.branches) _copyBranch(b)],
        ),
      );
      _index++;
    });
  }

  void deleteQuestion() {
    edit(() {
      _paper.questions.removeAt(_index);
      if (_paper.questions.isEmpty) _paper.questions.add(ExamQuestion());
      if (_index > 0) _index--;
    });
  }

  /// نسخة كاملة بمعرّفات جديدة، كي لا يُنسى حقل يُضاف لاحقاً.
  Branch _copyBranch(Branch b) => Branch.fromJson({
    ...b.toJson(),
    'id': null,
    'items': [
      for (final q in b.items) {...q.toJson(), 'id': null},
    ],
  });

  // ---- الفروع ----

  /// جدول داخل الفقرة [itemId]، أو آخر فقرة تقبله. null يحذفه.
  void setTable(String? itemId, ExamTable? table) => edit(() {
    final own = itemId == null ? null : item(itemId);
    if (own != null) {
      own.table = table;
      return;
    }
    final last = question.branches.last;
    if (!last.type.allowsImage) {
      question.branches.add(Branch(items: [Question(table: table)]));
    } else if (last.items.last.table == null) {
      last.items.last.table = table;
    } else {
      last.items.add(Question(table: table));
    }
  });

  /// جدول فرعاً مستقلاً بدرجته.
  void insertTableBranch(ExamTable table) => edit(() {
    final last = question.branches.last;
    final target = last.isBlank ? last : Branch();
    if (!identical(target, last)) question.branches.add(target);
    target
      ..type = BranchType.table
      ..optionCount = table.columns
      ..headerRow = table.headerRow
      ..items = [
        for (final row in table.cells)
          Question(text: row.first, options: row.sublist(1)),
      ];
  });

  /// إن كان آخر فرع فارغاً يتحوّل نوعه، وإلا يُضاف فرع جديد.
  void insertBranch(BranchType type) {
    edit(() {
      final last = question.branches.lastOrNull;
      final Branch target;
      if (last != null && last.isBlank) {
        target = last..type = type;
      } else {
        target = Branch(type: type);
        question.branches.add(target);
      }
      final rows = type == BranchType.table || type == BranchType.matching
          ? 3
          : 1;
      while (target.items.length < rows) {
        target.items.add(Question());
      }
      focusRequest = target.items.first.id;
    });
  }

  /// فرع نص حر بعد الفرع [id]، والمؤشر فيه.
  void addBranchAfter(String id) => edit(() {
    final at = question.branches.indexWhere((b) => b.id == id);
    final added = Branch();
    question.branches.insert(at < 0 ? question.branches.length : at + 1, added);
    focusRequest = added.items.first.id;
  });

  void setAnswerLines(String itemId, int lines) => edit(
    field: '$itemId.lines',
    () => item(itemId)?.answerLines = lines.clamp(0, Branch.maxAnswerLines),
  );

  void moveBranch(String id, int step) {
    final list = question.branches;
    final from = list.indexWhere((b) => b.id == id);
    final target = from + step;
    if (from < 0 || target < 0 || target >= list.length) return;
    edit(() => list.insert(target, list.removeAt(from)));
  }

  void deleteBranch(String id) {
    edit(() {
      question.branches.removeWhere((b) => b.id == id);
      if (question.branches.isEmpty) question.branches.add(Branch());
    });
  }

  // ---- الفقرات ----

  /// فقرة جديدة بعد [afterId]، أو في آخر الفرع.
  void addItem(Branch target, {String? afterId}) {
    edit(() {
      final item = Question();
      final after = target.items.indexWhere((q) => q.id == afterId);
      target.items.insert(after < 0 ? target.items.length : after + 1, item);
      focusRequest = item.id;
    });
  }

  void moveItem(String id, int step) {
    final found = findItem(id);
    if (found == null) return;
    final (b, from) = found;
    final target = from + step;
    if (target < 0 || target >= b.items.length) return;
    edit(() => b.items.insert(target, b.items.removeAt(from)));
  }

  void deleteItem(String id) {
    final found = findItem(id);
    if (found == null) return;
    final (b, i) = found;
    if (b.items.length == 1 && question.branches.length > 1) {
      deleteBranch(b.id);
      return;
    }
    edit(() {
      b.items.removeAt(i);
      if (b.items.isEmpty) b.items.add(Question());
    });
  }

  void setOption(Question item, int i, String value) {
    edit(field: '${item.id}.$i', () {
      while (item.options.length <= i) {
        item.options.add('');
      }
      item.options[i] = value;
    });
  }

  // ---- الحفظ ----

  void _scheduleSave() {
    saveState = SaveState.saving;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, _save);
  }

  /// يحفظ فوراً إن كان هناك تغيير ينتظر.
  void flush() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      _save();
    }
  }

  void retrySave() {
    _scheduleSave();
    notifyListeners();
  }

  Future<void> _save() async {
    final ok = await _store.save(_paper);
    if (_disposed || (_saveTimer?.isActive ?? false)) return;
    saveState = ok ? SaveState.saved : SaveState.failed;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pause?.cancel();
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      // بعد إزالة الشاشة، كي لا نحدّث الواجهة أثناء تفكيكها.
      final store = _store;
      final paper = _paper;
      Future<void>.microtask(() => store.save(paper));
    }
    super.dispose();
  }
}
