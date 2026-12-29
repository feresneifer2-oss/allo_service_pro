import 'package:flutter/material.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/core/navigation/client_shell.dart';
import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/auth/data/profile_repository.dart';
import 'package:allo_service_pro/features/pro_registration/presentation/pro_registration_screen.dart';

class AccountTypeScreen extends StatefulWidget {
  const AccountTypeScreen({super.key});

  @override
  State<AccountTypeScreen> createState() => _AccountTypeScreenState();
}

class _AccountTypeScreenState extends State<AccountTypeScreen> {
  String? selectedType;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  context,
                  fr: "Comment utilisez-vous Allo Service ?",
                  ar: "كيفاش تحب تستعمل Allo Service؟",
                ),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  context,
                  fr: "Ce choix détermine votre expérience dans l'application.",
                  ar: "الاختيار هذا يحدد تجربتك في التطبيق.",
                ),
                style: const TextStyle(
                  fontSize: 17,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 35),
              _buildCard(
                icon: Icons.person_outline,
                title: tr(context, fr: "Client", ar: "أنا حريف"),
                subtitle: tr(
                  context,
                  fr: "Je cherche et réserve des services.",
                  ar: "نحب نلقى ونحجز خدمات.",
                ),
                value: "client",
              ),
              const SizedBox(height: 20),
              _buildCard(
                icon: Icons.work_outline,
                title: tr(context, fr: "Professionnel", ar: "أنا مهني"),
                subtitle: tr(
                  context,
                  fr: "Je propose mes services aux clients.",
                  ar: "نحب نقدم خدمات.",
                ),
                value: "pro",
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: selectedType == null
                      ? null
                      : () async {
                          // CAPTURE-BEFORE-AWAIT (CodeRabbit): the selection is
                          // read ONCE into a local AFTER the null check and
                          // BEFORE any await — `selectedType` is mutable widget
                          // state and could be rebuilt/changed while the async
                          // role write is in flight, which used to make the
                          // post-await branch (client vs pro routing) disagree
                          // with the role that was actually persisted.
                          final selection = selectedType;
                          if (selection == null) return;
                          final isClient = selection == 'client';
                          // A professional is announced by the registration
                          // form: until it is sent, the choice stays open.
                          if (isClient) {
                            await UserStore.setRole(UserRole.client);
                            await ProfileRepository.saveOwnRole('client');
                          }
                          if (!context.mounted) return;
                          if (isClient) {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const ClientShell()),
                            );
                          } else {
                            // Without a registered PRO account, land on
                            // the registration flow instead of an empty
                            // shell with a blank PRO code.
                            final account = UserStore.user.value;
                            final hasProAccount = account != null &&
                                (account.proCode?.isNotEmpty ?? false);

                            if (hasProAccount) {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const ProShell()),
                              );
                              return;
                            }
                            // Pushed, not replaced: whoever tapped the wrong
                            // card can come back.
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const ProRegistrationScreen()),
                            );
                          }
                        },
                  child: Text(
                    tr(context, fr: "Continuer", ar: "متابعة"),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
  }) {
    final selected = selectedType == value;

    return GestureDetector(
      onTap: () => setState(() => selectedType = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.blue600 : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .05),
              blurRadius: 15,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 65,
              height: 65,
              decoration: BoxDecoration(
                color: selected ? AppColors.blue600 : AppColors.primarySurface,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                icon,
                size: 32,
                color: selected ? Colors.white : AppColors.blue600,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.blue600 : Colors.grey,
                  width: 2,
                ),
                color: selected ? AppColors.blue600 : Colors.transparent,
              ),
              child: selected
                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
