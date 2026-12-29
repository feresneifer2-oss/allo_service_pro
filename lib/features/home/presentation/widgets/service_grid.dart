import 'package:flutter/material.dart';
import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

import 'all_categories_sheet.dart';
import 'category_services_sheet.dart';

import 'package:allo_service_pro/shared/widgets/section_title.dart';
import 'package:allo_service_pro/shared/widgets/service_card.dart';

class ServiceGrid extends StatelessWidget {
  const ServiceGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final top = <ServiceCategoryData>[
      AppServicesCatalog.categoryById('home')!,
      AppServicesCatalog.categoryById('auto')!,
      AppServicesCatalog.categoryById('health')!,
      AppServicesCatalog.categoryById('beauty')!,
      AppServicesCatalog.categoryById('education')!,
      AppServicesCatalog.categoryById('tech')!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: tr(context, fr: "Catégories", ar: "التصنيفات"),
          onSeeAll: () => showAllCategoriesSheet(context),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: top.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 108,
          ),
          itemBuilder: (_, i) {
            final c = top[i];
            final title = tr(context, fr: c.nameFr, ar: c.nameAr);

            return ServiceCard(
              icon: c.icon,
              imagePath: AppServicesCatalog.categoryImage(c.id),
              title: title,
              onTap: () => showCategoryServicesSheet(context, c),
            );
          },
        ),
      ],
    );
  }
}
