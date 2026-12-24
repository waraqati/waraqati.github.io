import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'image_files.dart';

ImageFiles openImageFiles() => _BrowserImages();

class _BrowserImages implements ImageFiles {
  static const String _table = 'images';
  Future<IDBDatabase>? _opened;

  static Future<JSAny?> _done(IDBRequest request) {
    final result = Completer<JSAny?>();
    request
      ..onsuccess = ((Event _) => result.complete(request.result)).toJS
      ..onerror = ((Event _) => result.completeError(
        StateError(request.error?.message ?? 'indexedDB'),
      )).toJS;
    return result.future;
  }

  Future<IDBDatabase> _open() async {
    try {
      return await (_opened ??= _connect());
    } on Object {
      _opened = null;
      rethrow;
    }
  }

  static Future<IDBDatabase> _connect() async {
    final request = window.indexedDB.open('waraqati_images', 1);
    request.onupgradeneeded = ((Event _) {
      (request.result! as IDBDatabase).createObjectStore(_table);
    }).toJS;
    return (await _done(request))! as IDBDatabase;
  }

  Future<JSAny?> _run(
    String mode,
    IDBRequest Function(IDBObjectStore table) action,
  ) async {
    final base = await _open();
    final job = base.transaction(_table.toJS, mode);
    final finished = Completer<void>();
    void fail(Event _) {
      if (!finished.isCompleted) {
        finished.completeError(StateError(job.error?.message ?? 'indexedDB'));
      }
    }

    job
      ..oncomplete = ((Event _) {
        if (!finished.isCompleted) finished.complete();
      }).toJS
      ..onabort = fail.toJS
      ..onerror = fail.toJS;
    final result = _done(action(job.objectStore(_table)));
    // امتلاء المساحة يظهر عند إنهاء العملية لا عند طلبها.
    await finished.future;
    return result;
  }

  @override
  Future<void> put(String id, Uint8List bytes) =>
      _run('readwrite', (t) => t.put(bytes.toJS, id.toJS));

  @override
  Future<Uint8List?> get(String id) async {
    final value = await _run('readonly', (t) => t.get(id.toJS));
    return value.isA<JSUint8Array>() ? (value! as JSUint8Array).toDart : null;
  }

  @override
  Future<List<String>> ids() async {
    final keys = await _run('readonly', (t) => t.getAllKeys());
    return [
      for (final key in (keys! as JSArray<JSAny?>).toDart)
        if (key.isA<JSString>()) (key! as JSString).toDart,
    ];
  }

  @override
  Future<void> remove(String id) => _run('readwrite', (t) => t.delete(id.toJS));
}
