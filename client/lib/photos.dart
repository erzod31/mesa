import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'photo_data.dart';

export 'photo_data.dart';

/// One locally stored recipe photo (base64 JPEG inside the recipe data).
class RecipePhoto extends StatelessWidget {
  const RecipePhoto(this.photo, {super.key, this.fit = BoxFit.cover, this.width});

  final Map<String, dynamic> photo;
  final BoxFit fit;
  final int? width;

  @override
  Widget build(BuildContext context) {
    final bytes = photoBytes('${photo['image'] ?? ''}');
    if (bytes == null) {
      return const ColoredBox(
        color: Colors.black12,
        child: Center(child: Icon(Icons.broken_image_outlined)),
      );
    }
    return Image.memory(
      bytes,
      fit: fit,
      cacheWidth: width,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => const ColoredBox(
        color: Colors.black12,
        child: Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }
}

/// Gallery of the recipe's own photos with cover selection and removal.
class PhotoGallery extends StatefulWidget {
  const PhotoGallery({
    super.key,
    required this.photos,
    this.cover = 0,
    this.onRemove,
    this.onCover,
  });

  final List<Map<String, dynamic>> photos;
  final int cover;
  final ValueChanged<int>? onRemove, onCover;

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  late int selected = widget.cover.clamp(0, widget.photos.length - 1 < 0 ? 0 : widget.photos.length - 1);
  final pager = PageController();

  @override
  void didUpdateWidget(PhotoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photos.isEmpty) {
      selected = 0;
    } else if (selected >= widget.photos.length) {
      selected = widget.photos.length - 1;
    }
  }

  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.photos.isEmpty) return const SizedBox.shrink();
    final photo = widget.photos[selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 230,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: PageView.builder(
              controller: pager,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => selected = i),
              itemBuilder: (context, i) => InkWell(
                onTap: () => showDialog(
                  context: context,
                  builder: (context) => Dialog.fullscreen(
                    child: Scaffold(
                      appBar: AppBar(
                        title: Text('Foto ${i + 1} de ${widget.photos.length}'),
                      ),
                      body: InteractiveViewer(
                        minScale: .5,
                        maxScale: 5,
                        child: Center(
                          child: RecipePhoto(
                            widget.photos[i],
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RecipePhoto(widget.photos[i]),
                    if (i == widget.cover)
                      const Positioned(
                        left: 12,
                        top: 12,
                        child: Chip(label: Text('Portada')),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Foto ${selected + 1} de ${widget.photos.length}'
          '${widget.photos.length > 1 ? ' · toca para ampliar' : ''}',
        ),
        if (widget.photos.length > 1)
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.photos.length,
              separatorBuilder: (_, i) => const SizedBox(width: 8),
              itemBuilder: (context, i) => Semantics(
                label: 'Ver foto ${i + 1}',
                button: true,
                child: InkWell(
                  onTap: () {
                    setState(() => selected = i);
                    pager.jumpToPage(i);
                  },
                  child: Container(
                    width: 85,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        width: i == selected ? 3 : 1,
                        color: i == selected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: RecipePhoto(widget.photos[i], width: 180),
                  ),
                ),
              ),
            ),
          ),
        if ((photo['caption'] as String? ?? '').isNotEmpty)
          Text('${photo['caption']}'),
        if (widget.onCover != null || widget.onRemove != null)
          Wrap(
            spacing: 8,
            children: [
              if (widget.onCover != null)
                TextButton.icon(
                  onPressed: selected == widget.cover
                      ? null
                      : () => widget.onCover!(selected),
                  icon: const Icon(Icons.photo_outlined),
                  label: const Text('Usar de portada'),
                ),
              if (widget.onRemove != null)
                TextButton.icon(
                  onPressed: () => widget.onRemove!(selected),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Quitar esta foto'),
                ),
            ],
          ),
      ],
    );
  }
}

/// Small helper that renders a base64 cover photo with a decorative fallback.
class CoverPhoto extends StatelessWidget {
  const CoverPhoto(this.image, {super.key, this.fit = BoxFit.cover});

  final String image;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final bytes = photoBytes(image);
    if (bytes == null) return const SizedBox.expand();
    return Image.memory(bytes, fit: fit, gaplessPlayback: true);
  }
}

Uint8List? coverBytes(Map<String, dynamic> data) =>
    photoBytes(coverImage(data));
