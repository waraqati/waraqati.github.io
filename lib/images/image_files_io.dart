import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'image_files.dart';

ImageFiles openImageFiles() => _FolderImages();

class _FolderImages implements ImageFiles {
  static Future<Directory> _folder() async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/images').create(recursive: true);
  }

  static Future<File> _file(String id) async =>
      File('${(await _folder()).path}/$id.jpg');

  @override
  Future<void> put(String id, Uint8List bytes) async {
    // يُكتب جانباً ثم يُنقل، فلا يبقى ملف ناقص إن أُغلق التطبيق.
    final file = await _file(id);
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  @override
  Future<Uint8List?> get(String id) async {
    final file = await _file(id);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<List<String>> ids() async => [
    await for (final entry in (await _folder()).list())
      if (entry is File && entry.path.endsWith('.jpg'))
        entry.uri.pathSegments.last.replaceFirst('.jpg', ''),
  ];

  @override
  Future<void> remove(String id) async {
    final file = await _file(id);
    if (await file.exists()) await file.delete();
  }
}
