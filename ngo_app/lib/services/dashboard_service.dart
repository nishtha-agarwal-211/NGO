import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';

/// Dashboard statistics fetched in a single RPC round-trip (`get_dashboard_stats`).
///
/// Admin-only fields (`donorCount`, `thisMonthDonationTotal`,
/// `upcomingBirthdayCount`, `upcomingAnniversaryCount`) are `null` for viewers.
class DashboardStats {
  final int activeMemberCount;
  final int upcomingEventCount;
  final int? donorCount;
  final double? thisMonthDonationTotal;
  final int? upcomingBirthdayCount;
  final int? upcomingAnniversaryCount;

  const DashboardStats({
    required this.activeMemberCount,
    required this.upcomingEventCount,
    this.donorCount,
    this.thisMonthDonationTotal,
    this.upcomingBirthdayCount,
    this.upcomingAnniversaryCount,
  });

  int get totalCelebrationsCount =>
      (upcomingBirthdayCount ?? 0) + (upcomingAnniversaryCount ?? 0);

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      activeMemberCount: (json['active_member_count'] as num?)?.toInt() ?? 0,
      upcomingEventCount:
          (json['upcoming_event_count'] as num?)?.toInt() ?? 0,
      donorCount: (json['donor_count'] as num?)?.toInt(),
      thisMonthDonationTotal:
          (json['this_month_donation_total'] as num?)?.toDouble(),
      upcomingBirthdayCount:
          (json['upcoming_birthday_count'] as num?)?.toInt(),
      upcomingAnniversaryCount:
          (json['upcoming_anniversary_count'] as num?)?.toInt(),
    );
  }
}

/// Single provider for all dashboard scalar stats (`get_dashboard_stats` RPC).
final dashboardStatsProvider = FutureProvider<DashboardStats>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final response = await client.rpc('get_dashboard_stats');
  return DashboardStats.fromJson(response as Map<String, dynamic>);
});
