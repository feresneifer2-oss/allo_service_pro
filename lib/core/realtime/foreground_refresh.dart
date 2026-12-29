import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:allo_service_pro/core/network/connectivity_store.dart';
import 'package:allo_service_pro/core/queue/offline_queue.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_availability_store.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';

/// Catches up with the server when the app comes back to the front.
///
/// The live connection is closed while the app sits in the background and what
/// happened meanwhile is never replayed: without this, an order or a message
/// received with the phone locked stayed invisible until the next restart.
class ForegroundRefresh with WidgetsBindingObserver {
  ForegroundRefresh._();

  static final ForegroundRefresh _instance = ForegroundRefresh._();
  static bool _registered = false;

  static void register() {
    if (_registered) return;
    _registered = true;
    WidgetsBinding.instance.addObserver(_instance);
  }

  /// Also used by pull-to-refresh.
  static Future<void> run() async {
    if (SupabaseAuthService.currentUserId == null) return;
    if (ConnectivityStore.isOnline.value) unawaited(OfflineQueue.flush());
    await Future.wait<void>([
      RequestStore.hydrateFromSupabase(),
      AdminStore.hydrateApprovedProsFromSupabase(),
      ProAvailabilityStore.hydrateFromSupabase(),
      OpenOrdersStore.refresh(),
    ]);
    await ChatStore.hydrateOpenRooms();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(run());
  }
}
