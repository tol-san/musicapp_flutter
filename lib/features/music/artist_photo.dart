import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show Listenable;
import 'package:material_ui/material_ui.dart';

import '../../core/storage/cover_cache.dart';
import 'music_api.dart';

class ArtistPhoto extends StatelessWidget {
  const ArtistPhoto(
    this.api, {
    super.key,
    required this.size,
    this.viewable = false,
  });

  final MusicApi api;
  final double size;
  final bool viewable;

  void _openPhoto(BuildContext context, ImageProvider image) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                maxScale: 5,
                child: Image(
                  image: image,
                  fit: BoxFit.contain,
                  semanticLabel: 'Artist photo',
                  errorBuilder: (_, _, _) => const Center(
                    child: Text(
                      'Could not load artist photo',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    tooltip: 'Close photo',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                    ),
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: size,
      child: ListenableBuilder(
        listenable: Listenable.merge([api.artistPhoto, api.pendingArtistPhoto]),
        builder: (context, _) {
          final photo = api.artistPhoto.value;
          final fallback = ColoredBox(
            color: const Color(0xffffedf0),
            child: Center(
              child: Icon(
                Icons.person_outline,
                size: size * .52,
                color: const Color(0xffff5969),
              ),
            ),
          );
          final bytes = api.pendingArtistPhoto.value ?? photo?.bytes;
          if (bytes == null && photo == null) return fallback;
          final pixels = (size * MediaQuery.devicePixelRatioOf(context))
              .round();
          final ImageProvider original = bytes == null
              ? CachedNetworkImageProvider(photo!.url, cacheManager: coverCache)
              : MemoryImage(bytes);
          final thumbnail = Image(
            image: ResizeImage.resizeIfNeeded(pixels, null, original),
            gaplessPlayback: true,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Tooltip(
              message: 'Could not load artist photo',
              child: fallback,
            ),
          );
          if (!viewable) return thumbnail;
          return Semantics(
            button: true,
            label: 'View artist photo',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openPhoto(context, original),
              child: thumbnail,
            ),
          );
        },
      ),
    ),
  );
}
