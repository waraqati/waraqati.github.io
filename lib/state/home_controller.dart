import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_info.dart';

enum PaperSort {
  newest('الأحدث'),
  oldest('الأقدم'),
  title('الاسم');

  const PaperSort(this.label);
  final String label;
}

/// حالة الشاشة الرئيسية. قائمة الأوراق نفسها تُضاف في المرحلة 2.
class HomeController extends ChangeNotifier {
  HomeController(this._prefs) {
    final saved = _prefs.getString(_sortKey);
    _sort = PaperSort.values.firstWhere(
      (s) => s.name == saved,
      orElse: () => PaperSort.newest,
    );
  }

  static const String _sortKey = '${AppInfo.storagePrefix}home_sort';

  final SharedPreferences _prefs;
  late PaperSort _sort;

  PaperSort get sort => _sort;

  void setSort(PaperSort value) {
    if (value == _sort) return;
    _sort = value;
    notifyListeners();
    _prefs.setString(_sortKey, value.name);
  }
}
