/// جدول داخل السؤال، تحت نص فقرته. كل الصفوف بعدد الأعمدة نفسه.
class ExamTable {
  ExamTable(this.cells, {this.headerRow = true});

  factory ExamTable.empty({int rows = 3, int columns = 3}) => ExamTable([
    for (var r = 0; r < rows; r++) List.filled(columns, '', growable: true),
  ]);

  static ExamTable? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final cells = json['cells'];
    if (cells is! List) return null;
    final rows = [
      for (final row in cells.whereType<List<dynamic>>())
        [for (final cell in row) cell is String ? cell : ''],
    ];
    if (rows.isEmpty) return null;
    return ExamTable(rows, headerRow: json['headerRow'] != false)..resize(
      rows: rows.length,
      columns: rows.fold<int>(0, (n, r) => r.length > n ? r.length : n),
    );
  }

  static const int minRows = 1;
  static const int maxRows = 20;
  static const int minColumns = 2;
  static const int maxColumns = 8;

  final List<List<String>> cells;
  bool headerRow;

  int get rows => cells.length;
  int get columns => cells.first.length;

  /// يزيد أو ينقص من النهاية، وما كُتب في الباقي يبقى.
  void resize({int? rows, int? columns}) {
    final r = (rows ?? this.rows).clamp(minRows, maxRows);
    final c = (columns ?? this.columns).clamp(minColumns, maxColumns);
    while (cells.length < r) {
      cells.add([]);
    }
    cells.length = r;
    for (final row in cells) {
      while (row.length < c) {
        row.add('');
      }
      row.length = c;
    }
  }

  ExamTable copy() => ExamTable([
    for (final row in cells) [...row],
  ], headerRow: headerRow);

  Map<String, dynamic> toJson() => {
    'cells': cells,
    if (!headerRow) 'headerRow': false,
  };
}
