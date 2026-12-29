import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/account/account_deletion_service.dart';
import 'package:allo_service_pro/features/auth/presentation/welcome_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// "Delete my account" entry of the client and professional settings.
class DeleteAccountTile extends StatelessWidget {
  const DeleteAccountTile({super.key});

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            tr(dialogContext, fr: 'Supprimer mon compte ?', ar: 'حذف حسابي؟')),
        content: Text(tr(dialogContext,
            fr: 'Votre compte, vos demandes, vos messages et vos photos '
                'seront supprimés définitivement. Impossible de revenir en '
                'arrière.',
            ar: 'سيتم حذف حسابك وطلباتك ورسائلك وصورك نهائيًا. لا يمكن '
                'التراجع.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(dialogContext, fr: 'Annuler', ar: 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              tr(dialogContext, fr: 'Supprimer', ar: 'حذف'),
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = tr(context,
        fr: 'Suppression impossible. Vérifiez votre connexion et réessayez.',
        ar: 'تعذّر الحذف. تحقق من الاتصال وحاول مجددًا.');
    final deleted = await AccountDeletionService.deleteMyAccount();
    if (!navigator.mounted) return;
    if (!deleted) {
      messenger.showSnackBar(
          SnackBar(content: Text(failed), backgroundColor: AppColors.error));
      return;
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.delete_forever_rounded, color: AppColors.error),
      title: Text(
        tr(context, fr: 'Supprimer mon compte', ar: 'حذف الحساب'),
        style: const TextStyle(color: AppColors.error),
      ),
      onTap: () => _confirmAndDelete(context),
    );
  }
}
