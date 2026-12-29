import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:allo_service_pro/core/error/app_error_handler.dart';
import 'package:allo_service_pro/core/services/push_notifier.dart';
import 'package:allo_service_pro/features/requests/data/orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';

enum OpenOrderOutcome { sent, noProfessional, tooMany, failed }

enum TakeOutcome { taken, tooLate, noTokens, failed }

/// Server calls for the orders sent to every matching professional
/// (Phase 10K). The server alone decides who receives one and who was first.
class OpenOrdersRepository {
  OpenOrdersRepository._();

  @visibleForTesting
  static Future<dynamic> Function(String name, Map<String, dynamic> params)?
      debugRpc;

  static bool get isConfigured =>
      debugRpc != null || OrdersRepository.isConfigured;

  static Future<dynamic> _rpc(String name,
          [Map<String, dynamic> params = const {}]) =>
      debugRpc?.call(name, params) ??
      Supabase.instance.client.rpc(name, params: params);

  /// Sends [draft]. `reached` counts the professionals who received it right
  /// now: 0 when they are all unavailable (they get it when they come back).
  static Future<({OpenOrderOutcome outcome, int reached})> create(
      ServiceRequest draft) async {
    try {
      final reached = await _rpc('create_open_order', {
        'p_id': draft.id,
        'p_service_id': draft.serviceId,
        'p_service_title_fr': draft.serviceTitleFr,
        'p_service_title_ar': draft.serviceTitleAr,
        'p_governorate': draft.governorate,
        'p_scheduled_at': draft.dateTime.toUtc().toIso8601String(),
        'p_address': draft.address,
        'p_description': draft.message,
      });
      PushNotifier.order(draft.id);
      return (
        outcome: OpenOrderOutcome.sent,
        reached: (reached as num).toInt(),
      );
    } catch (e, st) {
      final text = '$e';
      if (text.contains('no_professional')) {
        return (outcome: OpenOrderOutcome.noProfessional, reached: 0);
      }
      if (text.contains('too_many_open_orders')) {
        return (outcome: OpenOrderOutcome.tooMany, reached: 0);
      }
      AppErrorHandler.report(e, st, context: 'OpenOrdersRepository.create');
      return (outcome: OpenOrderOutcome.failed, reached: 0);
    }
  }

  /// What the signed-in professional may accept, without the address and the
  /// client's name. `null` when the server did not answer.
  static Future<List<ServiceRequest>?> fetchOffers() async {
    if (!isConfigured) return null;
    try {
      final rows = await _rpc('pro_open_orders') as List;
      return [
        for (final row in rows)
          if (OrdersRepository.fromRow((row as Map).cast<String, dynamic>())
              case final offer?)
            offer,
      ];
    } catch (e, st) {
      AppErrorHandler.report(e, st,
          context: 'OpenOrdersRepository.fetchOffers');
      return null;
    }
  }

  /// `balance` is the new token balance, only when the order was taken.
  static Future<({TakeOutcome outcome, int balance})> take(String id) async {
    try {
      final balance =
          await _rpc('pro_take_open_order', {'p_order_id': id}) as num;
      PushNotifier.order(id);
      return (outcome: TakeOutcome.taken, balance: balance.toInt());
    } catch (e, st) {
      final text = '$e';
      if (text.contains('order_taken')) {
        return (outcome: TakeOutcome.tooLate, balance: 0);
      }
      if (text.contains('insufficient_tokens')) {
        return (outcome: TakeOutcome.noTokens, balance: 0);
      }
      AppErrorHandler.report(e, st, context: 'OpenOrdersRepository.take');
      return (outcome: TakeOutcome.failed, balance: 0);
    }
  }

  static Future<bool> dismiss(String id) async {
    try {
      await _rpc('pro_dismiss_open_order', {'p_order_id': id});
      return true;
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'OpenOrdersRepository.dismiss');
      return false;
    }
  }
}
