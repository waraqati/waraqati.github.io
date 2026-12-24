import 'dart:math';

import 'print_style.dart';
import 'subject.dart';

/// نوع الورقة. [label] للعناوين و[phrase] لجملة البدء (منصوبة).
enum PaperKind {
  daily('امتحان يومي', 'امتحاناً يومياً', 'فيه'),
  monthly('امتحان شهري', 'امتحاناً شهرياً', 'فيه'),
  midterm('امتحان نصف السنة', 'امتحان نصف السنة', 'فيه'),
  finalExam('امتحان نهائي', 'امتحاناً نهائياً', 'فيه'),
  review('مراجعة', 'مراجعةً', 'فيها');

  const PaperKind(this.label, this.phrase, this.containing);
  final String label;
  final String phrase;
  final String containing;
}

enum BranchType {
  free('نص حر'),
  choice('اختيار من متعدد'),
  trueFalse('صح أو خطأ'),
  fillBlank('أكمل الفراغ'),
  explain('علّل أو اشرح'),
  problem('مسألة'),
  poem('أبيات شعر'),
  passage('نص أو قطعة'),
  verse('آية أو حديث'),
  matching('مطابقة');

  const BranchType(this.label);
  final String label;
}

final Random _random = Random();

String newId() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    _random.nextInt(1 << 30).toRadixString(36);

/// فقرة واحدة داخل فرع، مثل «1- وحدة قياس القوة هي».
class Question {
  Question({String? id, this.text = '', List<String>? options})
    : id = id ?? newId(),
      options = options ?? [];

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: _text(json['id'], orElse: newId),
    text: _text(json['text']),
    options: _list(json['options']).whereType<String>().toList(),
  );

  final String id;
  String text;
  List<String> options;

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    if (options.isNotEmpty) 'options': options,
  };
}

/// فرع من السؤال (أ، ب، …) بنوع واحد.
class Branch {
  Branch({
    String? id,
    this.type = BranchType.free,
    this.prompt = '',
    this.marks,
    this.optionCount = 3,
    this.answerLines = 0,
    this.givenWords = '',
    List<Question>? items,
  }) : id = id ?? newId(),
       items = items ?? [Question()];

  factory Branch.fromJson(Map<String, dynamic> json) => Branch(
    id: _text(json['id'], orElse: newId),
    type: _enum(BranchType.values, json['type'], BranchType.free),
    prompt: _text(json['prompt']),
    marks: _number(json['marks']),
    optionCount: (_number(json['optionCount'])?.round() ?? 3).clamp(
      2,
      maxOptions,
    ),
    answerLines: (_number(json['answerLines'])?.round() ?? 0).clamp(
      0,
      maxAnswerLines,
    ),
    givenWords: _text(json['givenWords']),
    items: _maps(json['items']).map(Question.fromJson).toList(),
  );

  static const int maxOptions = 6;
  static const int maxAnswerLines = 20;

  final String id;
  BranchType type;

  /// صيغة الفرع، مثل «علّل اثنين مما يأتي».
  String prompt;
  double? marks;

  /// عدد الخيارات الظاهرة لكل فقرة. تقليله يخفي الزائد ولا يحذفه.
  int optionCount;

  /// أسطر منقطة بعد كل فقرة للإجابة.
  int answerLines;

  /// كلمات معطاة تظهر مع «أكمل الفراغ».
  String givenWords;
  List<Question> items;

  bool get isBlank =>
      prompt.trim().isEmpty &&
      givenWords.trim().isEmpty &&
      items.every(
        (q) =>
            q.text.trim().isEmpty && q.options.every((o) => o.trim().isEmpty),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'prompt': prompt,
    'marks': ?marks,
    'optionCount': optionCount,
    'answerLines': answerLines,
    'givenWords': givenWords,
    'items': [for (final item in items) item.toJson()],
  };
}

/// سؤال رئيسي (س1، س2، …).
class ExamQuestion {
  ExamQuestion({
    String? id,
    this.title = '',
    this.marks,
    List<Branch>? branches,
  }) : id = id ?? newId(),
       branches = branches ?? [Branch()];

