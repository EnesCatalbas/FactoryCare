import 'package:flutter/material.dart';

/// The six dashboard indicators (docs/modules/dashboard.md, FR-DASH-001).
enum DashboardMetric {
  machines(
    label: 'Toplam makine',
    icon: Icons.precision_manufacturing_outlined,
    route: '/machines',
  ),
  activeFaults(
    label: 'Açık arıza',
    icon: Icons.report_problem_outlined,
    route: '/faults?status=active',
  ),
  openWorkOrders(
    label: 'Açık iş emri',
    icon: Icons.assignment_outlined,
    route: '/work-orders?status=active',
  ),
  pendingPlans(
    label: 'Bekleyen bakım',
    icon: Icons.event_repeat_outlined,
    route: '/maintenance-plans?due=true',
  ),
  completedMaintenance(
    label: 'Tamamlanan bakım (30 gün)',
    icon: Icons.build_circle_outlined,
    route: '/reports?metric=completed-maintenance&days=30',
  ),
  criticalFaults(
    label: 'Kritik arıza',
    icon: Icons.priority_high,
    route: '/faults?priority=critical&status=active',
  );

  const DashboardMetric({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;

  /// Destination list/filter opened when the card is tapped.
  final String route;
}

/// A fetched count and when it was fetched (so stale data is never shown as
/// current).
class DashboardCount {
  const DashboardCount(this.count, this.fetchedAt);
  final int count;
  final DateTime fetchedAt;
}
