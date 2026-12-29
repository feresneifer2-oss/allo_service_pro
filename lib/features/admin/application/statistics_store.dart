import '../../requests/application/request_store.dart';
import '../../requests/models/service_request.dart';
import '../../../core/data/tunisian_locations.dart';
import '../../../core/models/request_status.dart';
import 'admin_store.dart';

class StatisticsStore {
  StatisticsStore._();

  static Map<String, int> getRequestsByCategory() {
    final Map<String, int> categoryStats = {};

    for (final request in RequestStore.requests.value) {
      final category = request.serviceTitleFr;
      categoryStats[category] = (categoryStats[category] ?? 0) + 1;
    }

    return categoryStats;
  }

  static Map<String, int> getRequestsByRegion() {
    final Map<String, int> regionStats = {};

    for (final request in RequestStore.requests.value) {
      final region = request.governorate ??
          TunisianLocations.fromAddress(request.address)?.governorateFr ??
          'Autre';

      regionStats[region] = (regionStats[region] ?? 0) + 1;
    }

    return regionStats;
  }

  static Map<String, int> getRequestsByStatus() {
    final Map<String, int> statusStats = {};

    for (final request in RequestStore.requests.value) {
      final status = request.status.labelFr(request.status);
      statusStats[status] = (statusStats[status] ?? 0) + 1;
    }

    return statusStats;
  }

  static double getAverageRating() {
    final ratedRequests =
        RequestStore.requests.value.where((r) => r.rating != null).toList();

    if (ratedRequests.isEmpty) return 0.0;

    final totalRating = ratedRequests.fold<double>(
      0.0,
      (sum, r) => sum + (r.rating ?? 0.0),
    );

    return totalRating / ratedRequests.length;
  }

  /// The platform earns the subscriptions; tokens are free.
  static int getTotalRevenue() => AdminStore.cashRevenueTnd;

  static List<ServiceRequest> getRecentRequests(int limit) {
    return RequestStore.requests.value.take(limit).toList();
  }

  static Map<String, dynamic> getMonthlyStats() {
    final Map<String, dynamic> monthlyStats = {};
    final now = DateTime.now();

    for (int i = 0; i < 6; i++) {
      final month = DateTime(now.year, now.month - i, 1);
      final monthKey = '${month.month}/${month.year}';

      final monthRequests = RequestStore.requests.value.where((r) {
        return r.createdAt.month == month.month &&
            r.createdAt.year == month.year;
      }).length;

      monthlyStats[monthKey] = monthRequests;
    }

    return monthlyStats;
  }
}
