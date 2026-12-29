import 'package:allo_service_pro/core/services/push_notifier.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:allo_service_pro/core/error/app_error_handler.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';

/// Server side of the support tickets (Phase 10C). Row-level security gives a
/// user their own tickets and an administrator all of them.
class SupportRepository {
  SupportRepository._();

  static bool get isConfigured => SupabaseAuthService.isConfigured;
  static String? get currentUserId => SupabaseAuthService.currentUserId;

  static SupabaseClient get _db => Supabase.instance.client;

  /// Every visible ticket with its messages, or `null` when unreachable.
  static Future<List<Map<String, dynamic>>?> fetchTickets() => _guard(
        'fetchTickets',
        () async => List<Map<String, dynamic>>.from(await _db
            .from('support_tickets')
            .select('*, support_messages(from_admin, body, created_at)')
            .order('created_at')),
      );

  /// Creates a ticket and its first message; returns the ticket id.
  static Future<String?> createTicket({
    required String senderName,
    required bool isPro,
    required String subject,
    required String message,
  }) =>
      _guard('createTicket', () async {
        final row = await _db
            .from('support_tickets')
            .insert(<String, dynamic>{
              'sender_name': senderName,
              'is_pro': isPro,
              'subject': subject,
            })
            .select('id')
            .single();
        final id = row['id'] as String;
        await _db.from('support_messages').insert(<String, dynamic>{
          'ticket_id': id,
          'body': message,
        });
        return id;
      });

  static Future<bool> addMessage(
    String ticketId,
    String body, {
    required bool fromAdmin,
  }) async =>
      await _guard('addMessage', () async {
        final row = await _db
            .from('support_messages')
            .insert(<String, dynamic>{
              'ticket_id': ticketId,
              'from_admin': fromAdmin,
              'body': body,
            })
            .select('id')
            .single();
        if (fromAdmin) PushNotifier.supportReply(row['id'] as String);
        return true;
      }) ??
      false;

  static Future<bool> resolve(String ticketId) async =>
      await _guard('resolve', () async {
        final rows = await _db
            .from('support_tickets')
            .update(<String, dynamic>{'status': 'resolved'})
            .eq('id', ticketId)
            .select('id');
        return rows.isNotEmpty;
      }) ??
      false;

  static Future<T?> _guard<T>(String what, Future<T> Function() run) async {
    if (!isConfigured || currentUserId == null) return null;
    try {
      return await run();
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'SupportRepository.$what');
      return null;
    }
  }
}
