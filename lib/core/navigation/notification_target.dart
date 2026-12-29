import 'dart:async';

import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/core/services/onesignal_service.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/chat/presentation/chat_screen.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/presentation/request_detail_screen.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Opens what a notification talks about, tapped in the inbox or in the phone's
/// own list. A client gets the page of the order, a professional the orders
/// tab, both the conversation for a message.
///
/// [kind] is the type of an inbox entry: 'request', 'offer', 'chat', 'system'.
/// `false` when this phone does not hold the order (yet).
bool openNotificationTarget(
  BuildContext context, {
  required String kind,
  required String requestId,
  required bool isClient,
}) {
  if (kind == 'offer') {
    ProShell.openOrders(context);
    return true;
  }
  final order = RequestStore.byId(requestId);
  if (order == null) return false;

  if (kind == 'chat' && RequestStore.isChatAllowed(order.id)) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) =>
              ChatScreen(requestId: order.id, isCustomer: isClient)),
    );
  } else if (isClient) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => RequestDetailScreen(requestId: order.id)),
    );
  } else if (kind != 'system') {
    ProShell.openOrders(context);
  }
  return true;
}

/// For the two shells: opens the target of a tapped push notification, as soon
/// as its order is loaded when the tap started the app.
mixin OpensTappedNotification<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    OneSignalService.tapped.addListener(_openTapped);
    RequestStore.requests.addListener(_openTapped);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
  }

  @override
  void dispose() {
    OneSignalService.tapped.removeListener(_openTapped);
    RequestStore.requests.removeListener(_openTapped);
    super.dispose();
  }

  Future<void> _openTapped() async {
    final tapped = OneSignalService.tapped.value;
    final me = UserStore.user.value;
    if (tapped == null || me == null || !mounted) return;
    if (tapped.kind != 'offer' && RequestStore.byId(tapped.requestId) == null) {
      return; // tried again when the orders arrive
    }
    OneSignalService.tapped.value = null;
    if (tapped.kind == 'chat' &&
        !RequestStore.isChatAllowed(tapped.requestId)) {
      // Accepted while the app was away: this phone learns it only now.
      await RequestStore.hydrateFromSupabase();
      if (!mounted) return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    openNotificationTarget(
      context,
      kind: tapped.kind,
      requestId: tapped.requestId,
      isClient: !me.isProfessional,
    );
    if (tapped.kind == 'offer') unawaited(_sayIfGone(tapped.requestId));
  }

  /// The notification stays on the phone after somebody else took the order.
  Future<void> _sayIfGone(String id) async {
    final answered = await OpenOrdersStore.refresh();
    if (!answered || !mounted) return;
    if (OpenOrdersStore.offers.value.any((o) => o.id == id) ||
        RequestStore.byId(id) != null) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr(context,
          fr: "Trop tard : cette demande n'est plus disponible.",
          ar: 'فات الأوان: هذا الطلب لم يعد متاحًا.')),
      backgroundColor: AppColors.error,
    ));
  }
}
