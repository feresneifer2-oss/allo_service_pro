import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:allo_service_pro/core/error/app_error_handler.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';

/// Permanent, self-service account deletion (required by the app stores).
class AccountDeletionService {
  AccountDeletionService._();

  /// Removes the uploaded files, then the account (every row cascades), then
  /// everything stored on this device. `false` = nothing was confirmed
  /// deleted by the server and the session is kept.
  static Future<bool> deleteMyAccount() async {
    if (SupabaseAuthService.isConfigured) {
      if (SupabaseAuthService.currentUserId == null) return false;
      final client = Supabase.instance.client;
      try {
        // Files first: once the account is gone nothing may delete them.
        final files = await client.rpc('my_storage_objects') as List<dynamic>;
        final byBucket = <String, List<String>>{};
        for (final f in files.cast<Map<String, dynamic>>()) {
          byBucket
              .putIfAbsent(f['bucket_id'] as String, () => <String>[])
              .add(f['name'] as String);
        }
        for (final entry in byBucket.entries) {
          await client.storage.from(entry.key).remove(entry.value);
        }
        await client.rpc('delete_my_account');
      } catch (e, st) {
        AppErrorHandler.report(e, st,
            context: 'AccountDeletionService.deleteMyAccount');
        return false;
      }
      // The user no longer exists: drop the token locally, without asking the
      // server to revoke it.
      try {
        await client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // The session is dead server-side anyway.
      }
    }
    await UserStore.signOutAndReset();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    return true;
  }
}
