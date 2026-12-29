import 'package:flutter/widgets.dart';

import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/requests/data/orders_repository.dart';

/// Whether the server froze the signed-in account (suspended by the
/// administrator, or too many cancellations).
///
/// The administrator acts from ANOTHER phone, so only the server can tell.
class AccountBlock {
  AccountBlock._();

  static final blocked = ValueNotifier<bool>(false);

  /// Without an answer (offline) the last known state stays.
  static Future<void> refresh() async {
    final uid = SupabaseAuthService.currentUserId;
    if (uid == null) return;
    final answer = await OrdersRepository.amIBlocked();
    if (answer == null || SupabaseAuthService.currentUserId != uid) return;
    blocked.value = answer;
  }
}

/// The locked page belongs to the shell: the pages opened above it are closed
/// when the account gets frozen, or they would keep hiding it.
mixin ClosesPagesWhenBlocked<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    AccountBlock.blocked.addListener(_closePages);
  }

  @override
  void dispose() {
    AccountBlock.blocked.removeListener(_closePages);
    super.dispose();
  }

  void _closePages() {
    if (!AccountBlock.blocked.value || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
