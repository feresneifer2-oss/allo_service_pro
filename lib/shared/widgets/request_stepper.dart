import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Uber-style horizontal progress stepper:
/// Pending ➔ Accepted ➔ En Route ➔ Arrived ➔ In Progress ➔ Completed.
/// Cancelled/refused fall back to showing the current stage in red.
class RequestStepper extends StatelessWidget {
  const RequestStepper({
    super.key,
    required this.status,
    this.open = false,
    this.expired = false,
  });

  final RequestStatus status;

  /// Sent to every matching professional, accepted by nobody yet.
  final bool open;

  /// Still open when the appointment came.
  final bool expired;

  static const _stages =
      <RequestStatus, ({IconData icon, String fr, String ar})>{
    RequestStatus.pending: (
      icon: Icons.schedule_rounded,
      fr: 'En attente',
      ar: 'قيد الانتظار',
    ),
    RequestStatus.accepted: (
      icon: Icons.check_circle_outline_rounded,
      fr: 'Acceptée',
      ar: 'مقبول',
    ),
    RequestStatus.enRoute: (
      icon: Icons.directions_car_rounded,
      fr: 'En route',
      ar: 'في الطريق',
    ),
    RequestStatus.arrived: (
      icon: Icons.where_to_vote_rounded,
      fr: 'Arrivé',
      ar: 'وصل',
    ),
    RequestStatus.inProgress: (
      icon: Icons.construction_rounded,
      fr: 'En cours',
      ar: 'جاري العمل',
    ),
    RequestStatus.completed: (
      icon: Icons.task_alt_rounded,
      fr: 'Terminée',
      ar: 'مكتمل',
    ),
  };

  static const _order = [
    RequestStatus.pending,
    RequestStatus.accepted,
    RequestStatus.enRoute,
    RequestStatus.arrived,
    RequestStatus.inProgress,
    RequestStatus.completed,
  ];

  int get _currentIndex {
    if (_order.contains(status)) return _order.indexOf(status);
    // Cancelled / refused → stay visually at the pending stage, shown red.
    return 0;
  }

  bool get _isFailed =>
      expired ||
      status == RequestStatus.cancelled ||
      status == RequestStatus.refused;

  ({String fr, String ar}) get _hint => switch (status) {
        RequestStatus.pending when expired => (
            fr: "Aucun pro n'a accepté à temps. Envoyez une nouvelle demande avec une autre heure.",
            ar: 'لم يقبل أي محترف في الوقت المحدد. أرسل طلبًا جديدًا بموعد آخر.',
          ),
        RequestStatus.pending when open => (
            fr: 'Tous les pros du gouvernorat la voient. Le premier qui accepte s\'en occupe.',
            ar: 'يراه كل محترفي الولاية. أول من يقبل يتكفل به.',
          ),
        RequestStatus.pending => (
            fr: 'Le professionnel va répondre à votre demande.',
            ar: 'سيرد المحترف على طلبك.',
          ),
        RequestStatus.accepted => (
            fr: 'Votre rendez-vous est confirmé.',
            ar: 'تم تأكيد موعدك.',
          ),
        RequestStatus.enRoute => (
            fr: 'Le professionnel est en route vers vous.',
            ar: 'المحترف في الطريق إليك.',
          ),
        RequestStatus.arrived => (
            fr: 'Le professionnel est à votre adresse.',
            ar: 'المحترف في عنوانك.',
          ),
        RequestStatus.inProgress => (
            fr: 'Le service est en cours.',
            ar: 'الخدمة جارية.',
          ),
        RequestStatus.completed => (
            fr: 'Le service est terminé. Merci !',
            ar: 'انتهت الخدمة. شكرًا!',
          ),
        RequestStatus.refused => (
            fr: "Le professionnel n'est pas disponible. Choisissez-en un autre.",
            ar: 'المحترف غير متاح. اختر محترفًا آخر.',
          ),
        RequestStatus.cancelled => (
            fr: 'Cette demande a été annulée.',
            ar: 'تم إلغاء هذا الطلب.',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final hint = tr(context, fr: _hint.fr, ar: _hint.ar);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: _isFailed
          ? Row(
              children: [
                const Icon(Icons.cancel_rounded, color: AppColors.error),
                const SizedBox(width: 12),
                Expanded(child: Text(hint)),
              ],
            )
          : Column(
              children: [
                for (var i = 0; i < _order.length; i++)
                  _StepRow(
                    icon: _stages[_order[i]]!.icon,
                    label: tr(context,
                        fr: _stages[_order[i]]!.fr, ar: _stages[_order[i]]!.ar),
                    hint: i == _currentIndex ? hint : null,
                    state:
                        i < _currentIndex || status == RequestStatus.completed
                            ? _StepState.done
                            : i == _currentIndex
                                ? _StepState.current
                                : _StepState.upcoming,
                    isLast: i == _order.length - 1,
                  ),
              ],
            ),
    );
  }
}

enum _StepState { upcoming, current, done }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.label,
    required this.hint,
    required this.state,
    required this.isLast,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final _StepState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final upcoming = state == _StepState.upcoming;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: upcoming ? AppColors.background : AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: upcoming ? AppColors.border : AppColors.primary),
                ),
                child: Icon(
                  state == _StepState.done ? Icons.check_rounded : icon,
                  size: 16,
                  color: upcoming ? AppColors.slate400 : Colors.white,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: state == _StepState.done
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 3, bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: state == _StepState.current
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: upcoming
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (hint != null)
                    Text(
                      hint!,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
