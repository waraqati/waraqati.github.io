import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/arabic_shaper.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';

/// النص كما يُرى من اليسار إلى اليمين، بالحروف الأصلية.
String visual(String text, {bool rtl = true}) {
  final clusters = shape([(text, 0)]);
  resolveDirections(clusters, rtl: rtl);
  return String.fromCharCodes([
    for (final c in visualOrder(clusters))
      c.rune == c.original ? displayRune(c) : c.original,
  ]);
}

List<int> forms(String text) => [
  for (final c in shape([(text, 0)])) c.rune,
];

ExamDraft paperOf(int questions, {double size = 14, bool onePage = true}) =>
    ExamDraft(
      title: 'اختبار',
      subject: Subject.physics,
      kind: PaperKind.monthly,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      fontSize: size,
      onePage: onePage,
      questions: [
        for (var i = 0; i < questions; i++)
          ExamQuestion(
            marks: 10,
            branches: [
              Branch(
                type: BranchType.explain,
                items: [
                  for (var n = 0; n < 4; n++)
                    Question(text: 'يندفع الراكب إلى الأمام عند التوقف فجأة.'),
                ],
              ),
            ],
          ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('وصل الحروف', () {
    test('ابتدائي ووسطي ونهائي ومنفصل', () {
      expect(forms('ببب'), [0xFE91, 0xFE92, 0xFE90]);
      expect(forms('ب'), [0xFE8F]);
      expect(forms('دب'), [0xFEA9, 0xFE8F]);
    });

    test('لام ألف', () {
      expect(forms('لا'), [0xFEFB]);
      expect(forms('بلا'), [0xFE91, 0xFEFC]);
      expect(forms('الأ'), [0xFE8D, 0xFEF7]);
    });

    test('التشكيل لا يقطع الوصل، والشدّة تسبق الحركة', () {
      final word = shape([('بَّب', 0)]);
      expect(word.map((c) => c.rune), [0xFE91, 0xFE90]);
      expect(word.first.marks.map((m) => m.$1), [0x651, 0x64E]);
    });
  });

  group('الاتجاه', () {
    test('عبارة إنكليزية داخل نص عربي لا تنعكس كلماتها', () {
      expect(visual('قال good morning لهم'), 'مهل good morning لاق');
    });

    test('العدد مع وحدته', () {
      expect(visual('أ) 100 m'), '100 m (أ');
      expect(visual('س 9.8 m/s²'), '9.8 m/s² س');
      expect(visual('كتلته 5 كغم'), 'مغك 5 هتلتك');
    });

    test('الإشارة السالبة قبل العدد وشرطة الترقيم بعده', () {
      expect(visual('ب -39 ج'), 'ج -39 ب');
      expect(visual('1-'), '-1');
    });

    test('الأقواس تنقلب مع العربي وتبقى مع الإنكليزي', () {
      expect(visual('(صح)'), '(حص)');
      expect(visual('الواط (W).'), '.(W) طاولا');
    });

    test('جملة إنكليزية بقاعدة يسارية', () {
      expect(visual('Class: أب (go).', rtl: false), 'Class: بأ (go).');
    });
  });

  group('الورقة', () {
    test('تصغير الخط حتى صفحة واحدة دون النزول عن الحد', () async {
      final files = await PdfFontFiles.load();
      final short = await buildPaperPdf(paperOf(3), files);
      expect((short.pages, short.fontSize), (1, 14));

      final medium = await buildPaperPdf(paperOf(6), files);
      expect(medium.pages, 1);
      expect(medium.fontSize, lessThan(14));
      expect(medium.fontSize, greaterThanOrEqualTo(11));

      final long = await buildPaperPdf(paperOf(14), files);
      expect(long.pages, greaterThan(1));
      expect(long.fontSize, greaterThanOrEqualTo(11));
    });

    test('إيقاف «صفحة واحدة» يُبقي حجم المدرس', () async {
      final pdf = await buildPaperPdf(
        paperOf(6, onePage: false),
        await PdfFontFiles.load(),
      );
      expect(pdf.pages, 2);
      expect(pdf.fontSize, 14);
    });

    test('ورقة فارغة ونص أطول من صفحة لا يسببان خطأ', () async {
      final files = await PdfFontFiles.load();
      final empty = paperOf(0)..questions = [ExamQuestion()];
      expect((await buildPaperPdf(empty, files)).pages, 1);

      final huge = paperOf(0)
        ..questions = [
          ExamQuestion(
            branches: [
              Branch(items: [Question(text: 'كلمة ' * 3000)]),
            ],
          ),
          ExamQuestion(
            branches: [
              Branch(
                type: BranchType.problem,
                items: [Question(text: 'س' * 2000)],
              ),
            ],
          ),
        ];
      expect((await buildPaperPdf(huge, files)).pages, greaterThan(2));
    });

    test('أجزاء بخطوط مختلفة في الورقة نفسها', () async {
      final paper = paperOf(1);
      paper.questions.first.title =
          'نص [[@amiri:قَوْلُهُ]] [[@naskh:**نسخ**]] [[@tajawal:تجوال A]]';
      final pdf = await buildPaperPdf(
        paper,
        await PdfFontFiles.forPaper(paper),
      );
      expect(pdf.missing, isEmpty);
      final plain = paperOf(1);
      final one = await buildPaperPdf(
        plain,
        await PdfFontFiles.forPaper(plain),
      );
      // الخط الإضافي يدخل الملف عند استعماله فقط.
      expect(pdf.bytes.length, greaterThan(one.bytes.length + 2000));
    });

    test('الرمز غير المدعوم يُبلَّغ عنه', () async {
      final paper = paperOf(1);
      paper.questions.first.title = 'سؤال 漢';
      final pdf = await buildPaperPdf(paper, await PdfFontFiles.load());
      expect(pdf.missing, {'漢'});
    });

    test('كل خط وكل خيار يخرج ورقة بلا رموز ناقصة', () async {
      for (final font in PrintFont.values) {
        final files = await PdfFontFiles.load(font);
        for (final on in [true, false]) {
          final paper = paperOf(3)
            ..style = PrintStyle(
              font: font,
              boldAll: on,
              arabicDigits: on,
              numbering: on ? QuestionNumbering.long : QuestionNumbering.short,
              shadedTitles: on,
              separators: on,
              border: on,
              basmala: on,
              header: on,
              studentLine: on,
              signatures: on,
            );
          paper.questions.first.branches.first.items.first.text =
              'تُزيَّتُ الأجزاءُ لا تُترَكُ جافّةً، ثمَّ v = 20 m/s';
          final pdf = await buildPaperPdf(paper, files);
          expect(pdf.missing, isEmpty, reason: font.name);
          expect(pdf.pages, 1, reason: font.name);
        }
      }
    });

    test('أصغر خط يتبع اختيار المدرس', () async {
      final paper = paperOf(8)..style = PrintStyle(minFontSize: 8);
      final pdf = await buildPaperPdf(paper, await PdfFontFiles.load());
      expect(pdf.pages, 1);
      expect(pdf.fontSize, lessThan(11));
    });
  });
}
