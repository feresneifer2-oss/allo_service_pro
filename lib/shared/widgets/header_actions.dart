import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/notifications/presentation/notifications_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Language switch, shown in the header of both roles.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tr(context, fr: 'Langue', ar: 'اللغة'),
        onPressed: () => _pick(context),
        icon: const Icon(Icons.language_rounded),
      );

  void _pick(BuildContext context) {
    final currentCode = appLocale.value.languageCode;
    const options = <String, String>{
      'fr': 'Français',
      'ar': 'العربية',
    };
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final code in options.keys)
              ListTile(
                leading: Icon(
                  code == currentCode
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: AppColors.primary,
                ),
                title: Text(options[code]!),
                onTap: () {
                  setLocale(Locale(code));
                  Navigator.pop(sheetContext);
                },
              ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

/// Bell with the number of unread messages, shown in the header of both roles.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: NotificationStore.notifications,
        builder: (context, List notifications, _) {
          // Role-routed badge: only notifications addressed to the
          // CURRENT role (client / professional) count here.
          final unread = NotificationStore.getNotificationsForCurrentUser()
              .where((n) => !n.isRead)
              .length;
          return Stack(
            children: [
              IconButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                ),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
              if (unread > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 16),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
}
