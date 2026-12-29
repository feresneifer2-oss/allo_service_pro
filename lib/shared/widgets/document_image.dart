import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/services/supabase_storage_service.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/widgets/app_image.dart';

/// [AppImage] that also understands a path of the PRIVATE `documents` bucket
/// (`<user uuid>/work_….jpg`): it is exchanged for a signed URL first. Any
/// other source (URL, asset, device file) is rendered as is.
class DocumentImage extends StatefulWidget {
  const DocumentImage(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.errorIcon = Icons.broken_image_rounded,
    this.placeholderColor = AppColors.primarySurface,
    this.onLoaded,
    this.onLoadError,
  });

  final String path;
  final BoxFit fit;
  final IconData errorIcon;
  final Color placeholderColor;
  final VoidCallback? onLoaded;
  final VoidCallback? onLoadError;

  static final RegExp _storagePath = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[^/]+$',
      caseSensitive: false);

  static bool isStoragePath(String path) => _storagePath.hasMatch(path);

  @override
  State<DocumentImage> createState() => _DocumentImageState();
}

class _DocumentImageState extends State<DocumentImage> {
  late Future<String?> _url = _resolve();

  Future<String?> _resolve() => DocumentImage.isStoragePath(widget.path)
      ? SupabaseStorageService.cachedDocumentUrl(widget.path)
      : Future<String?>.value(widget.path);

  @override
  void didUpdateWidget(DocumentImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _url = _resolve();
  }

  AppImage _image(String? source) => AppImage(
        source,
        fit: widget.fit,
        errorIcon: widget.errorIcon,
        placeholderColor: widget.placeholderColor,
        onLoaded: widget.onLoaded,
        onLoadError: widget.onLoadError,
      );

  @override
  Widget build(BuildContext context) {
    if (!DocumentImage.isStoragePath(widget.path)) return _image(widget.path);
    return FutureBuilder<String?>(
      future: _url,
      builder: (_, snapshot) => snapshot.connectionState == ConnectionState.done
          ? _image(snapshot.data)
          : const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
    );
  }
}
