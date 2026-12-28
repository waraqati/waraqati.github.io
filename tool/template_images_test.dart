// يجدّد صور القوالب بعد أي تغيير فيها أو في الطباعة:
//   flutter test tool/template_images_test.dart
//   for f in build/templates/*.pdf; do n=$(basename $f .pdf);
//     pdftoppm -r 62 -png -singlefile $f build/templates/$n;
//     # أو أي أداة تقلل الألوان:
//     convert build/templates/$n.png -colors 32 assets/templates/$n.png; done
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/paper_look.dart';
import 'package:waraqati/models/paper_templates.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('صور القوالب', () async {
    Directory('build/templates').createSync(recursive: true);
    for (final template in paperTemplates) {
      final paper = template.build()..grade = 'الثالث المتوسط';
      final pdf = await buildPaperPdf(
        paper,
        await PdfFontFiles.forPaper(paper),
        draft: true,
      );
      File('build/templates/${template.id}.pdf').writeAsBytesSync(pdf.bytes);
    }
  });

  // الناتج إلى assets/looks بالطريقة نفسها.
  test('صور الأنماط', () async {
    Directory('build/looks').createSync(recursive: true);
    Branch branch(BranchType type, List<String> items) => Branch(
      type: type,
      items: [for (final text in items) Question(text: text)],
    );
    for (final look in PaperLook.values) {
      final english = look == PaperLook.english;
      final paper = ExamDraft(
        title: '',
        subject: english ? Subject.english : Subject.science,
        kind: PaperKind.monthly,
        grade: 'الثالث المتوسط',
        school: english ? '' : 'متوسطة النخيل',
        total: 100,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        questions: english
            ? [
                ExamQuestion(
                  title: 'Answer the following questions:-',
                  branches: [
                    Branch(
                      type: BranchType.explain,
                      prompt: '-',
                      answerLines: 1,
                      items: [
                        for (final text in const [
                          'Where do you live?',
                          'What is your favourite subject?',
                          'How do you go to school?',
                          'When do you get up?',
                        ])
                          Question(text: text),
                      ],
                    ),
                  ],
                ),
                ExamQuestion(
                  branches: [
                    branch(BranchType.trueFalse, const [
                      'Basra is a big city.',
                      'Fish live on trees.',
                      'The sun is hot.',
                    ]),
                  ],
                ),
              ]
            : [
                ExamQuestion(
                  branches: [
                    branch(BranchType.explain, const [
                      'يطفو الخشب فوق الماء',
                      'تُصنع أسلاك الكهرباء من النحاس',
                      'يتمدد الحديد في الصيف',
                    ]),
                  ],
                ),
                ExamQuestion(
                  branches: [
                    branch(BranchType.fillBlank, const [
                      'أقرب كوكب إلى الشمس هو ........',
                      'تُقاس القوة بوحدة ........',
                    ]),
                    branch(BranchType.trueFalse, const [
                      'الماء مركب كيميائي',
                      'الصوت ينتقل في الفراغ',
                    ]),
                  ],
                ),
                ExamQuestion(
                  branches: [
                    Branch(
                      items: [Question(text: 'ما الفرق بين الكتلة والوزن؟')],
                    ),
                  ],
                ),
              ],
      );
      look.apply(paper);
      final pdf = await buildPaperPdf(
        paper,
        await PdfFontFiles.forPaper(paper),
      );
      File('build/looks/${look.name}.pdf').writeAsBytesSync(pdf.bytes);
    }
  });
}
