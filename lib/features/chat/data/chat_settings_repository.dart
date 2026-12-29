import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:allo_service_pro/core/error/app_error_handler.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';

/// How long a chat stays open after the appointment: chosen by the
/// administrator, kept on the server, obeyed by every phone.
class ChatSettingsRepository {
  ChatSettingsRepository._();

  static const String _column = 'chat_close_hours';

  static Future<void> hydrate() async {
    if (SupabaseAuthService.currentUserId == null) return;
    try {
      final row = await Supabase.instance.client
          .from('app_settings')
          .select(_column)
          .maybeSingle();
      final hours = row?[_column];
      if (hours is int) ChatStore.setExpiryHours(hours);
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'ChatSettingsRepository.hydrate');
    }
  }

  /// `false` = refused by the server, nothing changes.
  static Future<bool> save(int hours) async {
    if (SupabaseAuthService.isConfigured) {
      try {
        final rows = await Supabase.instance.client
            .from('app_settings')
            .update({_column: hours})
            .eq('id', true)
            .select(_column);
        if (rows.isEmpty) return false;
      } catch (e, st) {
        AppErrorHandler.report(e, st, context: 'ChatSettingsRepository.save');
        return false;
      }
    }
    ChatStore.setExpiryHours(hours);
    return true;
  }
}
