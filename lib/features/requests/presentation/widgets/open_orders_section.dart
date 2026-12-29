import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/network/connectivity_store.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/data/open_orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/order_photos_strip.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Orders the professional may take, above their own ones. Nothing is drawn
/// when there is none.
class OpenOrdersSection extends StatefulWidget {
  const OpenOrdersSection({super.key});

  @override
  State<OpenOrdersSection> createState() => _OpenOrdersSectionState();
}

class _OpenOrdersSectionState extends State<OpenOrdersSection> {
  /// One answer at a time: the buttons wait for the server.
  String? _busyId;

  void _say(String text, {bool error = true}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.error : AppColors.success,
      ));

  Future<void> _take(ServiceRequest order) async {
    if (!ConnectivityStore.isOnline.value) {
      return _say(tr(context,
          fr: 'Pas de connexion : impossible de prendre cette demande.',
          ar: 'لا يوجد اتصال: لا يمكن أخذ هذا الطلب.'));
    }
    setState(() => _busyId = order.id);
    final outcome = await OpenOrdersStore.take(order.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    switch (outcome) {
      case TakeOutcome.taken:
        _say(
          tr(context,
              fr: "C'est pour vous ! L'adresse et le chat sont dans la demande.",
              ar: 'أصبح الطلب لك! العنوان والمحادثة داخل الطلب.'),
          error: false,
        );
      case TakeOutcome.tooLate:
        _say(tr(context,
            fr: 'Trop tard : cette demande n\'est plus disponible.',
            ar: 'فات الأوان: هذا الطلب لم يعد متاحًا.'));
      case TakeOutcome.noTokens:
        _say(tr(context,
            fr: 'Tokens insuffisants (10 requis)',
            ar: 'رصيد التوكن غير كافٍ (10 مطلوب)'));
      case TakeOutcome.failed:
        _say(tr(context,
            fr: 'La confirmation a échoué. Réessayez.',
            ar: 'فشل التأكيد. حاول مجددًا.'));
    }
  }

  Future<void> _dismiss(ServiceRequest order) async {
    setState(() => _busyId = order.id);
    final done = await OpenOrdersStore.dismiss(order.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (!done) {
      _say(tr(context,
          fr: 'La mise à jour a échoué. Réessayez.',
          ar: 'فشل التحديث. حاول مجددًا.'));
    }
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<List<ServiceRequest>>(
        valueListenable: OpenOrdersStore.offers,
        builder: (context, offers, _) {
          if (offers.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, fr: 'Demandes à prendre', ar: 'طلبات متاحة'),
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              Text(
                tr(context,
                    fr: 'Le premier qui accepte la prend.',
                    ar: 'أول من يقبل يأخذ الطلب.'),
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              for (final o in offers) _card(context, o),
              const SizedBox(height: 8),
            ],
          );
        },
      );

  Widget _card(BuildContext context, ServiceRequest order) {
    final place = TunisianLocations.getLocationByFr(order.governorate ?? '');
    final busy = _busyId != null;
    return Container(
      key: ValueKey('offer_${order.id}'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.secondary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, fr: order.serviceTitleFr, ar: order.serviceTitleAr),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 8),
          _Line(
            Icons.location_on_rounded,
            tr(context,
                fr: place?.governorateFr ?? '', ar: place?.governorateAr ?? ''),
          ),
          _Line(Icons.calendar_month_rounded,
              SlotPicker.label(context, order.dateTime)),
          if (order.message.isNotEmpty)
            _Line(Icons.notes_rounded, ownDirection(order.message)),
          if (order.photoPaths.isNotEmpty) ...[
            const SizedBox(height: 6),
            OrderPhotosStrip(
              key: ValueKey('photos_${order.id}'),
              requestId: order.id,
              paths: order.photoPaths,
            ),
          ],
          const SizedBox(height: 6),
          Text(
            tr(context,
                fr: "L'adresse et le nom du client s'affichent après l'acceptation.",
                ar: 'يظهر العنوان واسم العميل بعد القبول.'),
            style:
                const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _dismiss(order),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    minimumSize: const Size(0, 56),
                  ),
                  child: Text(tr(context, fr: 'Ignorer', ar: 'تجاهل')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: busy ? null : () => _take(order),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary),
                  child: Text(tr(context, fr: 'Accepter', ar: 'قبول')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.slate400),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: const TextStyle(color: AppColors.textSecondary)),
            ),
          ],
        ),
      );
}
