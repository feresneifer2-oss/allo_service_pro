import 'package:allo_service_pro/features/requests/data/orders_repository.dart';
import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/network/connectivity_store.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/professionals/data/professionals_repository.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/order_photo_service.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/data/open_orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/request_sent_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/professional_card.dart';

import '../../pro_dashboard/application/pro_availability_store.dart';

class ConfirmRequestScreen extends StatefulWidget {
  const ConfirmRequestScreen({super.key, required this.request});

  final ServiceRequest request;

  @override
  State<ConfirmRequestScreen> createState() => _ConfirmRequestScreenState();
}

class _ConfirmRequestScreenState extends State<ConfirmRequestScreen> {
  bool _isSubmitting = false;

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: AppColors.error));

  /// Sends the order to every matching professional. Unlike an order for one
  /// professional it needs the connection: nobody is reached without it.
  Future<void> _sendToEveryone() async {
    if (!ConnectivityStore.isOnline.value) {
      _say(tr(context,
          fr: 'Pas de connexion. Réessayez une fois en ligne.',
          ar: 'لا يوجد اتصال. حاول مجددًا عند عودة الإنترنت.'));
      return;
    }
    setState(() => _isSubmitting = true);
    final draft = widget.request;
    final blocked = await OrdersRepository.amIBlocked() == true;
    final answer = blocked ? null : await OpenOrdersStore.send(draft);
    if (!mounted) return;

    if (answer?.outcome != OpenOrderOutcome.sent) {
      setState(() => _isSubmitting = false);
      _say(switch (answer?.outcome) {
        null => tr(context,
            fr: 'Votre compte est suspendu. Contactez le support.',
            ar: 'تم تجميد حسابك. تواصل مع الدعم.'),
        OpenOrderOutcome.noProfessional => tr(context,
            fr: 'Aucun pro ne propose ce service dans ce gouvernorat pour le moment.',
            ar: 'لا يوجد محترف يقدّم هذه الخدمة في هذه الولاية حاليًا.'),
        OpenOrderOutcome.tooMany => tr(context,
            fr: "Vous avez déjà 3 demandes en recherche. Annulez-en une ou attendez une réponse.",
            ar: 'لديك 3 طلبات قيد البحث. ألغِ واحدًا أو انتظر الرد.'),
        _ => tr(context,
            fr: "La demande n'est pas partie. Réessayez.",
            ar: 'لم يُرسل الطلب. حاول مجددًا.'),
      });
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final photosFailed = tr(context,
        fr: "Demande envoyée, mais des photos n'ont pas pu être transmises.",
        ar: 'تم إرسال الطلب، لكن تعذّر إرسال بعض الصور.');
    if (await OrderPhotoService.sendPhotos(draft) > 0) {
      messenger.showSnackBar(SnackBar(content: Text(photosFailed)));
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            RequestSentScreen(requestId: draft.id, reached: answer!.reached),
      ),
      (r) => r.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final service =
        tr(context, fr: request.serviceTitleFr, ar: request.serviceTitleAr);
    final date =
        '${request.dateTime.day}/${request.dateTime.month}/${request.dateTime.year}';
    final time =
        '${request.dateTime.hour.toString().padLeft(2, '0')}:${request.dateTime.minute.toString().padLeft(2, '0')}';

    final place = TunisianLocations.getLocationByFr(request.governorate ?? '');
    final pro = ProfessionalsRepository.byId(request.professionalId);
    final price = pro == null
        ? null
        : ProfessionalCard.priceLabel(
            context,
            pricingType: pro.pricingType,
            priceFrom: pro.priceFrom,
          );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(tr(context, fr: 'Récapitulatif', ar: 'ملخص'),
            style: const TextStyle(color: AppColors.textPrimary)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service,
                      style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    _Row(
                        Icons.person_rounded,
                        tr(context, fr: 'Professionnel', ar: 'المحترف'),
                        request.isOpen
                            ? tr(context,
                                fr: 'Le premier qui accepte', ar: 'أول من يقبل')
                            : request.professionalName),
                    if (place != null)
                      _Row(
                          Icons.map_rounded,
                          tr(context, fr: 'Gouvernorat', ar: 'الولاية'),
                          tr(context,
                              fr: place.governorateFr,
                              ar: place.governorateAr)),
                    _Row(
                        Icons.calendar_month_rounded,
                        tr(context, fr: 'Date et heure', ar: 'التاريخ والوقت'),
                        '$date • $time'),
                    _Row(
                        Icons.location_on_rounded,
                        tr(context, fr: 'Lieu', ar: 'المكان'),
                        ownDirection(request.address)),
                    if (request.message.isNotEmpty)
                      _Row(
                          Icons.notes_rounded,
                          tr(context, fr: 'Message', ar: 'الرسالة'),
                          request.message),
                    if (request.photoPaths.isNotEmpty)
                      _Row(
                        Icons.photo_library_rounded,
                        tr(context, fr: 'Photos', ar: 'الصور'),
                        '${request.photoPaths.length}',
                      ),
                    if (price != null)
                      _Row(
                          Icons.sell_rounded,
                          tr(context, fr: 'Tarif annoncé', ar: 'السعر المعلن'),
                          price),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // ── Payment: STRICTLY CASH (non-interactive badge) ─────────
              // D17 / Flouci selectors were removed: the professional
              // collects the payment in cash at the end of the service.
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.secondary.withValues(alpha: .4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.payments_rounded,
                        color: AppColors.secondary, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context,
                                fr: 'Mode de paiement', ar: 'طريقة الدفع'),
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr(context,
                                fr: 'Paiement en espèces',
                                ar: 'نقداً عند التنفيذ'),
                            style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                          if (_isSubmitting) return;
                          if (request.isOpen) return _sendToEveryone();
                          // PHASE 7-2a: availability gate — refuse orders to an offline pro.
                          // fallback: true matches the feed semantics (absent row = available).
                          // Phase 7-4: the board is keyed by the pro's UUID (`pro_id`);
                          // the display id (professionalId) is never a match key.
                          if (!ProAvailabilityStore.isOnline(
                            request.professionalAuthUid,
                            fallback: true,
                          )) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(tr(
                                  context,
                                  fr: "Ce professionnel est actuellement indisponible. "
                                      "Réessayez plus tard.",
                                  ar: 'هذا المحترف غير متاح حاليًا. حاول مجددًا لاحقًا.',
                                )),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          setState(() => _isSubmitting = true);
                          // Cash-only policy: the method is hardcoded server-side
                          // (locally) — no interactive selection anymore.
                          // AWAITED (CodeRabbit): the Supabase mirror settles
                          // before the user is told the order was sent.
                          if (await OrdersRepository.amIBlocked() == true) {
                            if (!context.mounted) return;
                            setState(() => _isSubmitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(tr(
                                  context,
                                  fr: 'Votre compte est suspendu. Contactez le support.',
                                  ar: 'تم تجميد حسابك. تواصل مع الدعم.',
                                )),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          final outcome = await RequestStore.addDetailed(
                            request.copyWith(paymentMethod: 'cash'),
                          );
                          // ASYNC-GAP SAFETY: never navigate with a dead context.
                          if (!context.mounted) return;
                          if (outcome == RequestSubmitOutcome.proUnavailable) {
                            // PHASE 7-2c-4: server-side availability gate refused —
                            // permanent (the pro flipped offline between the local
                            // gate and the INSERT). Re-arm + the availability copy,
                            // never the misleading "sync failed" message.
                            setState(() => _isSubmitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(tr(
                                  context,
                                  fr: "Ce professionnel est actuellement indisponible. "
                                      "Réessayez plus tard.",
                                  ar: 'هذا المحترف غير متاح حاليًا. حاول مجددًا لاحقًا.',
                                )),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          if (outcome != RequestSubmitOutcome.sent) {
                            // BACKEND REFUSAL (CodeRabbit): the order lives
                            // LOCAL-ONLY — the success screen would lie about
                            // the pro having received it. Re-arm the button so
                            // the same draft can be retried.
                            setState(() => _isSubmitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(tr(
                                  context,
                                  fr: "Demande enregistrée sur cet appareil, mais la synchronisation a échoué. Réessayez.",
                                  ar: 'تم حفظ الطلب على هذا الجهاز، لكن فشلت المزامنة. حاول مجدداً.',
                                )),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          // The order exists: its photos can now be sent. The
                          // order stands even when they fail - say so.
                          final messenger = ScaffoldMessenger.of(context);
                          final photosFailed = tr(
                            context,
                            fr: "Demande envoyée, mais des photos n'ont pas pu être transmises. Envoyez-les dans le chat après l'acceptation.",
                            ar: 'تم إرسال الطلب، لكن تعذّر إرسال بعض الصور. أرسلها في المحادثة بعد القبول.',
                          );
                          // Offline, the photos leave with the order.
                          final missing =
                              RequestStore.isWaitingForNetwork(request.id)
                                  ? 0
                                  : await OrderPhotoService.sendPhotos(request);
                          if (missing > 0) {
                            messenger.showSnackBar(
                                SnackBar(content: Text(photosFailed)));
                          }
                          if (!context.mounted) return;
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  RequestSentScreen(requestId: request.id),
                            ),
                            (r) => r.isFirst,
                          );
                        },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary),
                  child: Text(
                      tr(context, fr: 'Envoyer la demande', ar: 'إرسال الطلب')),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.slate400),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                Text(value,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
