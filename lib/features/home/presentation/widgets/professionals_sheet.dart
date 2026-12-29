import 'package:flutter/material.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/features/professionals/data/professionals_repository.dart';
import 'package:allo_service_pro/features/professionals/models/professional_model.dart';
import 'package:allo_service_pro/features/requests/presentation/create_request_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/professional_card.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_availability_store.dart';

/// Draggable sheet listing the available professionals for a profession.
/// Tapping "Réserver" opens the unified booking flow, which creates a real
/// request the pro can accept or decline from their dashboard.
void showProfessionalsSheet(
  BuildContext context,
  String serviceId,
) {
  // Resolve the sheet title from the unified catalog (ServiceItem ids like
  // 'painter'); fall back to the raw id when the service is unknown.
  final catalogItem = AppServicesCatalog.byId(serviceId);
  final title = catalogItem != null
      ? tr(context, fr: catalogItem.nameFr, ar: catalogItem.nameAr)
      : tr(context, fr: serviceId, ar: serviceId);

  // ID-first: pros whose registered serviceIds include this service.
  // forService already merges curated + live pros and falls back to
  // label matching for legacy rows — NO fallback to ALL here: an empty
  // list means nobody serves this service.
  //
  // PHASE 7-3c: `pros`/`sorted` are derived INSIDE the listener below —
  // the availability flags are baked into each model at construction, so
  // they must be recomputed on every board tick to stay fresh.
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return ValueListenableBuilder<Map<String, bool>>(
        valueListenable: ProAvailabilityStore.onlineByProId,
        builder: (context, availability, _) {
          final pros = ProfessionalsRepository.forService(serviceId);
          final sorted = List<ProfessionalModel>.from(pros)
            ..sort((a, b) => b.rating.compareTo(a.rating));
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.82,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (context, controller) {
              return ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.slate800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      context,
                      fr: "Professionnels disponibles",
                      ar: "المحترفون المتوفرون",
                    ),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  ...sorted.map((ProfessionalModel pro) {
                    return ProfessionalCard(
                      name: pro.name,
                      profession: tr(context,
                          fr: pro.professionFr, ar: pro.professionAr),
                      rating: pro.rating,
                      location: tr(context, fr: pro.cityFr, ar: pro.city),
                      verified: pro.verified,
                      priceFrom: pro.priceFrom,
                      pricingType: pro.pricingType,
                      available: pro.availableNow,
                      buttonText: tr(context, fr: "Réserver", ar: "احجز"),
                      onPressed: () {
                        final nav = Navigator.of(context, rootNavigator: true);
                        nav.pop();
                        Future.microtask(() {
                          nav.push(
                            MaterialPageRoute(
                              builder: (_) => CreateRequestScreen(
                                serviceTitleFr:
                                    catalogItem?.nameFr ?? pro.professionFr,
                                serviceTitleAr:
                                    catalogItem?.nameAr ?? pro.professionAr,
                                professionalId: pro.id,
                                professionalName: pro.name,
                              ),
                            ),
                          );
                        });
                      },
                    );
                  }),
                ],
              );
            },
          );
        },
      );
    },
  );
}
