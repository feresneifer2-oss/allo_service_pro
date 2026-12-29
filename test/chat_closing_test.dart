import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';
import 'package:allo_service_pro/features/chat/presentation/widgets/chat_closed_notice.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';

/// The chat of an order closes a fixed time after the APPOINTMENT, whatever
/// the phone and however often the app is opened.
void main() {
  ServiceRequest order(DateTime at, {String id = 'o1'}) => ServiceRequest(
        id: id,
        serviceTitleFr: 'Plombier',
        serviceTitleAr: 'سبّاك',
        professionalId: 'PRO-1',
        professionalName: 'Ahmed',
        customerName: 'Client',
        customerId: 'client-uid',
        dateTime: at,
        address: 'Ariana',
        message: '',
        createdAt: at.subtract(const Duration(days: 1)),
        status: RequestStatus.accepted,
      );

  void reset() {
    RequestStore.reset();
    ChatStore.reset();
  }

  setUp(reset);
  tearDown(reset);

  /// What every start of the app does with an order read from the server.
  void open(DateTime appointment) =>
      RequestStore.applyRemoteOrder(order(appointment));

  test('an old appointment is closed as soon as the app starts', () {
    open(DateTime.now().subtract(const Duration(days: 10)));
    expect(RequestStore.isChatAllowed('o1'), isFalse);
  });

  test('a coming or recent appointment is open', () {
    open(DateTime.now().add(const Duration(days: 20)));
    expect(RequestStore.isChatAllowed('o1'), isTrue);
    reset();
    open(DateTime.now().subtract(const Duration(days: 2)));
    expect(RequestStore.isChatAllowed('o1'), isTrue);
  });

  test('the delay chosen by the administrator moves open chats', () {
    open(DateTime.now().subtract(const Duration(days: 3)));
    expect(RequestStore.isChatAllowed('o1'), isTrue); // 4 days by default
    ChatStore.setExpiryHours(48);
    expect(RequestStore.isChatAllowed('o1'), isFalse);
    ChatStore.setExpiryHours(7 * 24);
    expect(RequestStore.isChatAllowed('o1'), isTrue);
  });

  testWidgets('the order says why its chat is gone', (tester) async {
    Future<void> show() => tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ChatClosedNotice(requestId: 'o1'))));
    open(DateTime.now().subtract(const Duration(days: 10)));
    await show();
    expect(find.textContaining('plus de 4 jours'), findsOneWidget);

    // An order never accepted had no chat to lose.
    RequestStore.requests.value = [
      order(DateTime.now().subtract(const Duration(days: 10)))
          .copyWith(status: RequestStatus.pending),
    ];
    await tester.pumpWidget(const SizedBox());
    await show();
    expect(find.textContaining('Chat fermé'), findsNothing);
  });
}
