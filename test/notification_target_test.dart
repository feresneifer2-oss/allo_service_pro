import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/navigation/client_shell.dart';
import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/core/services/onesignal_service.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';
import 'package:allo_service_pro/features/chat/presentation/chat_screen.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/notifications/presentation/notifications_screen.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_profile_store.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/data/open_orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/request_detail_screen.dart';

/// What opens when a notification is tapped, whether the app was running or
/// was started by the tap.
void main() {
  ServiceRequest order({RequestStatus status = RequestStatus.pending}) =>
      ServiceRequest(
        id: 'r1',
        serviceTitleFr: 'Plombier',
        serviceTitleAr: 'سباك',
        professionalId: 'p',
        professionalAuthUid: 'pro',
        professionalName: 'Ahmed',
        customerName: 'Sami',
        customerId: 'client',
        dateTime: DateTime.now().add(const Duration(days: 1)),
        address: '12 rue X',
        message: '',
        createdAt: DateTime.now(),
        status: status,
      );

  Map<String, dynamic> offer(String id) => {
        'id': id,
        'service_id': 'plumber',
        'service_title_fr': 'Peintre',
        'service_title_ar': 'دهّان',
        'governorate': 'Tunis',
        'scheduled_at': DateTime.now()
            .add(const Duration(days: 1))
            .toUtc()
            .toIso8601String(),
        'photo_paths': <String>[],
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };

  void signIn(UserRole role) => UserStore.user.value = UserModel(
        id: 'me',
        name: 'Sami',
        phone: '20000000',
        role: role,
        verificationStatus: ProVerification.approved,
        verificationSource: VerificationSource.server,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    RequestStore.reset();
    OpenOrdersStore.reset();
    ChatStore.reset();
    NotificationStore.clear();
    await ProProfileStore.reset();
    ProProfileStore.tokens.value = 150;
    OneSignalService.tapped.value = null;
  });

  tearDown(() {
    OpenOrdersRepository.debugRpc = null;
    OneSignalService.tapped.value = null;
    UserStore.user.value = null;
  });

  Future<void> show(WidgetTester tester, Widget shell) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: shell,
    ));
  }

  /// The client's home page never settles.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  testWidgets('client: the tap that starts the app waits for the order',
      (tester) async {
    signIn(UserRole.client);
    OneSignalService.tapped.value = (kind: 'request', requestId: 'r1');
    await show(tester, const ClientShell());
    await wait(tester);
    expect(find.byType(RequestDetailScreen), findsNothing);

    RequestStore.requests.value = [order(status: RequestStatus.accepted)];
    await wait(tester);
    expect(find.byType(RequestDetailScreen), findsOneWidget);
    expect(OneSignalService.tapped.value, isNull);
  });

  testWidgets(
      'client: a message opens the conversation of an order that was '
      'accepted while the app was closed', (tester) async {
    signIn(UserRole.client);
    OneSignalService.tapped.value = (kind: 'chat', requestId: 'r1');
    await show(tester, const ClientShell());

    // As RequestStore does it: the order first, its conversation just after.
    RequestStore.requests.value = [order(status: RequestStatus.accepted)];
    ChatStore.activate('r1');
    await wait(tester);
    expect(find.byType(ChatScreen), findsOneWidget);
    expect(OneSignalService.tapped.value, isNull);
  });

  testWidgets('client: a message of a finished order opens the order',
      (tester) async {
    signIn(UserRole.client);
    RequestStore.requests.value = [order(status: RequestStatus.completed)];
    await show(tester, const ClientShell());
    OneSignalService.tapped.value = (kind: 'chat', requestId: 'r1');
    await wait(tester);
    expect(find.byType(ChatScreen), findsNothing);
    expect(find.byType(RequestDetailScreen), findsOneWidget);
  });

  testWidgets('professional: an offer opens the list', (tester) async {
    signIn(UserRole.professional);
    OpenOrdersRepository.debugRpc = (_, __) async => [offer('o1')];
    await show(tester, const ProShell());
    await wait(tester);
    OneSignalService.tapped.value = (kind: 'offer', requestId: 'o1');
    await wait(tester);
    expect(find.text('Demandes à prendre'), findsOneWidget);
    expect(find.textContaining('Trop tard'), findsNothing);
  });

  testWidgets('professional: an offer somebody else took says so',
      (tester) async {
    signIn(UserRole.professional);
    OpenOrdersRepository.debugRpc = (_, __) async => [offer('o2')];
    await show(tester, const ProShell());
    OneSignalService.tapped.value = (kind: 'offer', requestId: 'o1');
    await wait(tester);
    expect(find.textContaining('Trop tard'), findsOneWidget);
  });

  testWidgets('professional: without an answer nothing is concluded',
      (tester) async {
    signIn(UserRole.professional);
    OpenOrdersRepository.debugRpc = (_, __) async => throw Exception('down');
    await show(tester, const ProShell());
    OneSignalService.tapped.value = (kind: 'offer', requestId: 'o1');
    await wait(tester);
    expect(find.textContaining('Trop tard'), findsNothing);
  });

  testWidgets('professional: an order of theirs opens the orders tab',
      (tester) async {
    signIn(UserRole.professional);
    OpenOrdersRepository.debugRpc = (_, __) async => <Object>[];
    RequestStore.requests.value = [order()];
    await show(tester, const ProShell());
    await wait(tester);
    expect(find.text('Refuser'), findsNothing);

    // From the inbox...
    NotificationStore.notifyNewRequest('r1', 'Sami', 'me');
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
        MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
    await wait(tester);
    await tester.tap(find.text('Nouvelle demande'));
    await wait(tester);
    expect(find.text('Refuser'), findsOneWidget);

    // ...and from the phone's own list.
    await tester.tap(find.text('Dashboard'));
    await wait(tester);
    OneSignalService.tapped.value = (kind: 'request', requestId: 'r1');
    await wait(tester);
    expect(find.text('Refuser'), findsOneWidget);
  });
}
