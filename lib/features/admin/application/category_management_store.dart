import 'package:flutter/material.dart';
import '../../../core/data/catalog_repository.dart';
import '../../../core/data/services_catalog.dart';

/// Admin CRUD over the service catalog, saved in `catalog_entries`.
/// Phase 6-2c-1D: migrated to ServiceCategoryData + ServiceItem (flat).
class CategoryManagementStore {
  CategoryManagementStore._();

  static final categories = ValueNotifier<List<ServiceCategoryData>>(
    List<ServiceCategoryData>.from(AppServicesCatalog.categories),
  );

  /// Flat list of all services.
  static final services = ValueNotifier<List<ServiceItem>>(
    List<ServiceItem>.from(AppServicesCatalog.services),
  );

  /// Reloads the server edits, then refreshes both lists.
  static Future<void> hydrate() async {
    await CatalogRepository.hydrate();
    if (CatalogRepository.isConfigured) _syncFromCatalog();
  }

  static void _syncFromCatalog() {
    categories.value = List.from(AppServicesCatalog.categories);
    services.value = List.from(AppServicesCatalog.services);
  }

  // Every write is server-first: `false` = refused, nothing changes.

  static Future<bool> addCategory(ServiceCategoryData category) =>
      _write('category', category.id,
          nameFr: category.nameFr,
          nameAr: category.nameAr,
          local: () => categories.value = [...categories.value, category]);

  static Future<bool> updateCategory(String id, ServiceCategoryData category) =>
      _write('category', id,
          nameFr: category.nameFr,
          nameAr: category.nameAr,
          local: () => categories.value = categories.value
              .map((c) => c.id == id ? category : c)
              .toList(growable: false));

  static Future<bool> deleteCategory(String id) async {
    if (AppServicesCatalog.protectedCategoryIds.contains(id)) return false;
    return _write('category', id, deleted: true, local: () {
      categories.value =
          categories.value.where((c) => c.id != id).toList(growable: false);
      services.value = services.value
          .where((s) => s.categoryId != id)
          .toList(growable: false);
    });
  }

  static Future<bool> addServiceToCategory(ServiceItem item) =>
      _write('service', item.id,
          categoryId: item.categoryId,
          nameFr: item.nameFr,
          nameAr: item.nameAr,
          local: () => services.value = [...services.value, item]);

  static Future<bool> removeServiceFromCategory(String serviceId) =>
      _write('service', serviceId,
          deleted: true,
          local: () => services.value = services.value
              .where((s) => s.id != serviceId)
              .toList(growable: false));

  /// Convenience: return services for a category (replaces `category.types`).
  static List<ServiceItem> servicesInCategory(String categoryId) {
    return services.value
        .where((s) => s.categoryId == categoryId)
        .toList(growable: false);
  }

  static Future<bool> _write(
    String kind,
    String id, {
    String? categoryId,
    String nameFr = '',
    String nameAr = '',
    bool deleted = false,
    required void Function() local,
  }) async {
    if (!CatalogRepository.isConfigured) {
      local();
      return true;
    }
    final ok = await CatalogRepository.save(
      kind: kind,
      id: id,
      categoryId: categoryId,
      nameFr: nameFr,
      nameAr: nameAr,
      deleted: deleted,
    );
    if (ok) await hydrate();
    return ok;
  }
}
