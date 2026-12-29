import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/location/location_service.dart';
import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/navigation/pro_shell.dart';
import 'package:allo_service_pro/core/network/connectivity_store.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/admin/domain/pending_pro_model.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/home/application/governorate_filter_store.dart';
import 'package:allo_service_pro/features/home/presentation/widgets/quick_request_card.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/notifications/presentation/notifications_screen.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_profile_store.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/data/open_orders_repository.dart';
import 'package:allo_service_pro/features/requests/data/orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/create_request_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/request_detail_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/request_list_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/request_sent_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/open_orders_section.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';

/// Orders sent to every professional of a service and a governorate: the first
/// who accepts takes them (Phase 10K). The server rules themselves are tested
/// in SQL; here, what the app does with its answers.
void main() {
  final tomorrow = DateTime.now().add(const Duration(days: 1));

  ServiceRequest order({
    String id = 'o1',
    DateTime? at,
    RequestStatus status = RequestStatus.pending,
    String? proUid,
    String proName = '',
  }) =>
      ServiceRequest(
        id: id,
        serviceTitleFr: 'Plombier',
        serviceTitleAr: 'سباك',
        professionalId: '',
        professionalAuthUid: proUid,
        professionalName: proName,
        customerName: 'Sami',
        customerId: 'me',
        dateTime: at ?? tomorrow,
        address: '12 rue X, Sfax',
        message: 'fuite',
        createdAt: DateTime.now(),
        status: status,
        governorate: 'Sfax',
        serviceId: 'plumber',
      );

  /// What pro_open_orders() answers for [id].
  Map<String, dynamic> offerRow(String id) => {
        'id': id,
        'service_id': 'plumber',
        'service_title_fr': 'Plombier',
        'service_title_ar': 'سباك',
        'governorate': 'Sfax',
        'scheduled_at': tomorrow.toUtc().toIso8601String(),
        'description': 'fuite',
        'photo_paths': <String>[],
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };

  final calls = <String, Map<String, dynamic>>{};
  var answers = <String, Object? Function()>{};

  void signIn(UserRole role) => UserStore.user.value = UserModel(
        id: 'me',
        name: 'Sami',
        phone: '20000000',
        role: role,
        governorateFr: 'Sfax',
        governorateAr: 'صفاقس',
        verificationStatus: role == UserRole.professional
            ? ProVerification.approved
            : ProVerification.none,
        verificationSource: VerificationSource.server,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    answers = {};
    OpenOrdersRepository.debugRpc = (name, params) async {
      calls[name] = params;
      return answers[name]!();
    };
    ConnectivityStore.debugSetOnline(true);
    LocationService.resolvedAddress.value = null;
    RequestStore.reset();
    OpenOrdersStore.reset();
    NotificationStore.clear();
    await ProProfileStore.reset();
    GovernorateFilterStore.set('صفاقس', 'Sfax');
    AdminStore.pendingPros.value = const [
      PendingProModel(
        id: 'p1',
        name: 'Ahmed',
        phone: '',
        professionFr: 'Plombier',
        professionAr: 'سباك',
        submittedAt: '',
        status: 'approved',
        authUid: 'uid-p1',
        zones: ['Sfax'],
        serviceIds: ['plumber'],
      ),
    ];
    signIn(UserRole.client);
  });

  tearDown(() {
    OpenOrdersRepository.debugRpc = null;
    AdminStore.pendingPros.value = [];
    UserStore.user.value = null;
  });

  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: page,
    ));
    await tester.pumpAndSettle();
  }

  Iterable<String> inbox(String type) => NotificationStore.notifications.value
      .where((n) => n.type == type)
      .map((n) => n.requestId!);

  group('order', () {
    test('open until somebody takes it, expired at the appointment', () {
      expect(order().isOpen, isTrue);
      expect(order().isExpired, isFalse);
      final past = DateTime.now().subtract(const Duration(minutes: 1));
      expect(order(at: past).isExpired, isTrue);
      final taken = order(
          at: past, proUid: 'p', status: RequestStatus.accepted, proName: 'A');
      expect(taken.isOpen || taken.isExpired, isFalse);
      expect(order(status: RequestStatus.cancelled).isOpen, isFalse);
    });

    test('an ordinary order is never open', () {
      final row = OrdersRepository.fromRow({
        'id': 'x',
        'status': 'pending',
        'pro_id': null,
        'scheduled_at': tomorrow.toUtc().toIso8601String(),
      })!;
      expect(row.isOpen, isFalse);
    });
  });

  group('client', () {
    test('sending keeps the order and tells the server everything', () async {
      answers['create_open_order'] = () => 2;
      final answer = await OpenOrdersStore.send(order());
      expect(answer, (outcome: OpenOrderOutcome.sent, reached: 2));
      expect(calls['create_open_order'], {
        'p_id': 'o1',
        'p_service_id': 'plumber',
        'p_service_title_fr': 'Plombier',
        'p_service_title_ar': 'سباك',
        'p_governorate': 'Sfax',
        'p_scheduled_at': tomorrow.toUtc().toIso8601String(),
        'p_address': '12 rue X, Sfax',
        'p_description': 'fuite',
      });
      expect(RequestStore.byId('o1')!.isOpen, isTrue);
      expect(inbox('request'), ['o1']);
    });

    test('a refused order leaves nothing on the phone', () async {
      for (final (message, outcome) in [
        ('no_professional', OpenOrderOutcome.noProfessional),
        ('too_many_open_orders', OpenOrderOutcome.tooMany),
        ('network down', OpenOrderOutcome.failed),
      ]) {
        answers['create_open_order'] = () => throw Exception(message);
        expect((await OpenOrdersStore.send(order())).outcome, outcome);
      }
      expect(RequestStore.requests.value, isEmpty);
      expect(NotificationStore.notifications.value, isEmpty);
      expect(OpenOrdersStore.lastSentId, isNull);
    });

    test('sending again never undoes an acceptance', () async {
      answers['create_open_order'] = () => 1;
      RequestStore.applyRemoteOrder(
          order(proUid: 'p', proName: 'Ahmed', status: RequestStatus.accepted));
      await OpenOrdersStore.send(order());
      expect(RequestStore.byId('o1')!.status, RequestStatus.accepted);
    });

    test('matching follows the service, the governorate and the status', () {
      expect(OpenOrdersStore.matching('plumber', 'Sfax'),
          (total: 1, available: 1));
      expect(OpenOrdersStore.matching('plumber', 'Tunis'),
          (total: 0, available: 0));
      expect(OpenOrdersStore.matching('painter', 'Sfax'),
          (total: 0, available: 0));
    });

    testWidgets('home card to accepted, step by step', (tester) async {
      answers['create_open_order'] = () => 2;
      await show(
          tester,
          const Scaffold(
              body: SingleChildScrollView(child: QuickRequestCard())));
      expect(find.text('Sfax'), findsOneWidget);

      await tester.tap(find.text('Service'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'plomb');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plombier').last);
      await tester.pumpAndSettle();
      expect(find.text('1 pro disponible'), findsOneWidget);

      // The time is still missing: "Continuer" asks for it.
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demain'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider'));
      await tester.pumpAndSettle();

      expect(find.byType(CreateRequestScreen), findsOneWidget);
      expect(find.byType(SlotPicker), findsNothing);
      await tester.enterText(find.byType(TextField).first, '12 rue X');
      await tester.ensureVisible(find.text('Continuer'));
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      expect(find.text('Le premier qui accepte'), findsOneWidget);

      await tester.ensureVisible(find.text('Envoyer la demande'));
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(find.textContaining("2 pros l'ont reçue"), findsOneWidget);

      final sent = RequestStore.requests.value.single;
      RequestStore.applyRemoteOrder(ServiceRequest(
        id: sent.id,
        serviceTitleFr: sent.serviceTitleFr,
        serviceTitleAr: sent.serviceTitleAr,
        professionalId: '',
        professionalAuthUid: 'uid-p1',
        professionalName: 'Ahmed',
        customerName: 'Sami',
        customerId: 'me',
        dateTime: sent.dateTime,
        address: sent.address,
        message: '',
        createdAt: sent.createdAt,
        governorate: 'Sfax',
        serviceId: 'plumber',
        status: RequestStatus.accepted,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Ahmed a accepté !'), findsOneWidget);

      // Back home: followed above the card, which is ready for another one.
      await tester.tap(find.text("Retour à l'accueil"));
      await tester.pumpAndSettle();
      expect(find.text('Ahmed'), findsOneWidget);
      expect(find.textContaining('Acceptée · Plombier'), findsOneWidget);
      expect(find.text('Choisir'), findsNWidgets(2));
    });

    testWidgets('nobody there: said on the card, and it goes no further',
        (tester) async {
      GovernorateFilterStore.set('توزر', 'Tozeur');
      await show(
          tester,
          const Scaffold(
              body: SingleChildScrollView(child: QuickRequestCard())));
      await tester.tap(find.text('Service'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'plomb');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plombier').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tozeur : aucun pro'), findsOneWidget);
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      expect(find.text('Quand ?'), findsNothing);
      expect(find.byType(CreateRequestScreen), findsNothing);
    });

    test('the GPS never changes a governorate the client chose', () {
      GovernorateFilterStore.reset();
      GovernorateFilterStore.detected('صفاقس', 'Sfax');
      expect(GovernorateFilterStore.governorateFr.value, 'Sfax');
      GovernorateFilterStore.choose('تونس', 'Tunis');
      GovernorateFilterStore.detected('صفاقس', 'Sfax');
      expect(GovernorateFilterStore.governorateFr.value, 'Tunis');
      GovernorateFilterStore.reset(); // sign-out
      GovernorateFilterStore.detected('صفاقس', 'Sfax');
      expect(GovernorateFilterStore.governorateFr.value, 'Sfax');
    });

    testWidgets('an ordinary order also says when it is accepted',
        (tester) async {
      ServiceRequest ordinary(RequestStatus status) => ServiceRequest(
            id: 'n1',
            serviceTitleFr: 'Plombier',
            serviceTitleAr: 'سباك',
            professionalId: 'p1',
            professionalAuthUid: 'uid-p1',
            professionalName: 'Ahmed',
            customerName: 'Sami',
            dateTime: tomorrow,
            address: '12 rue X',
            message: '',
            createdAt: DateTime.now(),
            status: status,
          );
      RequestStore.requests.value = [ordinary(RequestStatus.pending)];
      await show(tester, const RequestSentScreen(requestId: 'n1'));
      expect(find.text('Le professionnel va examiner votre demande.'),
          findsOneWidget);
      RequestStore.applyRemoteOrder(ordinary(RequestStatus.accepted));
      await tester.pumpAndSettle();
      expect(find.text('Ahmed a accepté !'), findsOneWidget);
    });

    testWidgets('an address found in another governorate is not filled in',
        (tester) async {
      Future<String> address(String detected) async {
        LocationService.resolvedAddress.value = detected;
        await show(
          tester,
          CreateRequestScreen.open(
            key: UniqueKey(),
            service: AppServicesCatalog.byId('plumber')!,
            governorate: TunisianLocations.getLocationByFr('Sfax')!,
            slot: tomorrow,
          ),
        );
        return tester
            .widget<TextField>(find.byType(TextField).first)
            .controller!
            .text;
      }

      expect(await address('Avenue Bourguiba, La Marsa, Tunis'), isEmpty);
      expect(await address('Route de Tunis, Sfax'), 'Route de Tunis, Sfax');
    });

    testWidgets('a request nobody took in time is closed', (tester) async {
      RequestStore.requests.value = [
        order(at: DateTime.now().subtract(const Duration(hours: 1))),
      ];
      await show(tester, const RequestListScreen());
      expect(find.text('Plombier'), findsNothing);
      await tester.tap(find.text('Annulées'));
      await tester.pumpAndSettle();
      expect(find.text('Sans réponse'), findsOneWidget);
      expect(find.text('Aucun professionnel'), findsOneWidget);

      await show(tester, const RequestDetailScreen(requestId: 'o1'));
      expect(
          find.textContaining("Aucun pro n'a accepté à temps"), findsOneWidget);
      expect(find.text('Annuler la demande'), findsNothing);
    });
  });

  testWidgets('fits a small phone with large text, in both languages',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    answers['pro_open_orders'] = () => [offerRow('o2')];
    signIn(UserRole.professional);
    await OpenOrdersStore.refresh();
    RequestStore.requests.value = [
      order(),
      order(
          id: 'o3',
          proUid: 'p',
          proName: 'Mohamed Abderrahmane Ben Abdallah',
          status: RequestStatus.enRoute),
    ];
    for (final code in ['fr', 'ar']) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(code),
        locale: Locale(code),
        supportedLocales: const [Locale('fr'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [QuickRequestCard(), OpenOrdersSection()]),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: code);
    }
  });

  testWidgets('the sent page stays usable on a very short screen',
      (tester) async {
    RequestStore.requests.value = [order()];
    tester.view.physicalSize = const Size(360, 380);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: [Locale('fr'), Locale('ar')],
      locale: Locale('fr'),
      home: RequestSentScreen(requestId: 'o1', reached: 2),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Voir ma demande'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir ma demande'));
    await tester.pumpAndSettle();
    expect(find.byType(RequestDetailScreen), findsOneWidget);
  });

  group('professional', () {
    setUp(() => signIn(UserRole.professional));

    test('one inbox line per offer, gone with it', () async {
      answers['pro_open_orders'] = () => [offerRow('o1'), offerRow('o2')];
      await OpenOrdersStore.refresh();
      await OpenOrdersStore.refresh();
      expect(OpenOrdersStore.offers.value.map((o) => o.id), ['o1', 'o2']);
      expect(OpenOrdersStore.offers.value.first.address, isEmpty);
      expect(inbox('offer'), ['o1', 'o2']);

      answers['pro_open_orders'] = () => [offerRow('o2')];
      await OpenOrdersStore.refresh();
      expect(inbox('offer'), ['o2']);
    });

    test('without an answer the list stays', () async {
      answers['pro_open_orders'] = () => [offerRow('o1')];
      await OpenOrdersStore.refresh();
      answers['pro_open_orders'] = () => throw Exception('network down');
      await OpenOrdersStore.refresh();
      expect(OpenOrdersStore.offers.value, hasLength(1));
    });

    test('an answer of the previous account is dropped', () async {
      final late = Completer<List<Object>>();
      OpenOrdersRepository.debugRpc = (_, __) => late.future;
      final refresh = OpenOrdersStore.refresh();
      OpenOrdersStore.reset(); // sign-out
      late.complete([offerRow('o1')]);
      await refresh;
      expect(OpenOrdersStore.offers.value, isEmpty);
    });

    test('a client never asks for offers', () async {
      signIn(UserRole.client);
      await OpenOrdersStore.refresh();
      expect(calls, isEmpty);
    });

    test('first: charged, and out of the offers', () async {
      ProProfileStore.tokens.value = 150;
      answers['pro_open_orders'] = () => [offerRow('o1')];
      answers['pro_take_open_order'] = () => 140;
      await OpenOrdersStore.refresh();
      expect(await OpenOrdersStore.take('o1'), TakeOutcome.taken);
      expect(ProProfileStore.tokens.value, 140);
      expect(OpenOrdersStore.offers.value, isEmpty);
      expect(inbox('offer'), isEmpty);
      expect(inbox('system'), ['o1']); // "10 tokens déduits"
    });

    testWidgets('too late, no tokens, ignored', (tester) async {
      ProProfileStore.tokens.value = 5;
      answers['pro_open_orders'] =
          () => [offerRow('o1'), offerRow('o2'), offerRow('o3')];
      answers['pro_dismiss_open_order'] = () => null;
      await OpenOrdersStore.refresh();
      await show(
          tester,
          const Scaffold(
              body: SingleChildScrollView(child: OpenOrdersSection())));
      expect(find.text('Accepter'), findsNWidgets(3));

      Future<void> tap(String id, String label) async {
        final button = find.descendant(
            of: find.byKey(ValueKey('offer_$id')), matching: find.text(label));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      }

      answers['pro_take_open_order'] = () => throw Exception('order_taken');
      await tap('o1', 'Accepter');
      expect(find.textContaining('Trop tard'), findsOneWidget);
      expect(find.byKey(const ValueKey('offer_o1')), findsNothing);
      expect(ProProfileStore.tokens.value, 5);

      ScaffoldMessenger.of(tester.element(find.byType(OpenOrdersSection)))
          .clearSnackBars();
      await tester.pumpAndSettle();
      answers['pro_take_open_order'] =
          () => throw Exception('insufficient_tokens');
      await tap('o2', 'Accepter');
      expect(find.textContaining('Tokens insuffisants'), findsOneWidget);
      expect(find.byKey(const ValueKey('offer_o2')), findsOneWidget);

      await tap('o3', 'Ignorer');
      expect(calls['pro_dismiss_open_order'], {'p_order_id': 'o3'});
      expect(find.byKey(const ValueKey('offer_o3')), findsNothing);
    });

    testWidgets('announced on the dashboard, opened from there and the inbox',
        (tester) async {
      ProProfileStore.tokens.value = 150;
      await show(tester, const ProShell());
      expect(find.text('Demandes à prendre'), findsNothing);

      answers['pro_open_orders'] = () => [offerRow('o1')];
      await OpenOrdersStore.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle demande : Plombier, Sfax'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(NavigationBar), matching: find.text('1')),
          findsOneWidget);
      await tester.tap(find.text('Voir'));
      await tester.pumpAndSettle();
      expect(find.text('Demandes à prendre'), findsOneWidget);

      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();
      expect(find.text('Demandes à prendre'), findsNothing);

      // The tab does the same as "Voir": the alert has nothing left to say.
      answers['pro_open_orders'] = () => [offerRow('o1'), offerRow('o2')];
      await OpenOrdersStore.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Voir'), findsOneWidget);
      await tester.tap(find.text('Demandes'));
      await tester.pumpAndSettle();
      expect(find.text('Voir'), findsNothing);
      expect(find.text('Demandes à prendre'), findsOneWidget);
      answers['pro_open_orders'] = () => [offerRow('o1')];
      await OpenOrdersStore.refresh();
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
          MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nouvelle demande'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationsScreen), findsNothing);
      expect(find.text('Demandes à prendre'), findsOneWidget);
    });
  });
}
