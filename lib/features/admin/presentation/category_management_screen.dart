import 'package:flutter/material.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/features/admin/application/category_management_store.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState extends State<CategoryManagementScreen> {
  /// Runs a server write and says so when it was refused.
  Future<void> _report(Future<bool> write) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = tr(context,
        fr: 'Échec : rien n\'a été modifié.', ar: 'فشل: لم يتغيّر شيء.');
    if (!await write) {
      messenger.showSnackBar(
          SnackBar(content: Text(failed), backgroundColor: AppColors.error));
    }
  }

  @override
  void initState() {
    super.initState();
    CategoryManagementStore.hydrate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.slate900,
      appBar: AppBar(
        backgroundColor: AppColors.slate900,
        title: Text(
          tr(context, fr: 'Gestion des catégories', ar: 'إدارة الفئات'),
          style: const TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ValueListenableBuilder<List<ServiceCategoryData>>(
        valueListenable: CategoryManagementStore.categories,
        builder: (context, categories, _) {
          return ListView.builder(
            // Room for the round button over the last row.
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              return _CategoryCard(
                category: category,
                onEdit: () => _showEditCategoryDialog(category),
                onDelete: () => _showDeleteCategoryDialog(category),
                onAddType: () => _showAddTypeDialog(category.id),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddCategoryDialog(),
        backgroundColor: AppColors.secondary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showAddCategoryDialog() {
    final frController = TextEditingController();
    final arController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.slate800,
        title: const Text('Ajouter une catégorie',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frController,
              decoration: const InputDecoration(
                hintText: 'Nom (Français)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: arController,
              decoration: const InputDecoration(
                hintText: 'Nom (Arabe)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, fr: 'Annuler', ar: 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              if (frController.text.isNotEmpty &&
                  arController.text.isNotEmpty) {
                _report(CategoryManagementStore.addCategory(
                  ServiceCategoryData(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    icon: Icons.category_rounded,
                    nameFr: frController.text,
                    nameAr: arController.text,
                  ),
                ));
                Navigator.pop(context);
              }
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _showEditCategoryDialog(ServiceCategoryData category) {
    final frController = TextEditingController(text: category.nameFr);
    final arController = TextEditingController(text: category.nameAr);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.slate800,
        title: const Text('Modifier la catégorie',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frController,
              decoration: const InputDecoration(
                hintText: 'Nom (Français)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: arController,
              decoration: const InputDecoration(
                hintText: 'Nom (Arabe)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, fr: 'Annuler', ar: 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              if (frController.text.isNotEmpty &&
                  arController.text.isNotEmpty) {
                _report(CategoryManagementStore.updateCategory(
                  category.id,
                  ServiceCategoryData(
                    id: category.id,
                    icon: category.icon,
                    nameFr: frController.text,
                    nameAr: arController.text,
                  ),
                ));
                Navigator.pop(context);
              }
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Modifier'),
          ),
        ],
      ),
    );
  }

  void _showDeleteCategoryDialog(ServiceCategoryData category) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.slate800,
        title: const Text('Supprimer la catégorie',
            style: TextStyle(color: Colors.white)),
        content: Text(
          'Supprimer « ${category.nameFr} » et ses services ?',
          style: const TextStyle(color: AppColors.slate400),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, fr: 'Annuler', ar: 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              _report(CategoryManagementStore.deleteCategory(category.id));
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  void _showAddTypeDialog(String categoryId) {
    final frController = TextEditingController();
    final arController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.slate800,
        title: const Text('Ajouter un type de service',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: frController,
              decoration: const InputDecoration(
                hintText: 'Nom (Français)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: arController,
              decoration: const InputDecoration(
                hintText: 'Nom (Arabe)',
              ),
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, fr: 'Annuler', ar: 'إلغاء')),
          ),
          ElevatedButton(
            onPressed: () {
              if (frController.text.isNotEmpty &&
                  arController.text.isNotEmpty) {
                _report(CategoryManagementStore.addServiceToCategory(
                  ServiceItem(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    categoryId: categoryId,
                    nameFr: frController.text,
                    nameAr: arController.text,
                    imagePath: '',
                    icon: Icons.build,
                  ),
                ));
                Navigator.pop(context);
              }
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final ServiceCategoryData category;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddType;

  const _CategoryCard({
    required this.category,
    required this.onEdit,
    required this.onDelete,
    required this.onAddType,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: AppColors.slate800,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.secondary.withValues(alpha: 0.2)),
      ),
      child: ExpansionTile(
        iconColor: AppColors.secondary,
        collapsedIconColor: AppColors.secondary,
        leading: Icon(category.icon, color: AppColors.secondary),
        title: Text(
          category.nameFr,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          category.nameAr,
          style: const TextStyle(color: AppColors.slate400),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onEdit,
              child: Container(
                padding: const EdgeInsets.all(8),
                child: const Icon(Icons.edit,
                    size: 20, color: AppColors.secondary),
              ),
            ),
            InkWell(
              onTap: onDelete,
              child: Container(
                padding: const EdgeInsets.all(8),
                child:
                    const Icon(Icons.delete, size: 20, color: AppColors.error),
              ),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Types de services:',
                      style: TextStyle(
                        color: AppColors.slate400,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: onAddType,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Ajouter'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (CategoryManagementStore.servicesInCategory(category.id)
                    .isEmpty)
                  const Text(
                    'Aucun type de service',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                else
                  ...CategoryManagementStore.servicesInCategory(category.id)
                      .map((type) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                const Icon(Icons.circle,
                                    size: 8, color: AppColors.secondary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${type.nameFr} / ${type.nameAr}',
                                    style: const TextStyle(
                                        color: AppColors.slate400),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  color: AppColors.error,
                                  onPressed: () {
                                    CategoryManagementStore
                                        .removeServiceFromCategory(
                                      type.id,
                                    );
                                  },
                                ),
                              ],
                            ),
                          )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
