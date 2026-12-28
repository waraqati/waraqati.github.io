import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ui_lang.dart';
import '../../app/theme.dart';
import '../../images/paper_images.dart';
import '../../images/stored_image.dart';
import '../../models/exam.dart';
import '../../screens/shape_screen.dart';
import '../../screens/table_screen.dart';
import '../../shapes/shape_painter.dart';
import '../../shapes/geo_shape.dart';
import '../../state/paper_editor.dart';
import '../../widgets/notify.dart';
import '../../widgets/pickers.dart';

/// يُستبدل في الاختبارات، فلا معرض صور فيها.
@visibleForTesting
Future<Uint8List?> Function(ImageSource source)? debugPickImage;

Future<Uint8List?> _pick(ImageSource source) async {
  final custom = debugPickImage;
  if (custom != null) return custom(source);
  final file = await ImagePicker().pickImage(source: source);
  return file?.readAsBytes();
}

/// صورة للفقرة [itemId]، أو لآخر فقرة في السؤال الظاهر.
Future<void> addImage(
  BuildContext context,
  PaperEditor editor, {
  String? itemId,
}) async {
  final phone =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final source = phone
      ? await pickOne<ImageSource>(
          context,
          title: say('إضافة صورة', 'Add image'),
          values: const [ImageSource.gallery, ImageSource.camera],
          label: (v) => v == ImageSource.gallery
              ? say('من صور الجهاز', 'From gallery')
              : say('التقاط بالكاميرا', 'Take a photo'),
          current: ImageSource.gallery,
        )
      // الحاسبة تفتح نافذة الملفات مباشرة.
      : ImageSource.gallery;
  if (source == null) return;
  try {
    final raw = await _pick(source);
    if (raw == null) return;
    final image = await PaperImages.add(raw);
    editor.setImage(itemId, image);
  } on FormatException {
    if (context.mounted) {
      notify(
        context,
        say(
          'تعذّر فتح هذا الملف. جرّب صورة JPG أو PNG',
          'Could not open this file. Try a JPG or PNG',
        ),
      );
    }
  } on Object catch (error) {
    debugPrint('image failed: $error');
    if (context.mounted) {
      notify(
        context,
        say(
          'لم تُحفظ الصورة. قد تكون مساحة الجهاز ممتلئة',
          'Image not saved. The device may be full',
        ),
      );
    }
  }
}

/// جدول جديد لآخر فقرة، أو جدول الفقرة [itemId].
Future<void> addTable(
  BuildContext context,
  PaperEditor editor, {
  String? itemId,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final choice = await Navigator.of(context).push(
    MaterialPageRoute<TableChoice>(
      builder: (_) => Theme(
        data: Theme.of(context),
        child: TableScreen(
          initial: itemId == null ? null : editor.item(itemId)?.table,
          askPlace: itemId == null,
        ),
      ),
    ),
  );
  if (choice == null) return;
  if (choice.separate) {
    editor.insertTableBranch(choice.table!);
  } else {
    editor.setTable(itemId, choice.table);
  }
}

/// شكل هندسي لآخر فقرة، أو تعديل شكل الفقرة [itemId].
Future<void> addShape(
  BuildContext context,
  PaperEditor editor, {
  String? itemId,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final old = itemId == null ? null : editor.item(itemId)?.image;
  final shape = await Navigator.of(context).push(
    MaterialPageRoute<GeoShape>(
      builder: (_) => Theme(
        data: Theme.of(context),
        child: ShapeScreen(initial: old?.shape),
      ),
    ),
  );
  if (shape == null) return;
  try {
    final (id, ratio) = await PaperImages.addDrawing(
      await ShapeDrawing(shape).image(),
    );
    // الشكل العريض يحتاج عرضاً أكبر من المربع ليُقرأ.
    final width = ratio < 0.2 ? 0.8 : (ratio < 0.8 ? 0.4 : 0.3);
    editor.setImage(
      itemId,
      ExamImage(
        id: id,
        ratio: ratio,
        width: old?.width ?? width,
        place: old?.place ?? ImagePlace.center,
        shape: shape,
      ),
    );
  } on Object catch (error) {
    debugPrint('shape failed: $error');
    if (context.mounted) {
      notify(
        context,
        say(
          'لم يُحفظ الشكل. قد تكون مساحة الجهاز ممتلئة',
          'Shape not saved. The device may be full',
        ),
      );
    }
  }
}

/// حجم الصورة ومكانها، واستبدالها أو حذفها.
Future<void> showImageSheet(
  BuildContext context,
  PaperEditor editor,
  String itemId,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheet) => ListenableBuilder(
      listenable: editor,
      builder: (sheet, _) {
        final found = editor.findItem(itemId);
        final image = found?.$1.items[found.$2].image;
        if (image == null) return const SizedBox.shrink();
        return _ImageTools(
          image: image,
          onChanged: (next) => editor.edit(
            field: '$itemId.image',
            () => editor.item(itemId)?.image = next,
          ),
          onReplace: () async {
            Navigator.of(sheet).pop();
            await (image.shape == null ? addImage : addShape)(
              context,
              editor,
              itemId: itemId,
            );
          },
          onDelete: () {
            Navigator.of(sheet).pop();
            editor.edit(() => editor.item(itemId)?.image = null);
          },
        );
      },
    ),
  );
}

class _ImageTools extends StatelessWidget {
  const _ImageTools({
    required this.image,
    required this.onChanged,
    required this.onReplace,
    required this.onDelete,
  });

  final ExamImage image;
  final ValueChanged<ExamImage> onChanged;
  final VoidCallback onReplace;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final percent = (image.width * 100).round();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  image.shape?.kind.label ?? say('الصورة', 'Image'),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(say('تم', 'Done')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(child: StoredImage(image, maxHeight: 180)),
          const SizedBox(height: 16),
          Text(
            say(
              'الحجم: $percent% من عرض الورقة',
              'Size: $percent% of the paper width',
            ),
          ),
          Slider(
            value: image.width,
            min: ExamImage.minWidth,
            divisions: 17,
            label: '$percent%',
            onChanged: (v) => onChanged(image.copy(width: v)),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final place in ImagePlace.values)
                ChoiceChip(
                  label: Text(place.label),
                  selected: place == image.place,
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  selectedColor: accentOf(context),
                  labelStyle: TextStyle(
                    fontFamily: 'Alexandria',
                    color: place == image.place
                        ? AppColors.onPrimary
                        : AppColors.ink,
                  ),
                  onSelected: (_) => onChanged(
                    image.copy(
                      place: place,
                      // بجانب النص لا تأخذ أكثر من نصف السطر.
                      width: place == ImagePlace.beside && image.width > 0.5
                          ? 0.35
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const Divider(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            leading: Icon(
              image.shape == null ? Icons.swap_horiz : Icons.edit_outlined,
              color: accentOf(context),
            ),
            title: Text(
              image.shape == null
                  ? say('استبدال الصورة', 'Replace image')
                  : say('تعديل الشكل', 'Edit shape'),
            ),
            onTap: onReplace,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            leading: Icon(Icons.delete_outline, color: accentOf(context)),
            title: Text(
              image.shape == null
                  ? say('حذف الصورة', 'Delete image')
                  : say('حذف الشكل', 'Delete shape'),
            ),
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}
