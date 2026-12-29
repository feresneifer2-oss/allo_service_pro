import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/application/verification_sync_service.dart';
import '../../features/chat/application/chat_store.dart';
import '../../features/chat/data/messages_repository.dart';
import '../../features/pro_dashboard/application/pro_availability_store.dart';
import '../../features/requests/application/open_orders_store.dart';
import '../../features/requests/application/request_store.dart';
import '../../features/requests/data/orders_repository.dart';

/// Supabase Realtime gateway — pushes live `orders`, `messages` and
/// `pro_availability` changes straight into the local stores so client & pro
/// screens update WITHOUT a manual refresh.
///
/// CHANNELS (all of them respect the server-side RLS: each identity receives
/// only the rows it may read):
///   • `realtime:public:orders`            → INSERT / UPDATE →
///     [RequestStore.applyRemoteOrder] (pure data merge + chat-gate mirror);
///   • `realtime:public:messages`          → INSERT →
///     [ChatStore.applyRemoteMessage] (id-deduped, self-echo suppressed);
///   • `realtime:public:pro_availability`  → INSERT / UPDATE →
///     [ProAvailabilityStore.applyRemoteRow] (the craftsman's durable
///     "accepts new requests" flag: it repaints the client-facing badges and,
///     when the row belongs to the signed-in pro, mirrors their OWN dashboard
///     indicator).
///   • `realtime:public:professionals` (R8 · Phase 10) → INSERT / UPDATE of the
///     CALLER'S OWN row (server-side filter `id=eq.<uid>`, RLS-scoped) →
///     [VerificationSyncService.syncNow] (force) re-reads the authoritative
///     status and navigation follows instantly. Without it an approval only
///     landed on boot / resume / a connectivity change — up to the 5-minute
///     cache TTL.
///   • `realtime:public:order_offers` → any change of the caller's own offers →
///     [OpenOrdersStore.refresh]: an open order appears, and disappears once
///     another professional took it.
///
/// LIFECYCLE: [start] is idempotent (safe to call again) and a no-op when
/// Supabase is not initialized (tests / offline demo builds). [stop] removes
/// the channels — used on sign-out so a signed-out device stops ingesting.
class SupabaseRealtimeService {
  SupabaseRealtimeService._();

  static RealtimeChannel? _ordersChannel;
  static RealtimeChannel? _messagesChannel;
  static RealtimeChannel? _availabilityChannel;
  static RealtimeChannel? _professionalsChannel;
  static RealtimeChannel? _offersChannel;

  /// Monotonic BINDING GENERATION.
  ///
  /// Incremented on every [start] and every [stop], and captured by each
  /// callback closure at bind time. A callback whose captured generation no
  /// longer matches the current one is a STALE delivery — an event that was
  /// already in flight while its channel was being removed (sign-out) or
  /// while the subscription was being rebound to another identity — and is
  /// rejected before it can merge a foreign account's row into the stores.
  static int _generation = 0;

  static bool get isConfigured {
    try {
      Supabase.instance.client.auth.currentSession;
      return true;
    } catch (_) {
      return false;
    }
  }

  static void start() {
    if (!isConfigured) {
      debugPrint('RealtimeService: Supabase not initialized — '
          'channels not bound (local-only mode).');
      return;
    }
    if (_ordersChannel != null) return; // idempotent rebind guard

    final client = Supabase.instance.client;
    // Generation captured by BOTH callbacks below: a delivery that outlives
    // this binding (channel removed, or rebound to another identity) carries
    // a stale generation and is rejected before touching the stores.
    _generation++;
    final generation = _generation;

    // ── ORDERS: instant status changes / new orders ──
    _ordersChannel = client
        .channel('realtime:public:orders')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (payload) {
            // STALE-CALLBACK GUARD (CodeRabbit): `_ordersChannel` may already
            // have been removed / rebound — a late event from the previous
            // subscription must never be merged into the current session.
            if (generation != _generation) return;
            final row = payload.newRecord;
            if (row.isEmpty) return; // DELETE events: out of scope
            final order = OrdersRepository.fromRow(row.cast<String, dynamic>());
            if (order != null) RequestStore.applyRemoteOrder(order, live: true);
          },
        )
        .subscribe();

