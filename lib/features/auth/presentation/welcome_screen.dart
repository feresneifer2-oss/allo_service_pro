import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/allo_service_logo.dart';

import 'register_screen.dart';
import 'login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Language first: everything after this page follows it.
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: () => setLocale(Locale(
                            appLocale.value.languageCode == 'ar'
                                ? 'fr'
                                : 'ar')),
                        icon: const Icon(Icons.language_rounded, size: 20),
                        label: Text(tr(context, fr: 'العربية', ar: 'Français')),
                      ),
                    ),
                    const Spacer(flex: 2),
                    const AlloServiceLogo(showTagline: true),
                    const SizedBox(height: 48),
                    Text(
                      tr(context, fr: 'Bienvenue', ar: 'مرحبًا'),
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(context,
                          fr: 'Trouvez un professionnel près de chez vous, partout en Tunisie.',
                          ar: 'اعثر على محترف قريب منك في كل أنحاء تونس.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                    const Spacer(flex: 3),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                        child: FittedBox(
                          child: Text(
                              tr(context, fr: 'Inscription', ar: 'إنشاء حساب')),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const LoginScreen()),
                        ),
                        child: FittedBox(
                          child: Text(tr(context,
                              fr: 'Se connecter', ar: 'تسجيل الدخول')),
                        ),
                      ),
                    ),
                    const Spacer(flex: 1),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
