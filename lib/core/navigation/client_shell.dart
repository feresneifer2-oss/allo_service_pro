import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:allo_service_pro/core/navigation/notification_target.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/account/account_block.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/auth/presentation/welcome_screen.dart';
import 'package:allo_service_pro/features/home/presentation/home_screen.dart';
import 'package:allo_service_pro/features/profile/presentation/customer_profile_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/request_list_screen.dart';
import 'package:allo_service_pro/features/search/presentation/search_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/support_info.dart';

class ClientShell extends StatefulWidget {
  const ClientShell({super.key});

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell>
    with ClosesPagesWhenBlocked, OpensTappedNotification {
  int _index = 0;

  final _screens = const [
    HomeScreen(),
    SearchScreen(),
    RequestListScreen(),
    MessagesListScreen(),
    CustomerProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final me = UserStore.user.value;
    return ListenableBuilder(
      // Ban gate: the shell is swapped for a locked screen while the server
      // says the account is frozen, and back once it is re-activated.
      listenable:
          Listenable.merge([AccountBlock.blocked, AdminStore.suspendedClients]),
      builder: (_, __) {
        if (AccountBlock.blocked.value ||
            AdminStore.isClientSuspended(me?.id)) {
          return const _AccountLockedScreen();
        }
        return _buildShell(context);
      },
    );
  }

  Widget _buildShell(BuildContext context) {
    return Scaffold(
      // IndexedStack keeps every tab's scroll position, search text and
      // form state alive while switching (Uber-style persistent tabs).
      body: IndexedStack(
        index: _index,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        indicatorColor: AppColors.secondarySurface,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon:
                const Icon(Icons.home_rounded, color: AppColors.primary),
            label: tr(context, fr: 'Accueil', ar: 'الرئيسية'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.search_rounded),
            selectedIcon:
                const Icon(Icons.search_rounded, color: AppColors.primary),
            label: tr(context, fr: 'Recherche', ar: 'بحث'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long_rounded,
                color: AppColors.primary),
            label: tr(context, fr: 'Demandes', ar: 'الطلبات'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon:
                const Icon(Icons.chat_bubble_rounded, color: AppColors.primary),
            label: tr(context, fr: 'Messages', ar: 'الرسائل'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon:
                const Icon(Icons.person_rounded, color: AppColors.primary),
            label: tr(context, fr: 'Profil', ar: 'الملف'),
          ),
        ],
      ),
    );
  }
}

/// Full-screen "account frozen" lock shown to a client while the admin keeps
/// them suspended. It listens on AdminStore.suspendedClients through the
/// enclosing shell, so it unlocks automatically on re-activation.
class _AccountLockedScreen extends StatelessWidget {
  const _AccountLockedScreen();

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppColors.slate900,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_rounded,
                        color: AppColors.error, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      tr(context, fr: 'Compte suspendu', ar: 'الحساب مجمَّد'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(context,
                          fr: 'Votre compte a été suspendu par l\'administration. '
                              'Contacter le support pour plus de détails.',
                          ar: 'تم تجميد حسابك من طرف الإدارة. '
                              'راسل الدعم الفني للمزيد من التفاصيل.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.slate400, fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    const SupportInfo(),
                    const SizedBox(height: 24),
                    // Escape hatch: a suspended user is NOT trapped — they can
                    // always wipe the local session and land back on the auth
                    // entry point (same flow as the settings LogoutTile).
                    OutlinedButton.icon(
                      onPressed: () async {
                        // GUARDED NAVIGATION: on a `false` the persisted cleanup
                        // failed — the session stays ALIVE, so navigating to
                        // Welcome would strand the user. Surface a retry prompt.
                        final messenger = ScaffoldMessenger.of(context);
                        final signedOut = await UserStore.signOutAndReset();
                        if (!context.mounted) return;
                        if (!signedOut) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(tr(context,
                                  fr: 'Déconnexion impossible pour le moment — réessayez.',
                                  ar: 'تعذّر تسجيل الخروج حالياً — حاول مجدداً.')),
                              backgroundColor: AppColors.error,
                            ),
                          );
                          return;
                        }
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const WelcomeScreen()),
                          (route) => false,
                        );
                      },
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: Text(
                        tr(context, fr: 'Déconnexion', ar: 'تسجيل الخروج'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}
