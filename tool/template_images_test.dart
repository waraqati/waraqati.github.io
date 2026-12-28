// يجدّد صور القوالب بعد أي تغيير فيها أو في الطباعة:
//   flutter test tool/template_images_test.dart
//   for f in build/templates/*.pdf; do n=$(basename $f .pdf);
//     pdftoppm -r 62 -png -singlefile $f build/templates/$n;
//     # أو أي أداة تقلل الألوان:
//     convert build/templates/$n.png -colors 32 assets/templates/$n.png; done
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/models/paper_templates.dart';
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
}
