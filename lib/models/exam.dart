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
  matching('مطابقة بين عمودين'),
  table('جدول');

  const BranchType(this.label);
  final String label;

  /// اسم الفقرة الواحدة فيه، بصيغة الإضافة.
  String get itemName => switch (this) {
    BranchType.poem => 'بيت',
    BranchType.matching => 'زوج',
    BranchType.table => 'صف',
    _ => 'فقرة',
  };

  /// ما يُكتب على زر الإضافة.
  String get addLabel => itemName == 'فقرة' ? 'نقطة' : itemName;

  /// أسطر إجابة لكل فقرة وحدها. أسطر الأبيات تأتي بعدها كلها.
  bool get hasItemLines => hasAnswerLines && this != BranchType.poem;

  bool get hasAnswerLines => switch (this) {
    BranchType.choice ||
    BranchType.trueFalse ||
    BranchType.matching ||
    BranchType.table => false,
    _ => true,
  };

  /// الأنواع المرتبة في أعمدة لا مكان فيها لصورة تحت الفقرة.
  bool get allowsImage => switch (this) {
    BranchType.poem || BranchType.matching || BranchType.table => false,
    _ => true,
  };
}

/// مكان الصورة من نص فقرتها. الأسماء تُحفظ.
enum ImagePlace {
  center('وسط'),
  right('يمين'),
  left('يسار'),
  beside('بجانب النص');

  const ImagePlace(this.label);
  final String label;
}

/// صورة في فقرة. الملف نفسه محفوظ خارج الورقة بالمعرّف [id].
class ExamImage {
  const ExamImage({
    required this.id,
    required this.ratio,
    this.width = 0.5,
    this.place = ImagePlace.center,
  });

  static ExamImage? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = _text(json['id']);
    final ratio = _number(json['ratio']) ?? 0;
    if (id.isEmpty || ratio <= 0) return null;
    return ExamImage(
      id: id,
      ratio: ratio,
      width: (_number(json['width']) ?? 0.5).clamp(minWidth, 1),
      place: _enum(ImagePlace.values, json['place'], ImagePlace.center),
    );
  }

  static const double minWidth = 0.15;

  final String id;

  /// الارتفاع إلى العرض.
  final double ratio;

  /// نسبة من عرض الورقة.
  final double width;
  final ImagePlace place;

  ExamImage copy({double? width, ImagePlace? place}) => ExamImage(
    id: id,
    ratio: ratio,
    width: width ?? this.width,
    place: place ?? this.place,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ratio': ratio,
    'width': width,
    'place': place.name,
  };
}

final Random _random = Random();

String newId() =>
    DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
    _random.nextInt(1 << 30).toRadixString(36);

