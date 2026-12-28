import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:waraqati/math/equation_names.dart';
import 'package:waraqati/math/equations.dart';
import 'package:waraqati/models/exam.dart';
import 'package:waraqati/models/print_style.dart';
import 'package:waraqati/models/rich_text.dart';
import 'package:waraqati/models/subject.dart';
import 'package:waraqati/shapes/geo_shape.dart';
import 'package:waraqati/shapes/shape_painter.dart';

void main() {
  test('كل شكل يُرسم بحدود معقولة وتُحفظ كتابته', () {
    for (final kind in ShapeKind.values) {
      final shape = GeoShape(
        kind,
        points: List.filled(kind.points, 'A'),
        sides: List.filled(kind.sides, '12 cm'),
        shaded: true,
        start: -5,
        step: 2,
      );
      final bounds = ShapeDrawing(shape).bounds;
      expect(bounds.isFinite, isTrue, reason: kind.name);
      expect(bounds.longestSide, inInclusiveRange(60, 230), reason: kind.name);
      final back = GeoShape.fromJson(jsonDecode(jsonEncode(shape.toJson())))!;
      expect(back.toJson(), shape.toJson());
    }
    expect(GeoShape.fromJson({'kind': 'غير معروف'}), isNull);
    expect(GeoShape.fromJson(null), isNull);
  });

  test('الشكل يبقى مع صورته عند تغيير حجمها', () {
    final image = ExamImage(
      id: 'a',
      ratio: 1,
      shape: const GeoShape(ShapeKind.cube, sides: ['5', '', '']),
    );
    final back = ExamImage.fromJson(
      jsonDecode(jsonEncode(image.copy(width: 0.5).toJson())),
    )!;
    expect(back.shape!.kind, ShapeKind.cube);
    expect(back.shape!.sides.first, '5');
  });

  test('كل خط طباعة يُعرف داخل النص', () {
    for (final font in PrintFont.values) {
      final parse = RichParse('[[@${font.name}:نص]]');
      expect(parse.isMarker.where((m) => !m).length, 2, reason: font.name);
    }
  });

  test('تغيير اللغة يغيّر الاسم التلقائي فقط ويزيل البسملة', () {
    final paper = ExamDraft(
      title: ExamDraft.defaultTitle(Subject.physics, PaperKind.monthly, false),
      subject: Subject.physics,
      kind: PaperKind.monthly,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      questions: [ExamQuestion()],
      style: PrintStyle(basmala: true),
    );
    paper.retitle(() => paper.language = 'en');
    expect(paper.english, isTrue);
    expect(paper.title, isNot(contains(RegExp('[ء-ي]'))));
    expect(paper.style.basmala, isFalse);
    paper.title = 'امتحاني';
    paper.retitle(() => paper.language = 'ar');
    expect(paper.title, 'امتحاني');
  });

  test('لكل اسم في لوحات المعادلات مقابل إنكليزي', () {
    final arabic = RegExp('[ء-ي]');
    for (final subject in Subject.values) {
      for (final chemistry in [true, false]) {
        for (final palette in palettesFor(subject, chemistry: chemistry)) {
          for (final name in [
            palette.title,
            for (final key in palette.keys) ?key.name,
          ]) {
            if (arabic.hasMatch(name)) {
              expect(mathNamesEnglish, contains(name));
            }
          }
        }
      }
    }
  });
}
