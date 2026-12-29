import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/shared/widgets/document_image.dart';
import 'package:allo_service_pro/features/support/presentation/support_screen.dart';

void main() {
  group('catalog edits', () {
    tearDown(() => AppServicesCatalog.applyOverrides(const []));

    Map<String, dynamic> row(String kind, String id,
            {bool deleted = false, String? category}) =>
        {
          'kind': kind,
          'id': id,
          'category_id': category,
          'name_fr': 'Nom',
          'name_ar': 'اسم',
          'deleted': deleted,
        };

    test('adds, renames and hides entries over the built-ins', () {
      final base = AppServicesCatalog.categories.length;
      final service = AppServicesCatalog.services.first;
      AppServicesCatalog.applyOverrides([
        row('category', 'custom'),
        row('category', 'auto'),
        row('service', service.id, deleted: true),
      ]);
      expect(AppServicesCatalog.categories.length, base + 1);
      expect(AppServicesCatalog.categoryById('auto')!.nameFr, 'Nom');
      expect(AppServicesCatalog.byId(service.id), isNull);
    });

    test('a category of the home grid can never be removed', () {
      AppServicesCatalog.applyOverrides(
          [row('category', 'home', deleted: true)]);
      expect(AppServicesCatalog.categoryById('home'), isNotNull);
    });
  });

  test('a server ticket is read with its messages in order', () {
    final ticket = SupportStore.fromRow({
      'id': 't1',
      'sender_name': 'Sami',
      'is_pro': true,
      'subject': 'Objet',
      'status': 'in_review',
      'created_at': '2026-12-25T10:00:00Z',
      'support_messages': [
        {
          'from_admin': true,
          'body': 'réponse',
          'created_at': '2026-12-25T11:00:00Z'
        },
        {
          'from_admin': false,
          'body': 'question',
          'created_at': '2026-12-25T10:00:00Z'
        },
      ],
    });
    expect(ticket.message, 'question');
    expect(ticket.conversation.map((m) => m.fromUser), [true, false]);
    expect(ticket.status, 'in_review');
    expect(ticket.isSenderPro, isTrue);
  });

  test('only storage paths are exchanged for a signed URL', () {
    const uid = '11111111-1111-4111-8111-111111111111';
    expect(DocumentImage.isStoragePath('$uid/work_1.jpg'), isTrue);
    expect(DocumentImage.isStoragePath('https://x.test/$uid/a.jpg'), isFalse);
    expect(DocumentImage.isStoragePath('/data/user/0/a.jpg'), isFalse);
  });

  group('realtime events in the inbox', () {
    ServiceRequest order(RequestStatus status) => ServiceRequest(
          id: 'o1',
          serviceTitleFr: 'Peinture',
          serviceTitleAr: 'دهان',
          professionalId: 'PRO-1',
          professionalAuthUid: 'pro-uid',
          professionalName: 'Ahmed',
          customerName: 'Client',
          customerId: 'client-uid',
          dateTime: DateTime(2026, 12, 30),
          address: 'Ariana',
          message: '',
          createdAt: DateTime(2026, 12, 26),
          status: status,
        );
    setUp(NotificationStore.clear);
    tearDown(NotificationStore.clear);
    int count() => NotificationStore.notifications.value.length;

    test('a new order alerts the professional only', () {
      final o = order(RequestStatus.pending);
      RequestStore.debugLogRemoteEvent(o, me: 'client-uid');
      expect(count(), 0);
      RequestStore.debugLogRemoteEvent(o, me: 'pro-uid');
      expect(NotificationStore.notifications.value.single.targetRole,
          'professional');
    });

    test('an answer alerts the client once', () {
      final o = order(RequestStatus.accepted);
      RequestStore.debugLogRemoteEvent(o,
          previous: RequestStatus.pending, me: 'pro-uid');
      expect(count(), 0);
      RequestStore.debugLogRemoteEvent(o,
          previous: RequestStatus.pending, me: 'client-uid');
      RequestStore.debugLogRemoteEvent(o,
          previous: RequestStatus.accepted, me: 'client-uid');
      expect(count(), 1);
    });

    test('a cancellation tells the other party', () {
      RequestStore.debugLogRemoteEvent(order(RequestStatus.cancelled),
          previous: RequestStatus.accepted, me: 'pro-uid');
      final n = NotificationStore.notifications.value.single;
      expect(n.targetRole, 'professional');
      expect(n.message, contains('Client'));
    });

    test('the inbox survives a restart, read marks included', () async {
      SharedPreferences.setMockInitialValues({});
      await NotificationStore.restore();
      RequestStore.debugLogRemoteEvent(order(RequestStatus.completed),
          previous: RequestStatus.inProgress, me: 'client-uid');
      NotificationStore.markAllAsRead();
      await pumpEventQueue();
      final saved = (await SharedPreferences.getInstance())
          .getStringList('notifications_inbox')!;
      NotificationStore.clear();
      await pumpEventQueue();
      SharedPreferences.setMockInitialValues({'notifications_inbox': saved});
      await NotificationStore.restore();
      expect(NotificationStore.notifications.value.single.isRead, isTrue);
    });
  });
}
