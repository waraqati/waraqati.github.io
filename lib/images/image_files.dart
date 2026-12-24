import 'dart:typed_data';

/// تخزين الصور خارج ملف الورقة: ملفات على الجهاز، أو قاعدة بيانات المتصفح.
abstract interface class ImageFiles {
  Future<void> put(String id, Uint8List bytes);
  Future<Uint8List?> get(String id);
  Future<List<String>> ids();
  Future<void> remove(String id);
}
