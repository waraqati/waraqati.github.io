import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as codec;

import '../models/exam.dart';
import 'image_files.dart';
import 'image_files_io.dart'
    if (dart.library.js_interop) 'image_files_web.dart';

/// صور الأوراق: تصغيرها وحفظها وقراءتها.
abstract final class PaperImages {
  /// يُستبدل في الاختبارات.
  static ImageFiles files = openImageFiles();

  static const int _keptInMemory = 24;
  static final Map<String, Uint8List> _memory = {};

  /// يكفي طباعة واضحة بعرض الورقة كله.
  static const int _longest = 1500;

  /// يصغّر الصورة ويحفظها. يرمي [FormatException] إن لم تكن صورة مفهومة.
  static Future<ExamImage> add(Uint8List raw) async {
    final (jpg, ratio) = await _prepare(raw);
    final id = newId();
    await files.put(id, jpg);
    _remember(id, jpg);
    return ExamImage(id: id, ratio: ratio);
  }

  /// يحفظ رسماً جاهزاً، مثل الأشكال الهندسية.
  static Future<(String id, double ratio)> addDrawing(ui.Image drawing) async {
    final (width, height) = (drawing.width, drawing.height);
    final pixels = await drawing.toByteData();
    drawing.dispose();
    if (pixels == null) throw const FormatException('ليست صورة');
    final jpg = await compute(_encode, (pixels.buffer, width, height));
    final id = newId();
    await files.put(id, jpg);
    _remember(id, jpg);
    return (id, height / width);
  }

  /// صورة جاءت من حساب المدرس بمعرّفها نفسه.
  static Future<void> restore(String id, Uint8List jpg) async {
    await files.put(id, jpg);
    _remember(id, jpg);
  }

  static Uint8List? cached(String id) => _memory[id];

  /// null إن لم تكن الصورة على هذا الجهاز.
  static Future<Uint8List?> load(String id) async {
    final ready = _memory[id];
    if (ready != null) return ready;
    try {
      final bytes = await files.get(id);
      if (bytes != null) _remember(id, bytes);
      return bytes;
    } on Object catch (error) {
      debugPrint('image failed: $error');
      return null;
    }
  }

  static void _remember(String id, Uint8List bytes) {
    if (_memory.length >= _keptInMemory) _memory.remove(_memory.keys.first);
    _memory[id] = bytes;
  }

  /// يحذف صوراً لا تستعملها أي ورقة. يُستدعى عند فتح التطبيق فقط، لأن
  /// التراجع قد يعيد صورة محذوفة ما دامت الورقة مفتوحة.
  static Future<void> clean(Set<String> used) async {
    try {
      for (final id in await files.ids()) {
        if (!used.contains(id)) await files.remove(id);
      }
    } on Object catch (error) {
      debugPrint('image cleaning failed: $error');
    }
  }

  static Future<(Uint8List, double)> _prepare(Uint8List raw) async {
    final ui.Image source;
    try {
      // قارئ النظام يصحّح اتجاه صور الكاميرا ويفهم أنواعاً أكثر.
      final codec = await ui.instantiateImageCodec(raw);
      source = (await codec.getNextFrame()).image;
      codec.dispose();
    } on Object {
      throw const FormatException('ليست صورة');
    }
    final scale = math.min(1, _longest / math.max(source.width, source.height));
    final width = math.max(1, (source.width * scale).round());
    final height = math.max(1, (source.height * scale).round());
    final area = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      // الشفاف يصير أبيض كالورقة، لا أسود.
      ..drawRect(area, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
      ..drawImageRect(
        source,
        ui.Rect.fromLTWH(
          0,
          0,
          source.width.toDouble(),
          source.height.toDouble(),
        ),
        area,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    final picture = recorder.endRecording();
    final small = await picture.toImage(width, height);
    final pixels = await small.toByteData();
    picture.dispose();
    small.dispose();
    source.dispose();
    if (pixels == null) throw const FormatException('ليست صورة');
    final jpg = await compute(_encode, (pixels.buffer, width, height));
    return (jpg, height / width);
  }

  static Uint8List _encode((ByteBuffer, int, int) job) => codec.encodeJpg(
    codec.Image.fromBytes(
      width: job.$2,
      height: job.$3,
      bytes: job.$1,
      numChannels: 4,
    ),
    quality: 86,
  );
}