    // ── MESSAGES: instant chat delivery ──
    _messagesChannel = client
        .channel('realtime:public:messages')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) {
            if (generation != _generation) return; // stale delivery
            final row = payload.newRecord;
            if (row.isEmpty) return;
            final msg = MessagesRepository.fromRow(row.cast<String, dynamic>());
            if (msg != null) ChatStore.applyRemoteMessage(msg);
          },
        )
        .subscribe();

    // ── PRO AVAILABILITY: persisted online/offline of every craftsman ──
    //
    // DURABLE STATE, NOT PRESENCE: the row is written when the professional
    // toggles the dashboard switch, so a client that connects LATER still
    // receives the same truth from the boot hydration
    // (`ProAvailabilityStore.hydrateFromSupabase`). Only the public code and a
    // boolean travel — the RLS policy exposes no PII.
    _availabilityChannel = client
        .channel('realtime:public:pro_availability')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pro_availability',
          callback: (payload) {
            if (generation != _generation) return; // stale delivery
            final row = payload.newRecord;
            if (row.isEmpty) return; // DELETE events: out of scope
            ProAvailabilityStore.applyRemoteRow(row.cast<String, dynamic>());
          },
        )
        .subscribe();

    // ── PROFESSIONALS: instant verification verdict (R8 · Phase 10) ──
    //
    // The applicant waits on the verification gate; the admin approves from
    // ANOTHER device. Until this channel existed the app learned about it only
    // on boot / resume / a connectivity change — and even a resume was skipped
    // by the sync TTL (5 min). The subscription is scoped SERVER-SIDE to the
    // caller's own row (`id=eq.<uid>`, RLS `professionals_select_own_row`), so
    // it can never leak another professional's status.
    final ownUid = client.auth.currentUser?.id;
    if (ownUid != null && ownUid.isNotEmpty) {
      _professionalsChannel = client
          .channel('realtime:public:professionals:$ownUid')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'professionals',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: ownUid,
            ),
            callback: (payload) {
              if (generation != _generation) return; // stale delivery
              final row = payload.newRecord;
              if (row.isEmpty) return; // DELETE events: nothing to apply
              // Re-read through the ONE authority path (it re-applies the
              // server row, mirrors registry/tokens and marks the audit) with
              // its own retry/backoff — never patch the status from the raw
              // payload, which would bypass the three-state contract.
              unawaited(VerificationSyncService.syncNow(force: true));
            },
          )
          .subscribe();

      // ── OPEN ORDERS: the row only says "look again" ──
      _offersChannel = client
          .channel('realtime:public:order_offers:$ownUid')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'order_offers',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'pro_id',
              value: ownUid,
            ),
            callback: (_) {
              if (generation != _generation) return; // stale delivery
              unawaited(OpenOrdersStore.refresh());
            },
          )
          .subscribe();
    }

    debugPrint('RealtimeService: channels bound '
        '(orders + messages + pro_availability + professionals + offers).');
  }

  /// Removes both channels (sign-out) so a signed-out device stops ingesting
  /// realtime data. Idempotent.
  ///
  /// INDEPENDENT TEARDOWN (CodeRabbit): every removal is guarded on its own —
  /// a throwing `removeChannel` for one channel can no longer abort the
  /// sibling removal and leak a LIVE, still-ingesting channel. The generation
  /// bump happens FIRST, so callbacks already in flight are invalidated
  /// synchronously.
  static Future<void> stop() async {
    // STALE-CALLBACK REJECTION: bump before any `await` — the removal below
    // is asynchronous, and an in-flight delivery must not slip through.
    _generation++;

    final client = isConfigured ? Supabase.instance.client : null;
    final orders = _ordersChannel;
    final messages = _messagesChannel;
    final availability = _availabilityChannel;
    final professionals = _professionalsChannel;
    final offers = _offersChannel;
    _ordersChannel = null;
    _messagesChannel = null;
    _availabilityChannel = null;
    _professionalsChannel = null;
    _offersChannel = null;

    if (client == null) {
      debugPrint('RealtimeService.stop: Supabase not initialized — '
          'channels dropped locally.');
      return;
    }

    await _removeChannel(client, orders, 'orders');
    await _removeChannel(client, messages, 'messages');
    await _removeChannel(client, availability, 'pro_availability');
    await _removeChannel(client, professionals, 'professionals');
    await _removeChannel(client, offers, 'order_offers');
  }

  /// Removes ONE channel inside its own guard, so a failure never aborts the
  /// teardown of the other channel (or the caller's flow).
  static Future<void> _removeChannel(
    SupabaseClient client,
    RealtimeChannel? channel,
    String label,
  ) async {
    if (channel == null) return;
    try {
      await client.removeChannel(channel);
    } catch (e) {
      debugPrint('RealtimeService.stop: $label channel removal failed: $e');
    }
  }

  /// Test/teardown seam — drops the local channel references without any
  /// client call (no Supabase binding needed).
  @visibleForTesting
  static void debugReset() {
    // Also invalidates every callback closure bound so far: a test that
    // resets the service must not receive deliveries from a previous bind.
    _generation++;
    _ordersChannel = null;
    _messagesChannel = null;
    _availabilityChannel = null;
    _professionalsChannel = null;
    _offersChannel = null;
  }
}
