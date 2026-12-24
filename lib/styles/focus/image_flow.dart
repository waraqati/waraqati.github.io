import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../images/paper_images.dart';
import '../../images/stored_image.dart';
import '../../models/exam.dart';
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
          title: 'إضافة صورة',
          values: const [ImageSource.gallery, ImageSource.camera],
          label: (v) =>
              v == ImageSource.gallery ? 'من صور الجهاز' : 'التقاط بالكاميرا',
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
      notify(context, 'تعذّر فتح هذا الملف. جرّب صورة JPG أو PNG');
    }
  } on Object catch (error) {
    debugPrint('image failed: $error');
    if (context.mounted) {
      notify(context, 'لم تُحفظ الصورة. قد تكون مساحة الجهاز ممتلئة');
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
            await addImage(context, editor, itemId: itemId);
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
              const Expanded(
                child: Text(
                  'الصورة',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('تم'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(child: StoredImage(image, maxHeight: 180)),
          const SizedBox(height: 16),
          Text('الحجم: $percent% من عرض الورقة'),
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
            leading: Icon(Icons.swap_horiz, color: accentOf(context)),
            title: const Text('استبدال الصورة'),
            onTap: onReplace,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            leading: Icon(Icons.delete_outline, color: accentOf(context)),
            title: const Text('حذف الصورة'),
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}
