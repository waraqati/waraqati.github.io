import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';

/// يحوّل صفحات PDF إلى صور. يُستبدل في الاختبارات، فلا قارئ PDF فيها.
@visibleForTesting
Stream<ui.Image> Function(Uint8List bytes, double dpi)? debugRaster;

Future<List<ui.Image>> rasterPages(
  Uint8List bytes, {
  required double dpi,
  required bool Function() stale,
}) async {
  final images = <ui.Image>[];
  final custom = debugRaster;
  final pages = custom != null
      ? custom(bytes, dpi)
      : Printing.raster(bytes, dpi: dpi).asyncMap((page) => page.toImage());
  // بعض الأجهزة لا ترد إطلاقاً، فالمهلة تمنع انتظاراً بلا نهاية.
  await for (final image in pages.timeout(const Duration(seconds: 20))) {
    images.add(image);
    if (stale()) break;
  }
  return images;
}
