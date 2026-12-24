import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waraqati/math/equations.dart';
import 'package:waraqati/math/math_layout.dart';
import 'package:waraqati/math/math_parser.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/rich_text.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/pdf/paper_pdf.dart';
import 'package:waraqati/pdf/pdf_fonts.dart';
import 'package:waraqati/screens/equation_screen.dart';
import 'package:waraqati/widgets/rich_controller.dart';

class _Fixed implements MathMeasure {
  @override
  double symbols(String text, double size) => text.length * size * 0.5;
  @override
  double words(String text, double size) => text.length * size * 0.5;
}

List<MathNode> nodes(String s) => (parseMath(s) as MathRow).children;

TextEditingValue at(String text, int start, [int? end]) => TextEditingValue(
  text: text,
  selection: TextSelection(baseOffset: start, extentOffset: end ?? start),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('البنية', () {
    expect(nodes('{a|b}').single, isA<MathFraction>());
    expect((nodes('x^{2}_{1}').single as MathScript).sub, isNotNull);
    expect(nodes('mvec{a}').last, isA<MathAccent>());
    final matrix = nodes('mat{1,2;3,4}').single as MathTable;
    expect(matrix.rows.map((r) => r.length), [2, 2]);
    // «mg» في القانون متغيران، وبعد العدد وحدة.
    expect(nodes('w = mg').length, nodes('w = ab').length);
    expect((nodes('5 mg').last as MathSymbol).text, 'mg');
    expect((nodes('\u2206').single as MathSymbol).text, 'Δ');
    expect((nodes('3,5').single as MathSymbol).text, '3,5');
  });

  test('الكيمياء: الأدلة والشحنات والمعاملات', () {
    final sulphate = nodes('c:SO4^2-').single as MathScript;
    expect((sulphate.sub! as MathSymbol).text, '4');
    expect((sulphate.sup! as MathSymbol).text, '2−');
    final water = nodes('c:2H2O');
    expect((water.first as MathSymbol).text, '2');
    expect(nodes('c:Ca(OH)2').last, isA<MathScript>());
    // خارج وضع الكيمياء لا تنزل الأعداد.
    expect(nodes('H2').whereType<MathScript>(), isEmpty);
  });

  test('لا نص يوقف القراءة أو الرسم', () {
    final random = Random(3);
    const alphabet = [
      '{',
      '}',
      '|',
      '^',
      '_',
      '√',
      '∛',
      '(',
      ')',
      '[',
      ']',
      ',',
      ';',
      'a',
      'x', //
      '2', '7', ' ', '=', '-', '→', '∑', '∫', 'lim', 'vec{', 'mat{', 'sys{',
      'root{', 'abs{', 'c:', 'س', 'المسافة', '⇌', '.', '/',
    ];
    final layout = MathLayout(_Fixed(), showSlots: true);
    for (var i = 0; i < 4000; i++) {
      final source = [
        for (var n = random.nextInt(14); n >= 0; n--)
          alphabet[random.nextInt(alphabet.length)],
      ].join();
      final box = layout.equation(source, 20);
      expect(box.width.isFinite && box.height.isFinite, isTrue, reason: source);
    }
  });

  test('كل زر في كل لوحة يُقرأ ويُرسم', () {
    final layout = MathLayout(_Fixed(), showSlots: true);
    for (final subject in Subject.values) {
      for (final chemistry in [true, false]) {
        for (final p in palettesFor(subject, chemistry: chemistry)) {
          for (final key in p.keys) {
            for (final s in [key.insert, key.show ?? key.insert]) {
              expect(layout.equation(s, 20).width, greaterThan(0), reason: s);
            }
          }
        }
      }
    }
  });

  test('كل القوانين الجاهزة تُطبع بلا رموز ناقصة', () async {
    final paper = ExamDraft(
      title: '',
      subject: Subject.math,
      kind: PaperKind.daily,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      questions: [
        ExamQuestion(
          branches: [
            Branch(
              type: BranchType.problem,
              items: [
                for (final chemistry in [true, false])
                  for (final p in palettesFor(
                    Subject.math,
                    chemistry: chemistry,
                  ))
                    for (final key in p.keys)
                      Question(
                        text: 'جد ${wrapEquation(key.show ?? key.insert)} الآن',
                      ),
              ],
            ),
          ],
        ),
      ],
    );
    final pdf = await buildPaperPdf(paper, await PdfFontFiles.load());
    expect(pdf.missing, isEmpty);
    expect(pdf.pages, greaterThan(3));
  });

  test('الإدراج يضع المؤشر في الخانة، والتالي ينتقل', () {
    var v = EquationInput.insert(at('v = ', 4), '{|}');
    expect((v.text, v.selection.baseOffset), ('v = {|}', 5));
    v = EquationInput.next(v);
    expect(v.selection.baseOffset, 6);
    v = EquationInput.next(v);
    expect(v.selection.baseOffset, 7);
    // النص المحدد يصير بسطاً.
    v = EquationInput.insert(at('ab', 0, 2), '{|}');
    expect((v.text, v.selection.baseOffset), ('{ab|}', 4));
  });

  group('المعادلة داخل الحقل كتلة واحدة', () {
    const text = 'جد ⟦{a|b}⟧ الآن';
    final (from, to, _) = equationsIn(text).single;

    test('المؤشر لا يقف في وسطها', () {
      final c = RichController(text: text)..value = at(text, from);
      c.value = at(text, from + 1);
      expect(c.selection.baseOffset, to);
      c.value = at(text, to - 1);
      expect(c.selection.baseOffset, from);
      c.dispose();
    });

    test('حذف حرف منها يحذفها كلها', () {
      final after = const WholeEquationFormatter().formatEditUpdate(
        at(text, to),
        at(text.replaceRange(to - 1, to, ''), to - 1),
      );
      expect(after.text, 'جد  الآن');
      expect(after.selection.baseOffset, from);
      // والكتابة بجانبها لا تمسها.
      final typed = at('${text}x', text.length + 1);
      expect(
        const WholeEquationFormatter().formatEditUpdate(
          at(text, text.length),
          typed,
        ),
        typed,
      );
    });

    test('التنسيق يحيط بها ولا يدخلها', () {
      final edit = restyle(text, 0, from + 2, (s) => s.withBold(true));
      expect(edit.text, '**جد ⟦{a|b}⟧** الآن');
      expect(
        RichParse('أ ⟦a__b__c⟧ ب').styles.any((s) => s.underline),
        isFalse,
      );
    });
  });
}
