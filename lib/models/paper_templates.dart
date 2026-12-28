import 'exam.dart';
import 'print_style.dart';
import 'subject.dart';

/// قالب جاهز: تقسيم الورقة وصيغها ودرجاتها، والأسئلة يكتبها المدرس.
class PaperTemplate {
  const PaperTemplate({
    required this.id,
    required this.name,
    required this.note,
    required this.build,
    this.subjects = const [],
    this.look = false,
  });

  /// اسم صورته في assets/templates، فلا يُغيَّر.
  final String id;
  final String name;
  final String note;

  /// المواد التي يناسبها. الفارغة تعني كل المواد.
  final List<Subject> subjects;

  /// له شكل خاص به. غيره يأخذ شكل آخر ورقة للمدرس.
  final bool look;

  /// الأسئلة والشكل. المادة والصف والمدرسة تأتي عند الاستعمال.
  final ExamDraft Function() build;
}

ExamDraft _paper({
  Subject subject = Subject.general,
  PaperKind kind = PaperKind.monthly,
  double? total,
  int? required,
  PrintStyle? style,
  String duration = '',
  double fontSize = 14,
  required List<ExamQuestion> questions,
}) => ExamDraft(
  title: '',
  subject: subject,
  kind: kind,
  total: total,
  required: required,
  duration: duration,
  fontSize: fontSize,
  style: style,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  questions: questions,
);

List<Question> _blank(int count, {int? lines}) => [
  for (var i = 0; i < count; i++) Question(answerLines: lines),
];

Branch _branch(
  BranchType type,
  int count, {
  String prompt = '',
  int lines = 0,
  String words = '',
  int options = 4,
  double? marks,
}) => Branch(
  type: type,
  prompt: prompt,
  optionCount: options,
  answerLines: lines,
  givenWords: words,
  marks: marks,
  items: _blank(count),
);

/// شكل ورقة الإنكليزي: إطار، وسطر واحد، ومربع اسم، ودائرة لكل درجة.
PrintStyle _framed(int color, ScoreLook score) => PrintStyle(
  font: PrintFont.times,
  italicBold: true,
  numbering: QuestionNumbering.slash,
  shadedTitles: false,
  border: true,
  headerLook: HeaderLook.strip,
  scoreLook: score,
  frameColor: color,
  bothNames: true,
  pageNumbers: false,
  minFontSize: 10,
);

