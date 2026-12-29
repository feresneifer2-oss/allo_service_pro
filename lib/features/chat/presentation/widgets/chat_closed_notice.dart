import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';
import 'package:allo_service_pro/features/chat/models/chat_session.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Why a chat closed by itself, with the delay chosen by the administrator.
String chatExpiredText(BuildContext context) {
  final days = ChatStore.expiryHours ~/ 24;
  return tr(context,
      fr: 'Chat fermé : le rendez-vous est passé depuis plus de $days jours.',
      ar: 'أُغلقت المحادثة: مرّ على الموعد أكثر من $days أيام.');
}

/// Stands where the chat button was once the chat of a running order closed.
/// Nothing in every other case.
class ChatClosedNotice extends StatelessWidget {
  const ChatClosedNotice({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) {
    final status = RequestStore.byId(requestId)?.status;
    final running =
        status != null && status.isActive && status != RequestStatus.pending;
    if (!running ||
        ChatStore.closureStateOf(requestId) != ChatClosureReason.expired) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_rounded,
              size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(chatExpiredText(context),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
