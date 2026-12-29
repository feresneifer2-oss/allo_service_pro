import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_error_handler.dart';
import '../../auth/application/supabase_auth_service.dart';

class UniformRequest {
  final String id;
  final String proName;
  final String proId;
  final String address;
  final String status; // 'pending', 'shipped', 'delivered'
  final DateTime requestedAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;

  const UniformRequest({
    required this.id,
    required this.proName,
    required this.proId,
    required this.address,
    required this.status,
    required this.requestedAt,
    this.shippedAt,
    this.deliveredAt,
  });

  UniformRequest copyWith({
    String? id,
    String? proName,
    String? proId,
    String? address,
    String? status,
    DateTime? requestedAt,
    DateTime? shippedAt,
    DateTime? deliveredAt,
  }) {
    return UniformRequest(
      id: id ?? this.id,
      proName: proName ?? this.proName,
      proId: proId ?? this.proId,
      address: address ?? this.address,
      status: status ?? this.status,
      requestedAt: requestedAt ?? this.requestedAt,
      shippedAt: shippedAt ?? this.shippedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }
}

class UniformManagementStore {
  UniformManagementStore._();

  static final uniformRequests = ValueNotifier<List<UniformRequest>>([
    UniformRequest(
      id: 'ur_1',
      proName: 'Ahmed Ben Ali',
      proId: 'pro_1',
      address: '123 Rue de la Liberté, Tunis',
      status: 'pending',
      requestedAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    UniformRequest(
      id: 'ur_2',
      proName: 'Sonia Belhaj',
      proId: 'pro_2',
      address: '45 Avenue Habib Bourguiba, Ariana',
      status: 'shipped',
      requestedAt: DateTime.now().subtract(const Duration(days: 5)),
      shippedAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ]);

  static bool get _remote => SupabaseAuthService.isConfigured;

  /// Loads the requests saved on the server (administrators only). The demo
  /// records of local-only builds are replaced.
  static Future<void> hydrate() async {
    if (!_remote || SupabaseAuthService.currentUserId == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('uniform_requests')
          .select()
          .order('requested_at', ascending: false);
      DateTime? at(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
      uniformRequests.value = [
        for (final r in rows)
          UniformRequest(
            id: '${r['id']}',
            proName: '${r['pro_name']}',
            proId: '',
            address: '${r['address']}',
            status: '${r['status']}',
            requestedAt: at(r['requested_at']) ?? DateTime.now(),
            shippedAt: at(r['shipped_at']),
            deliveredAt: at(r['delivered_at']),
          ),
      ];
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'UniformManagementStore.hydrate');
    }
  }

  // Every write is server-first: `false` = refused, nothing changes.

  static Future<bool> addUniformRequest(UniformRequest request) => _write(
        (table) => table.insert(<String, dynamic>{
          'pro_name': request.proName,
          'address': request.address,
          'status': request.status,
        }),
        () => uniformRequests.value = [request, ...uniformRequests.value],
      );

  static Future<bool> updateStatus(String id, String status) {
    final now = DateTime.now();
    final stamp = now.toUtc().toIso8601String();
    return _write(
      (table) => table.update(<String, dynamic>{
        'status': status,
        if (status == 'shipped') 'shipped_at': stamp,
        if (status == 'delivered') 'delivered_at': stamp,
      }).eq('id', id),
      () => uniformRequests.value = uniformRequests.value
          .map((r) => r.id == id
              ? r.copyWith(
                  status: status,
                  shippedAt: status == 'shipped' ? now : r.shippedAt,
                  deliveredAt: status == 'delivered' ? now : r.deliveredAt,
                )
              : r)
          .toList(),
    );
  }

  static Future<bool> deleteRequest(String id) => _write(
        (table) => table.delete().eq('id', id),
        () => uniformRequests.value =
            uniformRequests.value.where((r) => r.id != id).toList(),
      );

  static Future<bool> _write(
    Future<dynamic> Function(SupabaseQueryBuilder table) remote,
    void Function() local,
  ) async {
    if (!_remote) {
      local();
      return true;
    }
    try {
      await remote(Supabase.instance.client.from('uniform_requests'));
    } catch (e, st) {
      AppErrorHandler.report(e, st, context: 'UniformManagementStore.write');
      return false;
    }
    await hydrate();
    return true;
  }

  static List<UniformRequest> get pendingRequests =>
      uniformRequests.value.where((r) => r.status == 'pending').toList();

  static List<UniformRequest> get shippedRequests =>
      uniformRequests.value.where((r) => r.status == 'shipped').toList();

  static List<UniformRequest> get deliveredRequests =>
      uniformRequests.value.where((r) => r.status == 'delivered').toList();
}
