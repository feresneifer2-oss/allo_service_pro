import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/home/application/governorate_filter_store.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_availability_store.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/create_request_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/request_detail_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/choice_sheets.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/professional_label.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// A service, a governorate, a time: the request goes to every matching
/// professional and the first who accepts takes it. Requests already sent this
/// way are followed just above.
class QuickRequestCard extends StatefulWidget {
  const QuickRequestCard({super.key});

  @override
  State<QuickRequestCard> createState() => _QuickRequestCardState();
}

class _QuickRequestCardState extends State<QuickRequestCard> {
  ServiceItem? _service;
  DateTime? _slot;

  /// Shared with the recommendations below the card.
  TunisianLocation? get _governorate => TunisianLocations.getLocationByFr(
      GovernorateFilterStore.governorateFr.value ?? '');

  Future<void> _pickService() async {
    final service = await pickService(context);
    if (service != null && mounted) setState(() => _service = service);
  }

  Future<void> _pickGovernorate() async {
    final place = await pickGovernorate(context, selected: _governorate);
    if (place != null) {
      GovernorateFilterStore.choose(place.governorateAr, place.governorateFr);
    }
  }

  Future<void> _pickSlot() async {
    final slot = await pickSlot(context, initial: _slot);
    if (slot != null && mounted) setState(() => _slot = slot);
  }

  bool get _slotStillOpen =>
      _slot != null && SlotPicker.isOpen(_slot!, _slot!.hour, DateTime.now());

  /// Asks for whatever is missing, then opens the last step.
  Future<void> _continue() async {
    if (_service == null) await _pickService();
    if (!mounted || _service == null) return;
    if (_governorate == null) await _pickGovernorate();
    if (!mounted || _governorate == null) return;
    final match =
        OpenOrdersStore.matching(_service!.id, _governorate!.governorateFr);
    if (match != null && match.total == 0) return; // said on the card
    if (!_slotStillOpen) {
      setState(() => _slot = null);
      await _pickSlot();
    }
    if (!mounted || _slot == null) return;

    final before = OpenOrdersStore.lastSentId;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CreateRequestScreen.open(
          service: _service!,
          governorate: _governorate!,
          slot: _slot!,
        ),
      ),
    );
    if (mounted && OpenOrdersStore.lastSentId != before) {
      setState(() {
        _service = null;
        _slot = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([
          GovernorateFilterStore.governorateFr,
          AdminStore.pendingPros,
          ProAvailabilityStore.onlineByProId,
          RequestStore.requests,
        ]),
        builder: (context, _) => Column(
          children: [
            for (final r in RequestStore.requests.value
                .where((r) =>
                    r.governorate != null && r.status.isActive && !r.isExpired)
                .take(3))
              _Tracker(request: r),
            _card(context),
          ],
        ),
      );

  Widget _card(BuildContext context) {
    final service = _service;
    final place = _governorate;
    final slot = _slot;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: .08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.secondarySurface,
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.bolt_rounded, color: AppColors.secondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(context,
                      fr: 'Trouvez un pro rapidement', ar: 'جِد محترفًا بسرعة'),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr(context,
                fr: 'Votre demande part à tous les pros du gouvernorat. Le premier qui accepte s\'en occupe.',
                ar: 'يصل طلبك إلى كل محترفي الولاية، وأول من يقبل يتكفل به.'),
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          Material(
            color: AppColors.background,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Column(
              children: [
                _Field(
                  icon: Icons.handyman_rounded,
                  label: tr(context, fr: 'Service', ar: 'الخدمة'),
                  value: service == null
                      ? null
                      : tr(context, fr: service.nameFr, ar: service.nameAr),
                  onTap: _pickService,
                ),
                const Divider(height: 1, color: AppColors.border),
                _Field(
                  icon: Icons.location_on_rounded,
                  label: tr(context, fr: 'Gouvernorat', ar: 'الولاية'),
                  value: place == null
                      ? null
                      : tr(context,
                          fr: place.governorateFr, ar: place.governorateAr),
                  onTap: _pickGovernorate,
                ),
                const Divider(height: 1, color: AppColors.border),
                _Field(
                  icon: Icons.schedule_rounded,
                  label: tr(context, fr: 'Quand', ar: 'الموعد'),
                  value: slot == null ? null : SlotPicker.label(context, slot),
                  onTap: _pickSlot,
                ),
              ],
            ),
          ),
          if (service != null && place != null)
            _available(context, service, place),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _continue,
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: Text(tr(context, fr: 'Continuer', ar: 'متابعة')),
          ),
        ],
      ),
    );
  }

  Widget _available(
      BuildContext context, ServiceItem service, TunisianLocation place) {
    final match = OpenOrdersStore.matching(service.id, place.governorateFr);
    if (match == null) return const SizedBox.shrink();
    final n = match.available;
    final (color, text) = match.total == 0
        ? (
            AppColors.secondaryDark,
            tr(context,
                fr: '${place.governorateFr} : aucun pro pour ce service pour le moment.',
                ar: 'ولاية ${place.governorateAr}: لا يوجد محترف لهذه الخدمة حاليًا.'),
          )
        : n == 0
            ? (
                AppColors.textSecondary,
                tr(context,
                    fr: 'Les pros sont indisponibles : ils verront votre demande à leur retour.',
                    ar: 'المحترفون غير متاحين الآن: سيرون طلبك عند عودتهم.'),
              )
            : (
                AppColors.textPrimary,
                tr(context,
                    fr: n == 1 ? '1 pro disponible' : '$n pros disponibles',
                    ar: n == 1 ? 'محترف واحد متاح' : 'المحترفون المتاحون: $n'),
              );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          if (n > 0) ...[
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                  color: AppColors.success, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(text,
                style: TextStyle(color: color, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// `null` while nothing is chosen.
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                    Text(
                      value ?? tr(context, fr: 'Choisir', ar: 'اختر'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: value == null
                            ? AppColors.slate400
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.expand_more_rounded, color: AppColors.slate400),
            ],
          ),
        ),
      );
}

/// Where a request sent this way stands: searching, then the professional.
class _Tracker extends StatelessWidget {
  const _Tracker({required this.request});

  final ServiceRequest request;

  @override
  Widget build(BuildContext context) {
    final searching = request.isOpen;
    final status = request.status;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.primarySurface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(
            searching
                ? Icons.person_search_rounded
                : Icons.check_circle_rounded,
            color: searching ? AppColors.primary : AppColors.success,
          ),
          title: Text(
            professionalLabel(context, request),
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          subtitle: Text(
            [
              if (!searching)
                tr(context,
                    fr: status.labelFr(status), ar: status.labelAr(status)),
              tr(context,
                  fr: request.serviceTitleFr, ar: request.serviceTitleAr),
              SlotPicker.label(context, request.dateTime),
            ].join(' · '),
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => RequestDetailScreen(requestId: request.id)),
          ),
        ),
      ),
    );
  }
}
