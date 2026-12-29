import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/auth/application/email_otp_service.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/validators.dart';

import '../application/user_store.dart';
import 'login_screen.dart';
import 'otp_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    // The e-mail address is the authentication identity since the switch to
    // Email OTP: it keys the credential record and receives the 6-digit
    // code. No phone is collected here — a pro's contact number is entered
    // later at pro registration.
    final email = _emailController.text.trim();

    // Release gate: refuse to mint a credential record when no OTP delivery
    // channel exists for this build (release/profile without a wired SMTP
    // provider). A record whose code could never arrive must never exist.
    try {
      EmailOtpService.requireDeliveryChannel();
    } on EmailOtpUnavailableException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context,
              fr: 'Inscription indisponible : service e-mail non configuré.',
              ar: 'التسجيل غير متاح: خدمة البريد غير مهيأة.')),
        ),
      );
      return;
    }

    final registered = UserStore.register(
      name: _nameController.text.trim(),
      email: email,
      password: _passwordController.text,
    );
    if (!registered) {
      // Account already exists. Recovery path for abandoned registrations:
      // when the record was never verified AND the submitted password matches
      // it, the user most likely dropped off at the OTP step — resume the
      // handshake (same OTP screen) instead of dead-ending them with a generic
      // duplicate error.
      //
      // The password proof is mandatory: without it anyone could claim an
      // unverified e-mail and, in demo mode, read the issued code off screen.
      // The e-mail must also still be unverified, so a REAL account can never
      // be re-registered over.
      //
      // NO code is issued here (CodeRabbit): [OtpScreen] owns the very first
      // send and ADOPTS a still-valid code instead of burning it. Issuing one
      // at this point would be invalidated one frame later by that screen's
      // initState — the user would then hold a code (mailbox, demo banner) the
      // app no longer accepts. The delivery channel was already proven above
      // by [EmailOtpService.requireDeliveryChannel].
      final resumable = !UserStore.isEmailVerified(email) &&
          UserStore.matchesPassword(
              email: email, password: _passwordController.text);
      if (resumable) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(
              email: email,
              pendingPassword: _passwordController.text.trim(),
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tr(context,
                fr: 'Cet e-mail est déjà utilisé.',
                ar: 'هذا البريد مستعمل بالفعل.'))),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: email,
          pendingPassword: _passwordController.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text(
                  tr(context, fr: 'Créer un compte', ar: 'إنشاء حساب'),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context,
                      fr: 'Bienvenue sur Allo Service 👋',
                      ar: 'مرحبًا بك في ألو سيرفيس 👋'),
                  style: TextStyle(
                    fontSize: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 36),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText:
                        tr(context, fr: 'Nom complet', ar: 'الاسم الكامل'),
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 2) {
                      return tr(context,
                          fr: 'Entrez votre nom complet',
                          ar: 'أدخل اسمك الكامل');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: tr(context,
                        fr: 'Adresse e-mail', ar: 'البريد الإلكتروني'),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) => AppValidators.email(v, context),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    hintText:
                        tr(context, fr: 'Mot de passe', ar: 'كلمة المرور'),
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.length < 6) {
                      return tr(context,
                          fr: 'Minimum 6 caractères', ar: '6 أحرف على الأقل');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscureConfirm,
                  decoration: InputDecoration(
                    hintText: tr(context,
                        fr: 'Confirmation', ar: 'تأكيد كلمة المرور'),
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (v != _passwordController.text) {
                      return tr(context,
                          fr: 'Les mots de passe ne correspondent pas',
                          ar: 'كلمتا المرور غير متطابقتين');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _submit,
                    child: Text(tr(context, fr: 'Continuer', ar: 'متابعة')),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Column(
                    children: [
                      Text(
                        tr(context,
                            fr: 'Vous avez déjà un compte ?',
                            ar: 'لديك حساب بالفعل؟'),
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginScreen(),
                            ),
                          );
                        },
                        child: Text(tr(context,
                            fr: 'Se connecter', ar: 'تسجيل الدخول')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
