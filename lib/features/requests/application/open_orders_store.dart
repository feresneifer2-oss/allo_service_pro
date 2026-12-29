import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_profile_store.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/subscription_store.dart';
import 'package:allo_service_pro/features/professionals/data/professionals_repository.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/data/open_orders_repository.dart';
import 'package:allo_service_pro/features/requests/data/orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';

/// Orders that belong to the first professional who accepts them.
///
/// The client [send]s one; a professional sees [offers], then [take]s or
/// [dismiss]es them. Once taken it is an ordinary order of [RequestStore].
class OpenOrdersStore {
  OpenOrdersStore._();

  // ── Client ─────────────────────────────────────────────────────────────

  /// Id of the last order sent from this phone.
  static String? lastSentId;

  /// Professionals of [serviceId] in [governorate], by the rule the server
  /// applies. `null` while the list is not loaded.
  static ({int total, int available})? matching(
      String serviceId, String governorate) {
    final pros = ProfessionalsRepository.all;
    if (pros.isEmpty) return null;
    final found = pros.where((p) =>
        p.serviceIds.contains(serviceId) && p.zones.contains(governorate));
    return (
      total: found.length,
      available: found.where((p) => p.availableNow).length,
    );
  }

  /// Nothing is kept on the phone unless the server took the order.
  static Future<({OpenOrderOutcome outcome, int reached})> send(
      ServiceRequest draft) async {
    final answer = await OpenOrdersRepository.create(draft);
    if (answer.outcome != OpenOrderOutcome.sent) return answer;
    lastSentId = draft.id;
    // The live connection may have brought it first, already accepted.
    if (RequestStore.byId(draft.id) == null) {
      RequestStore.applyRemoteOrder(draft);
    }
    NotificationStore.notifyRequestSent(draft.id, draft.customerId);
    return answer;
  }

  // ── Professional ───────────────────────────────────────────────────────

  /// What the signed-in professional may accept right now.
  static final offers = ValueNotifier<List<ServiceRequest>>(const []);

  static int _lastRefresh = 0;

  /// Reads the list again. Without an answer what is shown stays, and the
  /// result is `false`.
  static Future<bool> refresh() async {
    final me = UserStore.user.value;
    if (me == null || !me.isProfessional) return false;
    final turn = ++_lastRefresh;
    final list = await OpenOrdersRepository.fetchOffers();
    // A newer refresh, or a sign-out, happened meanwhile.
    if (list == null || turn != _lastRefresh) return false;
    offers.value = list;
    NotificationStore.syncOffers(list, me.id);
    return true;
  }

  static Future<TakeOutcome> take(String id) async {
    final answer = await OpenOrdersRepository.take(id);
    switch (answer.outcome) {
      case TakeOutcome.taken:
        ProProfileStore.tokens.value = answer.balance;
        ProProfileStore.tokensConsumed.value = true;
        await ProProfileStore.persistToPrefs();
        // Now readable in full: address, client, chat.
        final order = await OrdersRepository.fetchOrderById(id);
        if (order != null) {
          RequestStore.applyRemoteOrder(order);
        } else {
          unawaited(RequestStore.hydrateFromSupabase());
        }
        if (!SubscriptionStore.isPaidSubscriber.value) {
          NotificationStore.notifyTokenDeduction(
              id, answer.balance, UserStore.user.value?.id ?? '');
        }
        _remove(id);
      case TakeOutcome.tooLate:
        _remove(id);
      case TakeOutcome.noTokens:
      case TakeOutcome.failed:
        break;
    }
    return answer.outcome;
  }

  static Future<bool> dismiss(String id) async {
    final done = await OpenOrdersRepository.dismiss(id);
    if (done) _remove(id);
    return done;
  }

  static void _remove(String id) {
    _lastRefresh++; // an answer still on its way may contain it
    offers.value = [
      for (final o in offers.value)
        if (o.id != id) o,
    ];
    NotificationStore.syncOffers(offers.value, UserStore.user.value?.id ?? '');
  }

  /// Sign-out.
  static void reset() {
    _lastRefresh++;
    lastSentId = null;
    offers.value = const [];
  }
}
