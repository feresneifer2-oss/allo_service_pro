import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Asks the backend (Edge Function `notify-event`) to push an event to the
/// other party. Only the event is named here: the server reads the row and
/// decides who receives what.
///
/// Fire-and-forget: a push that fails never affects the order or the message.
class PushNotifier {
  PushNotifier._();

  /// The order [id] was created or changed status.
  static void order(String id) => _send('order', id);

  /// The chat message [id] was stored.
  static void message(String id) => _send('message', id);

  /// The administrator's support reply [id] was stored.
  static void supportReply(String id) => _send('support', id);

  static void _send(String event, String id) => unawaited(_invoke(event, id));

  static Future<void> _invoke(String event, String id) async {
    try {
      await Supabase.instance.client.functions.invoke(
        'notify-event',
        body: <String, dynamic>{'event': event, 'id': id},
      );
    } catch (e) {
      debugPrint('PushNotifier: "$event" not pushed: $e');
    }
  }
}
