import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../app/ui_lang.dart';
import '../models/exam_table.dart';
import '../widgets/bound_field.dart';
import '../widgets/centered_body.dart';
import '../widgets/rich_label.dart';

/// ما اختاره المدرس: الجدول ومكانه. [table] null يعني حذفه.
class TableChoice {
  const TableChoice(this.table, {this.separate = false});

  final ExamTable? table;

  /// فرع مستقل بدرجته، لا داخل السؤال.
  final bool separate;
}

/// عدد الصفوف والأعمدة ثم الكتابة في الخانات. تعيد [TableChoice] أو null.
class TableScreen extends StatefulWidget {
  const TableScreen({super.key, this.initial, this.askPlace = false});

  final ExamTable? initial;

  /// يسأل: داخل السؤال أم فرع مستقل.
  final bool askPlace;

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  late final ExamTable _table = widget.initial?.copy() ?? ExamTable.empty();
  bool _separate = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(say('جدول', 'Table')),
      actions: [
        if (widget.initial != null)
          IconButton(
            tooltip: say('حذف الجدول', 'Delete table'),
            onPressed: () => Navigator.of(context).pop(const TableChoice(null)),
            icon: const Icon(Icons.delete_outline),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: FilledButton(
            onPressed: () =>
                Navigator.of(context)
                    .pop(TableChoice(_table, separate: _separate)),
            child: Text(
              widget.initial == null
                  ? say('إدراج', 'Insert')
                  : say('تم', 'Done'),
            ),
          ),
        ),
      ],
    ),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        CenteredBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.askPlace) ...[
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(say('داخل السؤال', 'Inside question')),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(say('فرع مستقل', 'Separate part')),
                    ),
                  ],
                  selected: {_separate},
                  onSelectionChanged: (v) =>
                      setState(() => _separate = v.first),
                ),
                const SizedBox(height: 12),
              ],
              _count(
                say('الصفوف', 'Rows'),
                _table.rows,
                ExamTable.minRows,
                ExamTable.maxRows,
                (v) => _table.resize(rows: v),
              ),
              const SizedBox(height: 8),
              _count(
                say('الأعمدة', 'Columns'),
                _table.columns,
                ExamTable.minColumns,
                ExamTable.maxColumns,
                (v) => _table.resize(columns: v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(say('الصف الأول عناوين', 'First row is a heading')),
                value: _table.headerRow,
                onChanged: (v) => setState(() => _table.headerRow = v),
              ),
              const SizedBox(height: 8),
              _grid(),
              const SizedBox(height: 10),
              Text(
                say(
                  'الخانة الفارغة تُطبع فارغة ليكتب فيها الطالب',
                  'Empty cells print empty for the student to fill',
                ),
                style: TextStyle(fontSize: 14, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _grid() => LayoutBuilder(
    builder: (context, box) {
      final width = ((box.maxWidth - 2) / _table.columns).clamp(92.0, 400.0);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          border: TableBorder.all(
            color: AppColors.line,
            width: 1.4,
            borderRadius: BorderRadius.circular(14),
          ),
          defaultColumnWidth: FixedColumnWidth(width),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            for (var r = 0; r < _table.rows; r++)
              TableRow(
                decoration: BoxDecoration(
                  color: r == 0 && _table.headerRow
                      ? Color.lerp(AppColors.surface, accentOf(context), 0.14)
                      : AppColors.surface,
                ),
                children: [
                  for (var c = 0; c < _table.columns; c++)
                    Padding(
                      key: ValueKey('cell$r.$c'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: BoundField(
                        value: _table.cells[r][c],
                        multiline: true,
                        rich: true,
                        onChanged: (v) => _table.cells[r][c] = v,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          color: AppColors.ink,
                          fontWeight: r == 0 && _table.headerRow
                              ? FontWeight.w700
                              : null,
                        ),
                        decoration: bareDecoration(
                          r == 0 && _table.headerRow
                              ? say('عنوان', 'Heading')
                              : '',
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
    },
  );

  Widget _count(
    String title,
    int value,
    int min,
    int max,
    ValueChanged<int> set,
  ) => Row(
    children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
      IconButton.filledTonal(
        tooltip: '${say('إنقاص', 'Decrease')} $title',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value > min ? () => setState(() => set(value - 1)) : null,
        icon: const Icon(Icons.remove),
      ),
      SizedBox(
        width: 52,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton.filledTonal(
        tooltip: '${say('زيادة', 'Increase')} $title',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: value < max ? () => setState(() => set(value + 1)) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// الجدول داخل السؤال كما يُرى أثناء التحرير. لمسه يفتح تعديله.
class TablePreview extends StatelessWidget {
  const TablePreview(this.table, {super.key});

  final ExamTable table;

  @override
  Widget build(BuildContext context) => Table(
    border: TableBorder.all(
      color: AppColors.muted.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(8),
    ),
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    children: [
      for (final (r, row) in table.cells.indexed)
        TableRow(
          decoration: BoxDecoration(
            color: r == 0 && table.headerRow
                ? Color.lerp(AppColors.surface, accentOf(context), 0.14)
                : AppColors.surface,
          ),
          children: [
            for (final cell in row)
              Container(
                constraints: const BoxConstraints(minHeight: 32),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(4),
                child: RichLabel(
                  cell,
                  style: TextStyle(fontSize: 14, color: AppColors.ink),
                ),
              ),
          ],
        ),
    ],
  );
}
