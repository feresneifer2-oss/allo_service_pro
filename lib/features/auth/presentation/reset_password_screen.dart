import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/validators.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/presentation/otp_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Forgotten password: the new password is chosen here and applied by
/// [OtpScreen] once the code sent to the address proves who is asking.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final email = _email.text.trim().toLowerCase();
    var outcome = OtpSendOutcome.refused;
    try {
      // Never creates an account for an unknown address.
      outcome =
          await SupabaseAuthService.sendOtp(email, shouldCreateUser: false);
    } catch (e) {
      debugPrint('ResetPasswordScreen: code not sent: $e');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (outcome != OtpSendOutcome.sent) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(outcome == OtpSendOutcome.rateLimited
            ? tr(context,
                fr: 'Trop de tentatives. Réessayez dans quelques minutes.',
                ar: 'محاولات كثيرة. أعد المحاولة بعد بضع دقائق.')
            : tr(context,
                fr: "Impossible d'envoyer un code à cette adresse. Vérifiez l'e-mail et votre connexion.",
                ar: 'تعذّر إرسال رمز إلى هذا البريد. تحقّق من العنوان ومن الاتصال.')),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: email,
          createUserOnSend: false,
          codeAlreadySent: true,
          pendingPassword: _password.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context,
                      fr: 'Nouveau mot de passe', ar: 'كلمة مرور جديدة'),
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(context,
                      fr: 'Un code envoyé à votre e-mail confirmera le changement.',
                      ar: 'سيؤكد رمز مُرسل إلى بريدك هذا التغيير.'),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: tr(context,
                        fr: 'Adresse e-mail', ar: 'البريد الإلكتروني'),
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                  validator: (v) => AppValidators.email(v, context),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    hintText: tr(context,
                        fr: 'Nouveau mot de passe', ar: 'كلمة المرور الجديدة'),
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(_obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 6
                      ? tr(context,
                          fr: 'Minimum 6 caractères', ar: '6 أحرف على الأقل')
                      : null,
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                      tr(context, fr: 'Recevoir le code', ar: 'استلام الرمز')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
