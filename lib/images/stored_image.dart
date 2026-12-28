import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/ui_lang.dart';
import '../app/theme.dart';
import '../models/exam.dart';
import 'paper_images.dart';

/// صورة محفوظة، بارتفاع لا يتجاوز [maxHeight].
class StoredImage extends StatefulWidget {
  const StoredImage(this.image, {super.key, required this.maxHeight});

  final ExamImage image;
  final double maxHeight;

  @override
  State<StoredImage> createState() => _StoredImageState();
}

class _StoredImageState extends State<StoredImage> {
  late Future<Uint8List?> _bytes = PaperImages.load(widget.image.id);

  @override
  void didUpdateWidget(StoredImage old) {
    super.didUpdateWidget(old);
    if (old.image.id != widget.image.id) {
      _bytes = PaperImages.load(widget.image.id);
    }
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: widget.maxHeight),
    child: AspectRatio(
      aspectRatio: 1 / widget.image.ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FutureBuilder<Uint8List?>(
          initialData: PaperImages.cached(widget.image.id),
          future: _bytes,
          builder: (context, state) {
            final bytes = state.data;
            if (bytes != null) {
              return Image.memory(
                bytes,
                fit: BoxFit.contain,
                cacheHeight:
                    (widget.maxHeight * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                gaplessPlayback: true,
              );
            }
            return ColoredBox(
              color: AppColors.surface,
              child: Center(
                child: state.connectionState == ConnectionState.done
                    ? Text(
                        say('الصورة غير موجودة', 'Image not found'),
                        style: TextStyle(color: AppColors.muted),
                      )
                    : null,
              ),
            );
          },
        ),
      ),
    ),
  );
}
