import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/chat/presentation/chat_screen.dart';
import 'package:allo_service_pro/features/chat/presentation/widgets/chat_closed_notice.dart';
import 'package:allo_service_pro/features/rating/presentation/rating_screen.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/cancel_request_button.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/order_photos_strip.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/professional_label.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/info_tile.dart';
import 'package:allo_service_pro/shared/widgets/primary_action_button.dart';
import 'package:allo_service_pro/shared/widgets/request_stepper.dart';
import 'package:allo_service_pro/shared/widgets/status_badge.dart';

class RequestDetailScreen extends StatelessWidget {
  const RequestDetailScreen({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ServiceRequest>>(
      valueListenable: RequestStore.requests,
      builder: (context, _, __) {
        final request = RequestStore.byId(requestId);
        if (request == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text(tr(context,
                  fr: 'Demande introuvable', ar: 'الطلب غير موجود')),
            ),
          );
        }

        final service =
            tr(context, fr: request.serviceTitleFr, ar: request.serviceTitleAr);
        final date =
            '${request.dateTime.day}/${request.dateTime.month}/${request.dateTime.year}';
        final time =
            '${request.dateTime.hour.toString().padLeft(2, '0')}:${request.dateTime.minute.toString().padLeft(2, '0')}';

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            title: Text(tr(context, fr: 'Ma demande', ar: 'طلبي')),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          service,
                          style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                      StatusBadge(
                          status: request.status, expired: request.isExpired),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    professionalLabel(context, request),
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                  // Uber-style live progress: Pending ➔ Accepted ➔ En Route
                  // ➔ In Progress ➔ Completed.
                  RequestStepper(
                    status: request.status,
                    open: request.isOpen,
                    expired: request.isExpired,
                  ),
                  const SizedBox(height: 24),
                  InfoTile(
                    icon: Icons.calendar_month_rounded,
                    label:
                        tr(context, fr: 'Date & Heure', ar: 'التاريخ والوقت'),
                    value: '$date • $time',
                  ),
                  InfoTile(
                    icon: Icons.location_on_rounded,
                    label: tr(context, fr: 'Lieu', ar: 'المكان'),
                    value: ownDirection(request.address),
                  ),
                  if (request.message.isNotEmpty)
                    InfoTile(
                      icon: Icons.message_rounded,
                      label: tr(context, fr: 'Message', ar: 'الرسالة'),
                      value: request.message,
                    ),
                  if (request.photoPaths.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OrderPhotosStrip(
                      requestId: request.id,
                      paths: request.photoPaths,
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (RequestStore.isChatAllowed(request.id))
                    PrimaryActionButton(
                      label:
                          tr(context, fr: 'Ouvrir le chat', ar: 'فتح المحادثة'),
                      icon: Icons.chat_rounded,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(requestId: request.id),
                          ),
                        );
                      },
                    ),
                  ChatClosedNotice(requestId: request.id),
                  if (request.status == RequestStatus.completed &&
                      request.rating == null) ...[
                    const SizedBox(height: 12),
                    PrimaryActionButton(
                      label: tr(context, fr: 'Évaluer', ar: 'قيّم'),
                      icon: Icons.star_rounded,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RatingScreen(requestId: request.id),
                          ),
                        );
                      },
                      backgroundColor: AppColors.secondary,
                    ),
                  ],
                  if (CancelRequestButton.isAvailable(request.status) &&
                      !request.isExpired) ...[
                    const SizedBox(height: 12),
                    CancelRequestButton(request: request),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
