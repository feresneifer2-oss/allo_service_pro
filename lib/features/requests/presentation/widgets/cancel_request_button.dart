import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Client-side cancellation, available until the work has started.
class CancelRequestButton extends StatefulWidget {
  const CancelRequestButton({super.key, required this.request});

  final ServiceRequest request;

  static bool isAvailable(RequestStatus status) =>
      status == RequestStatus.pending ||
      status == RequestStatus.accepted ||
      status == RequestStatus.enRoute ||
      status == RequestStatus.arrived;

  @override
  State<CancelRequestButton> createState() => _CancelRequestButtonState();
}

class _CancelRequestButtonState extends State<CancelRequestButton> {
  bool _busy = false;

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            tr(dialogContext, fr: 'Annuler la demande ?', ar: 'إلغاء الطلب؟')),
        content: Text(widget.request.isOpen
            ? tr(dialogContext,
                fr: 'Les pros ne la verront plus. Cette action est définitive.',
                ar:
                    'لن يراه المحترفون بعد الآن. لا يمكن التراجع عن هذا الإجراء.')
            : tr(dialogContext,
                fr: 'Le professionnel ne viendra pas. Cette action est définitive.',
                ar: 'لن يأتي المحترف. لا يمكن التراجع عن هذا الإجراء.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(dialogContext, fr: 'Garder', ar: 'الإبقاء عليه')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              tr(dialogContext, fr: 'Oui, annuler', ar: 'نعم، إلغاء'),
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final ok = await RequestStore.updateStatus(
        widget.request.id, RequestStatus.cancelled);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? tr(context, fr: 'Demande annulée', ar: 'تم إلغاء الطلب')
          : tr(context,
              fr: "L'annulation a échoué. Réessayez.",
              ar: 'فشل الإلغاء. حاول مجددًا.')),
      backgroundColor: ok ? null : AppColors.error,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _busy ? null : _cancel,
        icon: const Icon(Icons.close_rounded),
        label: Text(tr(context, fr: 'Annuler la demande', ar: 'إلغاء الطلب')),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
        ),
      ),
    );
  }
}
