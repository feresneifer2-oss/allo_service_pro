import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/services/supabase_storage_service.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/chat/presentation/widgets/media_bubbles.dart'
    show showChatPhotoPreview;
import 'package:allo_service_pro/shared/widgets/app_image.dart';

/// Horizontal thumbnails of an order's photos; a tap opens the full picture.
///
/// Storage paths (`<order id>/...`) are resolved to signed URLs once per
/// path; device-local paths are shown as they are.
class OrderPhotosStrip extends StatefulWidget {
  const OrderPhotosStrip({
    super.key,
    required this.requestId,
    required this.paths,
  });

  final String requestId;
  final List<String> paths;

  @override
  State<OrderPhotosStrip> createState() => _OrderPhotosStripState();
}

class _OrderPhotosStripState extends State<OrderPhotosStrip> {
  final Map<String, Future<String?>> _urls = {};

  Future<String?> _resolve(String path) => _urls.putIfAbsent(
        path,
        () => path.startsWith('${widget.requestId}/')
            ? SupabaseStorageService.createChatMediaSignedUrl(path)
            : Future<String?>.value(path),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.paths.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: widget.paths.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => SizedBox(
          width: 84,
          child: FutureBuilder<String?>(
            future: _resolve(widget.paths[i]),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final url = snapshot.data;
              if (url == null) {
                return const Icon(Icons.broken_image_rounded,
                    color: AppColors.slate400);
              }
              return GestureDetector(
                onTap: () => showChatPhotoPreview(context, url),
                child: AppImage(url, borderRadius: BorderRadius.circular(12)),
              );
            },
          ),
        ),
      ),
    );
  }
}
