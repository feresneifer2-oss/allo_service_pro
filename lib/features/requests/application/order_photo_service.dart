import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/services/supabase_storage_service.dart';
import '../data/orders_repository.dart';
import '../models/service_request.dart';
import 'request_store.dart';

/// Sends the photos of a freshly created order to the professional.
///
/// Order of operations matters: the `chat-media` storage policy only accepts
/// files under `<order id>/` once the order row exists, so the photos are
/// uploaded AFTER the INSERT and their storage paths are attached to the row.
class OrderPhotoService {
  OrderPhotoService._();

  /// Photos accepted per order.
  static const int maxPhotos = 5;

  @visibleForTesting
  static Future<String?> Function(String requestId, File file)?
      debugUploadOverride;

  @visibleForTesting
  static Future<bool> Function(String requestId, List<String> paths)?
      debugAttachOverride;

  /// Uploads the device-local photos of [draft] and attaches them.
  ///
  /// Returns how many photos did NOT reach the server (0 = all sent). Never
  /// throws: the order itself is already placed.
  static Future<int> sendPhotos(ServiceRequest draft) async {
    final local = draft.photoPaths;
    if (local.isEmpty) return 0;

    final upload = debugUploadOverride ??
        (String id, File file) =>
            SupabaseStorageService.uploadChatMedia(id, file, kind: 'order');
    final attach = debugAttachOverride ?? OrdersRepository.attachPhotos;

    try {
      // One at a time: storage names are millisecond-stamped.
      final sent = <String>[];
      for (final path in local) {
        final remote = await upload(draft.id, File(path));
        if (remote != null) sent.add(remote);
      }
      if (sent.isEmpty || !await attach(draft.id, sent)) return local.length;
      RequestStore.setPhotoPaths(draft.id, sent);
      return local.length - sent.length;
    } catch (e) {
      debugPrint('OrderPhotoService.sendPhotos failed: $e');
      return local.length;
    }
  }
}