  factory ExamQuestion.fromJson(Map<String, dynamic> json) => ExamQuestion(
    id: _text(json['id'], orElse: newId),
    title: _text(json['title']),
    marks: _number(json['marks']),
    branches: _maps(json['branches']).map(Branch.fromJson).toList(),
  );

  final String id;
  String title;
  double? marks;
  List<Branch> branches;

  bool get isBlank => title.trim().isEmpty && branches.every((b) => b.isBlank);

  /// السؤال الحر بلا عنوان: نصه الأول هو العنوان.
  bool get isFree => branches.every((b) => b.type == BranchType.free);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'marks': ?marks,
    'branches': [for (final branch in branches) branch.toJson()],
  };
}

/// ورقة كاملة كما تُحفظ على الجهاز.
class ExamDraft {
  ExamDraft({
    String? id,
    required this.title,
    required this.subject,
    required this.kind,
    this.grade = '',
    this.school = '',
    this.teacher = '',
    this.duration = '',
    this.heading = '',
    this.onePage = true,
    this.fontSize = defaultFontSize,
    PrintStyle? style,
    required this.createdAt,
    required this.updatedAt,
    List<ExamQuestion>? questions,
  }) : id = id ?? newId(),
       style = style ?? PrintStyle(),
       questions = questions ?? [];

  /// يرمي [FormatException] إن لم تكن البيانات ورقة صالحة.
  factory ExamDraft.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('ورقة بلا معرّف');
    }
    final created = _date(json['createdAt']);
    return ExamDraft(
      id: id,
      title: _text(json['title']),
      subject: _enum(Subject.values, json['subject'], Subject.general),
      kind: _enum(PaperKind.values, json['kind'], PaperKind.monthly),
      grade: _text(json['grade']),
      school: _text(json['school']),
      teacher: _text(json['teacher']),
      duration: _text(json['duration']),
      heading: _text(json['heading']),
      onePage: json['onePage'] != false,
      style: PrintStyle.fromJson(json['style']),
      fontSize: (_number(json['fontSize']) ?? defaultFontSize).clamp(
        minFontSize,
        maxFontSize,
      ),
      createdAt: created,
      updatedAt: json['updatedAt'] == null ? created : _date(json['updatedAt']),
      questions: _maps(json['questions']).map(ExamQuestion.fromJson).toList(),
    );
  }

  static const int schemaVersion = 1;

  static const double minFontSize = PrintStyle.lowestFontSize;
  static const double maxFontSize = 24;
  static const double defaultFontSize = 14;

  final String id;
  String title;
  Subject subject;
  PaperKind kind;
  String grade;
  String school;
  String teacher;
  String duration;

  /// العنوان المطبوع وسط الترويسة. الفارغ يعني اسم نوع الورقة.
  String heading;

  /// تصغير الخط تلقائياً حتى تتسع الورقة في صفحة واحدة.
  bool onePage;
  double fontSize;
  PrintStyle style;
  final DateTime createdAt;
  DateTime updatedAt;
  List<ExamQuestion> questions;

  String get displayTitle =>
      title.trim().isEmpty ? 'ورقة بلا عنوان' : title.trim();

  Map<String, dynamic> toJson() => {
    'schema': schemaVersion,
    'id': id,
    'title': title,
    'subject': subject.name,
    'kind': kind.name,
    'grade': grade,
    'school': school,
    'teacher': teacher,
    'duration': duration,
    'heading': heading,
    'onePage': onePage,
    'fontSize': fontSize,
    'style': style.toJson(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'questions': [for (final question in questions) question.toJson()],
  };
}

String _text(Object? value, {String Function()? orElse}) =>
    value is String ? value : (orElse?.call() ?? '');

double? _number(Object? value) => value is num ? value.toDouble() : null;

List<dynamic> _list(Object? value) => value is List ? value : const [];

Iterable<Map<String, dynamic>> _maps(Object? value) =>
    _list(value).whereType<Map<String, dynamic>>();

DateTime _date(Object? value) =>
    (value is String ? DateTime.tryParse(value) : null) ??
    DateTime.fromMillisecondsSinceEpoch(0);

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);