final List<PaperTemplate> paperTemplates = [
  PaperTemplate(
    id: 'english_reading',
    look: true,
    name: 'إنكليزي: قطعة وأسئلة',
    note: 'قطعة مع 6 أسئلة، وأسئلة الكتاب، وإنشاء. بإطار ودوائر درجات',
    subjects: const [Subject.english],
    build: () => _paper(
      subject: Subject.english,
      total: 30,
      style: _framed(0x2E75B6, ScoreLook.ovals),
      questions: [
        ExamQuestion(
          title: 'Read this text carefully:-',
          branches: [
            _branch(BranchType.passage, 1, prompt: '-'),
            _branch(
              BranchType.explain,
              6,
              prompt: 'Now answer (Five) of the following questions:',
              lines: 1,
            ),
          ],
        ),
        ExamQuestion(
          title: 'Answer the following sentences:-',
          answer: 5,
          branches: [_branch(BranchType.explain, 6, lines: 1, prompt: '-')],
        ),
        ExamQuestion(
          branches: [
            Branch(items: [Question(text: 'Write an email to your friend.')]),
          ],
        ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'english_grammar',
    look: true,
    name: 'إنكليزي: قواعد ومفردات',
    note: 'قواعد واختيار ومطابقة وفراغات في صفحة واحدة، بدوائر ومجموع',
    subjects: const [Subject.english],
    build: () => _paper(
      subject: Subject.english,
      total: 70,
      style: _framed(0xD9782D, ScoreLook.ovalsTotal),
      questions: [
        ExamQuestion(
          marks: 20,
          branches: [
            _branch(
              BranchType.explain,
              6,
              prompt: 'Do as required:- (Do 5 only)',
              lines: 1,
            ),
            _branch(
              BranchType.explain,
              6,
              prompt: 'Choose the correct choice:- (Do 5 only)',
            ),
          ],
        ),
        ExamQuestion(
          marks: 10,
          answer: 5,
          branches: [
            _branch(
              BranchType.explain,
              6,
              prompt:
                  'Answer the following questions using information '
                  'from your textbook:-',
            ),
          ],
        ),
        ExamQuestion(
          marks: 20,
          branches: [
            _branch(
              BranchType.fillBlank,
              6,
              prompt:
                  'Complete the sentences with the words in the box:- '
                  '(Do 5 only)',
              words: 'word, word, word, word, word, word',
            ),
            _branch(
              BranchType.matching,
              5,
              prompt: 'Match the words in List A with those in List B:-',
            ),
          ],
        ),
        ExamQuestion(
          marks: 20,
          branches: [
            _branch(BranchType.fillBlank, 4, prompt: 'Fill in the blanks:-'),
            _branch(
              BranchType.explain,
              1,
              prompt:
                  'Rewrite the sentence below using correct capital letters '
                  'and punctuation marks:-',
              lines: 1,
            ),
          ],
        ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'daily',
    name: 'امتحان يومي قصير',
    note: 'سؤالان من 10 درجات، بنصف صفحة تقريباً',
    build: () => _paper(
      kind: PaperKind.daily,
      total: 10,
      questions: [
        ExamQuestion(branches: [_branch(BranchType.free, 1)]),
        ExamQuestion(answer: 2, branches: [_branch(BranchType.explain, 3)]),
      ],
    ),
  ),
  PaperTemplate(
    id: 'monthly_mixed',
    name: 'شهري متنوع',
    note: 'تعريف، وتعليل مع ترك، واختيار، وفراغات',
    build: () => _paper(
      total: 100,
      questions: [
        ExamQuestion(
          marks: 20,
          answer: 4,
          branches: [_branch(BranchType.explain, 5, prompt: 'عرّف ما يأتي')],
        ),
        ExamQuestion(
          marks: 30,
          answer: 3,
          branches: [_branch(BranchType.explain, 4)],
        ),
        ExamQuestion(marks: 20, branches: [_branch(BranchType.choice, 5)]),
        ExamQuestion(
          marks: 30,
          branches: [
            _branch(BranchType.fillBlank, 5),
            _branch(BranchType.trueFalse, 5),
          ],
        ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'final_formal',
    look: true,
    name: 'نهائي أو نصف السنة',
    note: '6 أسئلة والإجابة عن 5، بفرعين لكل سؤال وتواقيع',
    build: () => _paper(
      kind: PaperKind.finalExam,
      total: 100,
      required: 5,
      duration: 'ثلاث ساعات',
      style: PrintStyle(
        border: true,
        signatures: true,
        numbering: QuestionNumbering.long,
      ),
      questions: [
        for (var i = 0; i < 6; i++)
          ExamQuestion(
            branches: [
              _branch(BranchType.free, 1),
              _branch(BranchType.free, 1),
            ],
          ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'choice_twenty',
    name: 'اختيار من متعدد',
    note: '20 فقرة بأربعة خيارات، خمس درجات لكل فقرة',
    build: () => _paper(
      total: 100,
      fontSize: 12,
      style: PrintStyle(minFontSize: 9),
      questions: [
        ExamQuestion(branches: [_branch(BranchType.choice, 20)]),
      ],
    ),
  ),
  PaperTemplate(
    id: 'answer_on_paper',
    look: true,
    name: 'الإجابة على الورقة',
    note: 'أسطر منقطة تحت كل سؤال ودائرة لكل درجة، للمراحل الأولى',
    build: () => _paper(
      total: 40,
      style: PrintStyle(
        border: true,
        headerLook: HeaderLook.strip,
        scoreLook: ScoreLook.ovalsTotal,
        frameColor: 0x2E8B57,
      ),
      questions: [
        ExamQuestion(branches: [_branch(BranchType.explain, 3, lines: 2)]),
        ExamQuestion(branches: [_branch(BranchType.fillBlank, 4)]),
        ExamQuestion(branches: [_branch(BranchType.trueFalse, 5)]),
        ExamQuestion(branches: [_branch(BranchType.free, 1, lines: 4)]),
      ],
    ),
  ),
  PaperTemplate(
    id: 'problems',
    name: 'مسائل ومعادلات',
    note: '5 أسئلة بفرعين لكل سؤال، للرياضيات والفيزياء والكيمياء',
    subjects: const [Subject.math, Subject.physics, Subject.chemistry],
    build: () => _paper(
      subject: Subject.math,
      total: 100,
      questions: [
        for (var i = 0; i < 5; i++)
          ExamQuestion(
            branches: [
              _branch(BranchType.free, 1),
              _branch(BranchType.free, 1),
            ],
          ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'arabic_language',
    name: 'لغة عربية',
    note: 'نص وأسئلته، وقواعد، وأبيات للحفظ، وإنشاء',
    subjects: const [Subject.arabic],
    build: () => _paper(
      subject: Subject.arabic,
      total: 100,
      questions: [
        ExamQuestion(
          marks: 30,
          title: 'اقرأ النص الآتي ثم أجب عن الأسئلة',
          branches: [
            _branch(BranchType.passage, 1, prompt: '-', marks: 0),
            _branch(BranchType.explain, 4, prompt: 'أجب عما يأتي'),
          ],
        ),
        ExamQuestion(
          marks: 30,
          branches: [
            _branch(BranchType.explain, 3, prompt: 'أعرب ما تحته خط'),
            _branch(BranchType.explain, 3, prompt: 'استخرج مما يأتي'),
          ],
        ),
        ExamQuestion(
          marks: 20,
          branches: [_branch(BranchType.poem, 3, prompt: 'أكمل الأبيات')],
        ),
        ExamQuestion(
          marks: 20,
          branches: [
            Branch(items: [Question(text: 'اكتب في أحد الموضوعين الآتيين')])
              ..items.addAll(_blank(2)),
          ],
        ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'islamic',
    name: 'تربية إسلامية',
    note: 'آيات ومعانيها، وحديث للحفظ، وتعليل، وفراغات',
    subjects: const [Subject.islamic],
    build: () => _paper(
      subject: Subject.islamic,
      total: 100,
      questions: [
        ExamQuestion(
          marks: 30,
          title: 'اقرأ الآيات الكريمة الآتية ثم أجب عما يليها',
          branches: [
            _branch(BranchType.passage, 1, prompt: '-', marks: 0),
            _branch(BranchType.explain, 4, prompt: 'اكتب معاني الكلمات'),
            _branch(
              BranchType.explain,
              2,
              prompt: 'اذكر اثنين مما ترشد إليه الآيات',
            ),
          ],
        ),
        ExamQuestion(
          marks: 20,
          branches: [
            Branch(
              answerLines: 3,
              items: [Question(text: 'اكتب حديثاً نبوياً شريفاً عن: ')],
            ),
          ],
        ),
        ExamQuestion(
          marks: 30,
          answer: 3,
          branches: [_branch(BranchType.explain, 4)],
        ),
        ExamQuestion(marks: 20, branches: [_branch(BranchType.fillBlank, 5)]),
      ],
    ),
  ),
  PaperTemplate(
    id: 'primary',
    name: 'ابتدائية بخط كبير',
    note: 'خط 20 وأسئلة قصيرة: صح وخطأ وفراغات، والحل على الورقة',
    look: true,
    build: () => _paper(
      total: 10,
      fontSize: 20,
      style: PrintStyle(
        font: PrintFont.naskh,
        border: true,
        headerLook: HeaderLook.strip,
        scoreLook: ScoreLook.ovals,
        frameColor: 0x2E75B6,
        minFontSize: 14,
        pageNumbers: false,
      ),
      questions: [
        ExamQuestion(marks: 3, branches: [_branch(BranchType.trueFalse, 3)]),
        ExamQuestion(marks: 4, branches: [_branch(BranchType.fillBlank, 4)]),
        ExamQuestion(
          marks: 3,
          branches: [_branch(BranchType.explain, 1, lines: 2, prompt: 'أجب')],
        ),
      ],
    ),
  ),
  PaperTemplate(
    id: 'review',
    name: 'ورقة مراجعة',
    note: 'تعاريف وتعليلات واختيار ومسائل، بلا درجات ولا سطر اسم',
    look: true,
    build: () => _paper(
      kind: PaperKind.review,
      style: PrintStyle(studentLine: false),
      questions: [
        ExamQuestion(
          branches: [_branch(BranchType.explain, 6, prompt: 'عرّف ما يأتي')],
        ),
        ExamQuestion(branches: [_branch(BranchType.explain, 6)]),
        ExamQuestion(branches: [_branch(BranchType.choice, 5)]),
        ExamQuestion(branches: [_branch(BranchType.problem, 3)]),
      ],
    ),
  ),
];
