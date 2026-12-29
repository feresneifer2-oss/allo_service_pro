import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/requests/application/order_photo_service.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/data/orders_repository.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/request_detail_screen.dart';

const _pro = '11111111-1111-4111-8111-111111111111';

ServiceRequest _order({
  String id = 'o1',
  RequestStatus status = RequestStatus.pending,
  List<String> photos = const [],
}) =>
    ServiceRequest(
      id: id,
      serviceTitleFr: 'Peinture',
      serviceTitleAr: 'دهان',
      professionalId: 'pro_1',
      professionalName: 'Ahmed',
      customerName: 'Client',
      dateTime: DateTime(2026, 12, 24, 10),
      address: 'Ariana',
      message: '',
      createdAt: DateTime(2026, 12, 23),
      status: status,
      photoPaths: photos,
    );

Map<String, dynamic> _row({String status = 'pending'}) => {
      'id': _pro,
      'name': 'Sami',
      'phone': '20000000',
      'email': 's@example.test',
      'specialty': 'Plombier',
      'bio': 'bio',
      'zones': ['Tunis'],
      'badges': <String>[],
      'service_ids': ['plumber'],
      'work_images': <String>[],
      'status': status,
      'proof_path': '$_pro/proof_1.jpg',
      'selfie_path': '/data/user/0/local.jpg',
      'tokens': 40,
      'paid_until':
          DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String(),
      'created_at': '2026-12-20T10:00:00Z',
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('admin dossier list', () {
    final seeds = AdminStore.pendingPros.value;
    setUp(() {
      AdminStore.pendingPros.value = seeds;
      AdminStore.debugSignDocumentOverride = (p) async => 'https://x.test/$p';
    });
    tearDown(() {
      AdminStore.debugAdminProsOverride = null;
      AdminStore.debugApprovedProsOverride = null;
      AdminStore.debugSignDocumentOverride = null;
      AdminStore.pendingPros.value = seeds;
    });

    test('a pro registered on another phone becomes reviewable', () async {
      AdminStore.debugAdminProsOverride = () async => [_row()];
      expect(await AdminStore.hydrateAllProsForAdmin(), 1);

      final p = AdminStore.pendingPros.value.single; // demo seeds are gone
      expect(p.status, 'pending');
      expect(p.authUid, _pro);
      expect(p.phone, '20000000');
      expect(p.docImage, 'https://x.test/$_pro/proof_1.jpg');
      expect(p.selfiePath, isNull, reason: 'a local path was never uploaded');
      expect(p.tokens, 40);
      expect(p.isPaid, isTrue);
      expect(p.submittedAt, '20/12/2026');
    });

    test('reloading updates in place, never duplicates', () async {
      AdminStore.debugAdminProsOverride = () async => [_row()];
      await AdminStore.hydrateAllProsForAdmin();
      AdminStore.debugAdminProsOverride =
          () async => [_row(status: 'rejected')];
      await AdminStore.hydrateAllProsForAdmin();
      expect(AdminStore.pendingPros.value.single.status, 'rejected');
    });

    test('a failed load says so and keeps the current list', () async {
      AdminStore.debugAdminProsOverride = () async => throw StateError('off');
      expect(await AdminStore.hydrateAllProsForAdmin(), isNull);
      expect(AdminStore.pendingPros.value, seeds);
    });

    test('the public list does not erase tokens and subscription', () async {
      AdminStore.debugAdminProsOverride =
          () async => [_row(status: 'approved')];
      await AdminStore.hydrateAllProsForAdmin();
      AdminStore.debugApprovedProsOverride = () async => [
            {'id': _pro, 'name': 'Sami', 'phone': '', 'status': 'approved'}
          ];
      await AdminStore.hydrateApprovedProsFromSupabase();
      final p = AdminStore.pendingPros.value.single;
      expect(p.tokens, 40);
      expect(p.isPaid, isTrue);
      expect(p.phone, '20000000');
    });
  });

  group('order photos', () {
    tearDown(() {
      OrderPhotoService.debugUploadOverride = null;
      OrderPhotoService.debugAttachOverride = null;
      RequestStore.reset();
    });

    test('device-local paths never reach the server row', () {
      final row =
          OrdersRepository.toRow(_order(photos: ['/data/a.jpg', 'o1/b.jpg']));
      expect(row['photo_paths'], ['o1/b.jpg']);
    });

    test('uploads, attaches and reports the ones that failed', () async {
      final draft = _order(photos: ['/a.jpg', '/b.jpg']);
      RequestStore.requests.value = [draft];
      List<String>? attached;
      OrderPhotoService.debugUploadOverride = (id, f) async =>
          f.path.contains('b.jpg') ? null : '$id/order_1.jpg';
      OrderPhotoService.debugAttachOverride = (_, paths) async {
        attached = paths;
        return true;
      };
      expect(await OrderPhotoService.sendPhotos(draft), 1);
      expect(attached, ['o1/order_1.jpg']);
      expect(RequestStore.byId('o1')!.photoPaths, ['o1/order_1.jpg']);
    });

    test('a refused attachment counts every photo as missing', () async {
      final draft = _order(photos: ['/a.jpg']);
      OrderPhotoService.debugUploadOverride = (id, _) async => '$id/x.jpg';
      OrderPhotoService.debugAttachOverride = (_, __) async => false;
      expect(await OrderPhotoService.sendPhotos(draft), 1);
    });
  });

  group('client cancellation', () {
    tearDown(RequestStore.reset);

    Future<void> open(WidgetTester t, RequestStatus s) async {
      RequestStore.requests.value = [_order(status: s)];
      await t.pumpWidget(
          const MaterialApp(home: RequestDetailScreen(requestId: 'o1')));
      await t.pump();
    }

    testWidgets('needs a confirmation, then cancels', (t) async {
      await open(t, RequestStatus.pending);
      final button = find.byIcon(Icons.close_rounded);
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(RequestStore.byId('o1')!.status, RequestStatus.pending);
      await t.tap(find.byType(TextButton).last);
      await t.pumpAndSettle();
      expect(RequestStore.byId('o1')!.status, RequestStatus.cancelled);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });

    testWidgets('is not offered once the work has started', (t) async {
      await open(t, RequestStatus.inProgress);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });
  });
}