/// فقرة واحدة داخل فرع، مثل «1- وحدة قياس القوة هي».
class Question {
  Question({
    String? id,
    this.text = '',
    List<String>? options,
    this.image,
    this.answerLines,
  }) : id = id ?? newId(),
       options = options ?? [];

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: _text(json['id'], orElse: newId),
    text: _text(json['text']),
    options: _list(json['options']).whereType<String>().toList(),
    image: ExamImage.fromJson(json['image']),
    answerLines: _number(json['answerLines'])
        ?.round()
        .clamp(0, Branch.maxAnswerLines),
  );

  final String id;
  String text;
  List<String> options;
  ExamImage? image;

  /// أسطر الإجابة لهذه الفقرة، أو null لتأخذ عدد فرعها.
  int? answerLines;

  bool get isBlank =>
      text.trim().isEmpty &&
      image == null &&
      options.every((o) => o.trim().isEmpty);

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    if (options.isNotEmpty) 'options': options,
    'image': ?image?.toJson(),
    'answerLines': ?answerLines,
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
    this.mix = 1,
    this.headerRow = true,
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
    mix: _number(json['mix'])?.round() ?? 1,
    headerRow: json['headerRow'] != false,
    items: _maps(json['items']).map(Question.fromJson).toList(),
  );

  static const int maxOptions = 6;
  static const int maxAnswerLines = 20;

  final String id;
  BranchType type;

  /// صيغة الفرع، مثل «علّل اثنين مما يأتي».
  String prompt;
  double? marks;

  /// عدد الخيارات الظاهرة لكل فقرة، أو أعمدة الجدول. تقليله يخفي الزائد ولا يحذفه.
  int optionCount;

  /// أسطر منقطة بعد كل فقرة للإجابة.
  int answerLines;

  /// كلمات معطاة تظهر مع «أكمل الفراغ».
  String givenWords;

  /// ترتيب العمود الثاني في «مطابقة»: صفر كما كُتب، وغيره خلطة بعينها.
  /// الخلطة ثابتة، فلا تتغيّر الورقة بين المعاينة والطباعة.
  int mix;

  /// صف العناوين في الجدول.
  bool headerRow;
  List<Question> items;

  int linesOf(Question item) =>
      type.hasItemLines ? item.answerLines ?? answerLines : 0;

  /// العدد العام: يعم الفقرات كلها، ومنها ما عُدّل وحده.
  void setAllLines(int value) {
    answerLines = value;
    for (final item in items) {
      item.answerLines = null;
    }
  }

  /// ترتيب طباعة العمود الثاني: موضع كل فقرة. يتجنب أن يبقى كل جواب أمام
  /// سؤاله.
  List<int> get mixed {
    final order = [for (var i = 0; i < items.length; i++) i];
    bool paired(int i) =>
        items[i].text.trim().isNotEmpty &&
        (items[i].options.firstOrNull ?? '').trim().isNotEmpty;
    final pairs = [
      for (final i in order)
        if (paired(i)) i,
    ];
    if (mix == 0 || pairs.length < 2) return order;
    // مولّد بسيط ثابت النتيجة على كل الأجهزة.
    var seed = 7919 * mix.abs() + 31 * items.length;
    int next(int limit) {
      seed = seed * 48271 % 2147483647;
      return seed % limit;
    }

    for (var attempt = 0; attempt < 20; attempt++) {
      for (var i = order.length - 1; i > 0; i--) {
        final j = next(i + 1);
        final held = order[i];
        order[i] = order[j];
        order[j] = held;
      }
      final now = order.where(paired).toList();
      if ([for (var i = 0; i < now.length; i++) now[i] == pairs[i]]
          .contains(false)) {
        break;
      }
    }
    return order;
  }

  bool get isBlank =>
      prompt.trim().isEmpty &&
      givenWords.trim().isEmpty &&
      items.every((q) => q.isBlank);

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'prompt': prompt,
    'marks': ?marks,
    'optionCount': optionCount,
    'answerLines': answerLines,
    'givenWords': givenWords,
    if (mix != 1) 'mix': mix,
    if (!headerRow) 'headerRow': false,
    'items': [for (final item in items) item.toJson()],
  };
}

/// سؤال رئيسي (س1، س2، …).
class ExamQuestion {
  ExamQuestion({
    String? id,
    this.title = '',
    this.marks,
    this.answer,
    List<Branch>? branches,
  }) : id = id ?? newId(),
       branches = branches ?? [Branch()];

  factory ExamQuestion.fromJson(Map<String, dynamic> json) => ExamQuestion(
    id: _text(json['id'], orElse: newId),
    title: _text(json['title']),
    marks: _number(json['marks']),
    answer: _number(json['answer'])?.round(),
    branches: _maps(json['branches']).map(Branch.fromJson).toList(),
  );

  final String id;
  String title;

  /// ما كتبه المدرس، أو null ليُقسم تلقائياً من درجة الامتحان.
  double? marks;

  /// الترك: كم فرعاً أو نقطة يجيب عنها الطالب. null يعني الكل.
  int? answer;
  List<Branch> branches;

  bool get isBlank => title.trim().isEmpty && branches.every((b) => b.isBlank);

  /// السؤال الحر بلا عنوان: نصه الأول هو العنوان.
  bool get isFree =>
      title.trim().isEmpty && branches.every((b) => b.type == BranchType.free);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'marks': ?marks,
    'answer': ?answer,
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
    this.form = '',
    this.total,
    this.required,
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
      total: _number(json['total'])?.clamp(minTotal, maxTotal).toDouble(),
      required: _number(json['required'])?.round(),
      form: forms.contains(json['form']) ? json['form'] as String : '',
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

  /// رمز النموذج في الترويسة: A أو B، والفارغ بلا رمز.
  String form;

  /// درجة الامتحان كله، تُقسم على الأسئلة. null: مجموع ما كُتب للأسئلة.
  double? total;

  /// الترك بين الأسئلة: كم سؤالاً يجيب عنه الطالب. null يعني الكل.
  int? required;
  static const double minTotal = 10;
  static const double maxTotal = 100;
  static const List<String> forms = ['', 'A', 'B'];

  /// تصغير الخط تلقائياً حتى تتسع الورقة في صفحة واحدة.
  bool onePage;
  double fontSize;
  PrintStyle style;
  final DateTime createdAt;
  DateTime updatedAt;
  List<ExamQuestion> questions;

  Set<String> get imageIds => {
    for (final question in questions)
      for (final branch in question.branches)
        for (final item in branch.items) ?item.image?.id,
  };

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
    'form': form,
    'total': ?total,
    'required': ?required,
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
