import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/auth/data/profile_repository.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/validators.dart';

/// Name and phone of the signed-in client.
Future<void> showEditProfileSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _EditProfileSheet(),
    );

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet();

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(text: UserStore.user.value?.name ?? '');
  final _phone = TextEditingController(text: UserStore.user.value?.phone ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = UserStore.user.value;
    if (_busy || user == null || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final name = _name.text.trim();
    final phone = _phone.text.trim().isEmpty
        ? ''
        : AppValidators.normalizePhone(_phone.text);
    // Server first: the professional reads the name from there.
    final uid = SupabaseAuthService.currentUserId;
    final ok = !SupabaseAuthService.isConfigured ||
        (uid != null &&
            await ProfileRepository.upsertProfile(
              id: uid,
              email: user.email ?? '',
              name: name,
              phone: phone,
              session: null,
            ));
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,
            fr: 'Modification impossible. Vérifiez votre connexion et réessayez.',
            ar: 'تعذّر التعديل. تحقق من الاتصال وحاول مجددًا.')),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    await UserStore.updateContact(name: name, phone: phone);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, fr: 'Modifier mon profil', ar: 'تعديل ملفي'),
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr(context, fr: 'Nom complet', ar: 'الاسم الكامل'),
                ),
                validator: (v) => (v ?? '').trim().length < 2
                    ? tr(context,
                        fr: 'Entrez votre nom complet', ar: 'أدخل اسمك الكامل')
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: tr(context,
                      fr: 'Téléphone (optionnel)', ar: 'الهاتف (اختياري)'),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? null
                    : AppValidators.tunisianPhone(v, context),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _busy ? null : _save,
                child: Text(tr(context, fr: 'Enregistrer', ar: 'حفظ')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
