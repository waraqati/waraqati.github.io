import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import '../models/arabic_text.dart';
import '../models/exam.dart';
import '../models/exam_labels.dart';
import '../models/print_style.dart';
import '../models/subject.dart';
import 'home_controller.dart';

/// كل ورقة محفوظة بمفتاح مستقل، فلا يؤثر تلف واحدة على البقية.
class PapersStore extends ChangeNotifier {
  PapersStore(this._prefs, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now {
    for (final key in _prefs.getKeys()) {
      if (!key.startsWith(_paperKey)) continue;
      try {
        final json = jsonDecode(_prefs.getString(key)!);
        final paper = ExamDraft.fromJson(json as Map<String, dynamic>);
        _papers[paper.id] = paper;
      } on Object {
        // نتركها في التخزين ولا نحذفها، فقد يمكن إنقاذها لاحقاً.
        unreadable++;
      }
    }
  }

  static const String _englishKeys = '.en';
  static const String _paperKey = '${AppInfo.storagePrefix}paper.';
  static const String _gradeKey = '${AppInfo.storagePrefix}last_grade';
  static const String _schoolKey = '${AppInfo.storagePrefix}last_school';
  static const String _totalKey = '${AppInfo.storagePrefix}last_total';
  static const String _teacherKey = '${AppInfo.storagePrefix}last_teacher';
  static const String _styleKey = '${AppInfo.storagePrefix}last_style';

  final SharedPreferences _prefs;
  final DateTime Function() _now;
  final Map<String, ExamDraft> _papers = {};
  int unreadable = 0;

  /// درجة الامتحان في آخر ورقة.
  double get lastTotal =>
      double.tryParse(_prefs.getString(_totalKey) ?? '') ?? ExamDraft.maxTotal;

  DateTime get now => _now();
  int get count => _papers.length;
  String get lastGrade => _prefs.getString(_gradeKey) ?? 'الخامس العلمي';

  int countOf(Subject subject) =>
      _papers.values.where((p) => p.subject == subject).length;

  /// معرّفات الصور المستعملة في كل الأوراق.
  Set<String> get imageIds => {
    for (final paper in _papers.values) ...paper.imageIds,
  };

  ExamDraft? byId(String id) => _papers[id];

  List<ExamDraft> list({required PaperSort sort, String query = ''}) {
    final words = normalizeArabic(query)
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final result = _papers.values.where((paper) {
      final text = normalizeArabic(
        [
          paper.title,
          paper.subject.label,
          paper.subject.fullName,
          paper.kind.label,
          paper.grade,
          paper.school,
        ].join(' '),
      );
      return words.every(text.contains);
    }).toList();
    result.sort(
      (a, b) => switch (sort) {
        PaperSort.newest => b.updatedAt.compareTo(a.updatedAt),
        PaperSort.oldest => a.updatedAt.compareTo(b.updatedAt),
        PaperSort.title => normalizeArabic(
          a.displayTitle,
        ).compareTo(normalizeArabic(b.displayTitle)),
      },
    );
    return result;
  }

  /// يعيد null إن فشل الحفظ على الجهاز.
  Future<ExamDraft?> create({
    required Subject subject,
    required PaperKind kind,
    required String grade,
    required int questions,
    double? total,
  }) async {
    final time = _now();
    // ما يُحفظ للورقة التالية منفصل لكل لغة، فلا تختلط اللغتان في الترويسة.
    final english = subject == Subject.english;
    final tail = english ? _englishKeys : '';
    final paper = ExamDraft(
      title: ExamDraft.defaultTitle(subject, kind, english),
      subject: subject,
      kind: kind,
      grade: grade,
      total: total,
      // ما كتبه المدرس في آخر ورقة، كي لا يعيده كل مرة.
      school: _prefs.getString('$_schoolKey$tail') ?? '',
      teacher: _prefs.getString('$_teacherKey$tail') ?? '',
      style: _lastStyle(tail),
      createdAt: time,
      updatedAt: time,
      questions: [for (var i = 0; i < questions; i++) ExamQuestion()],
    );
    return await save(paper) ? paper : null;
  }

  /// ورقة من قالب. [look] يبقي شكل القالب، وإلا فشكل آخر ورقة للمدرس.
  Future<ExamDraft?> createFrom(
    ExamDraft template, {
    required Subject subject,
    required String grade,
    required bool look,
  }) async {
    final time = _now();
    final json = template.fresh().toJson()
      ..['subject'] = subject.name
      ..['grade'] = grade
      ..['createdAt'] = time.toIso8601String()
      ..['updatedAt'] = time.toIso8601String();
    final paper = ExamDraft.fromJson(json);
    final tail = paper.english ? _englishKeys : '';
    paper
      ..title = ExamDraft.defaultTitle(subject, paper.kind, paper.english)
      ..fromTemplate = look;
    if (paper.school.isEmpty && paper.style.headerLook == HeaderLook.classic) {
      paper.school = _prefs.getString('$_schoolKey$tail') ?? '';
    }
    if (paper.teacher.isEmpty && paper.style.headerLook == HeaderLook.classic) {
      paper.teacher = _prefs.getString('$_teacherKey$tail') ?? '';
    }
    if (!look) {
      final least = paper.style.minFontSize;
      paper.style = _lastStyle(tail);
      if (least < paper.style.minFontSize) paper.style.minFontSize = least;
    }
    return await save(paper) ? paper : null;
  }

  Future<ExamDraft?> duplicate(ExamDraft source) async {
    final time = _now();
    final json =
        jsonDecode(jsonEncode(source.toJson())) as Map<String, dynamic>;
    json['id'] = newId();
    json['title'] = _copyTitle(source);
    json['createdAt'] = time.toIso8601String();
    json['updatedAt'] = time.toIso8601String();
    final copy = ExamDraft.fromJson(json);
    return await save(copy) ? copy : null;
  }

  /// «(نسخة)» ثم «(نسخة 2)»…، فلا تتشابه النسخ في القائمة.
  String _copyTitle(ExamDraft source) {
    final word = source.english ? 'copy' : 'نسخة';
    final base = source.displayTitle.replaceFirst(
      RegExp(' \\($word( \\d+)?\\)\$'),
      '',
    );
    final taken = {for (final paper in _papers.values) paper.title};
    var title = '$base ($word)';
    for (var n = 2; taken.contains(title); n++) {
      title = '$base ($word $n)';
    }
    return title;
  }

  /// الحفظ بالمعرّف نفسه يستبدل الورقة ولا يضيف نسخة.
  Future<bool> save(ExamDraft paper) async {
    final time = _now();
    final previous = paper.updatedAt;
    paper.updatedAt = time;
    if (!await _write('$_paperKey${paper.id}', jsonEncode(paper.toJson()))) {
      paper.updatedAt = previous;
      return false;
    }
    _papers[paper.id] = paper;
    if (paper.grade.isNotEmpty) await _write(_gradeKey, paper.grade);
    final tail = paper.english ? _englishKeys : '';
    if (paper.school.isNotEmpty) {
      await _write('$_schoolKey$tail', paper.school);
    }
    if (paper.total case final total? when !paper.fromTemplate) {
      await _write(_totalKey, formatNumber(total));
    }
    if (paper.teacher.isNotEmpty) {
      await _write('$_teacherKey$tail', paper.teacher);
    }
    if (!paper.fromTemplate) {
      await _write('$_styleKey$tail', jsonEncode(paper.style.toJson()));
    }
    notifyListeners();
    return true;
  }

  /// ورقة جاءت من حساب المدرس، بتاريخها كما هو.
  Future<bool> adopt(ExamDraft paper) async {
    if (!await _write('$_paperKey${paper.id}', jsonEncode(paper.toJson()))) {
      return false;
    }
    _papers[paper.id] = paper;
    notifyListeners();
    return true;
  }

  PrintStyle _lastStyle(String tail) {
    try {
      final own = _prefs.getString('$_styleKey$tail');
      final style = PrintStyle.fromJson(
        jsonDecode(own ?? _prefs.getString(_styleKey) ?? '{}'),
      );
      // أول ورقة إنكليزية: الشكل من الورقة العربية بلا عباراتها.
      if (own == null && tail.isNotEmpty) {
        style
          ..authority = ''
          ..principal = ''
          ..footerText = ''
          ..basmala = false;
      }
      return style;
    } on Object {
      return PrintStyle();
    }
  }

  Future<bool> delete(ExamDraft paper) async {
    try {
      if (!await _prefs.remove('$_paperKey${paper.id}')) return false;
    } on Object {
      return false;
    }
    _papers.remove(paper.id);
    notifyListeners();
    return true;
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // قد ينتهي حفظ متأخر بعد إغلاق التطبيق.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<bool> _write(String key, String value) async {
    try {
      return await _prefs.setString(key, value);
    } on Object catch (error) {
      // مثل امتلاء مساحة تخزين المتصفح.
      debugPrint('save failed: $error');
      return false;
    }
  }
}
