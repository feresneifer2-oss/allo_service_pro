import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/error/app_error_handler.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';

/// The administrator's catalog edits (table `catalog_entries`, Phase 10C),
/// layered over the built-in catalog.
class CatalogRepository {
  CatalogRepository._();

  static bool get isConfigured => SupabaseAuthService.isConfigured;

  /// Loads the edits and applies them. Keeps the current catalog when offline.
  static Future<void> hydrate() async {
    if (!isConfigured) return;
    try {
      final rows =
          await Supabase.instance.client.from('catalog_entries').select();
      AppServicesCatalog.applyOverrides(List<Map<String, dynamic>>.from(rows));
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'CatalogRepository.hydrate');
    }
  }

  /// Writes one edit (administrators only), then reloads. `true` on success;
  /// a local-only build has nothing to write and always succeeds.
  static Future<bool> save({
    required String kind,
    required String id,
    String? categoryId,
    String nameFr = '',
    String nameAr = '',
    bool deleted = false,
  }) async {
    if (!isConfigured) return true;
    try {
      await Supabase.instance.client
          .from('catalog_entries')
          .upsert(<String, dynamic>{
        'kind': kind,
        'id': id,
        'category_id': categoryId,
        'name_fr': nameFr,
        'name_ar': nameAr,
        'deleted': deleted,
      }, onConflict: 'kind,id');
      return true;
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'CatalogRepository.save');
      return false;
    }
  }
}
