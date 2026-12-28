import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';
import '../models/exam.dart';

/// «قوالبي»: أوراق المدرس بلا نصوص أسئلتها، على هذا الجهاز.
class TemplatesStore extends ChangeNotifier {
  TemplatesStore(this._prefs) {
    for (final key in _prefs.getKeys()) {
      if (!key.startsWith(_key)) continue;
      try {
        final paper = ExamDraft.fromJson(
          jsonDecode(_prefs.getString(key)!) as Map<String, dynamic>,
        );
        _all[paper.id] = paper;
      } on Object catch (error) {
        debugPrint('template unreadable: $error');
      }
    }
  }

  static const String _key = '${AppInfo.storagePrefix}template.';

  final SharedPreferences _prefs;
  final Map<String, ExamDraft> _all = {};

  List<ExamDraft> get all =>
      _all.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Future<bool> add(ExamDraft paper) async {
    final template = paper.emptied()..updatedAt = DateTime.now();
    if (!await _write(template)) return false;
    _all[template.id] = template;
    notifyListeners();
    return true;
  }

  Future<bool> rename(ExamDraft template, String name) async {
    final before = template.title;
    template.title = name.trim();
    if (!await _write(template)) {
      template.title = before;
      return false;
    }
    notifyListeners();
    return true;
  }

  Future<void> delete(ExamDraft template) async {
    await _prefs.remove('$_key${template.id}');
    _all.remove(template.id);
    notifyListeners();
  }

  Future<bool> _write(ExamDraft template) async {
    try {
      return await _prefs.setString(
        '$_key${template.id}',
        jsonEncode(template.toJson()),
      );
    } on Object catch (error) {
      debugPrint('template not saved: $error');
      return false;
    }
  }
}
