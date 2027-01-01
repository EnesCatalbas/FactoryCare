// P-5.1 – Göstergeler ve sorgular
import 'package:flutter/material.dart';

import '../../../core/widgets/record_type.dart';

/// The six dashboard indicators (prompts/Modules/Dashboard/base.txt, FR-DASH-001).
enum DashboardMetric {
  machines(
    label: 'Toplam makine',
    type: RecordType.machine,
    route: '/machines',
  ),
  activeFaults(
    label: 'Açık arıza',
    type: RecordType.fault,
    route: '/faults?status=active',
  ),
  openWorkOrders(
    label: 'Açık iş emri',
    type: RecordType.workOrder,
    route: '/work-orders?status=active',
  ),
  pendingPlans(
    label: 'Bekleyen bakım',
    type: RecordType.maintenancePlan,
    route: '/maintenance-plans?due=true',
  ),
  completedMaintenance(
    label: 'Tamamlanan bakım (30 gün)',
    type: RecordType.maintenanceRecord,
    route: '/reports?metric=completed-maintenance&days=30',
  ),
  criticalFaults(
    label: 'Kritik arıza',
    type: RecordType.fault,
    icon: Icons.priority_high,
    route: '/faults?priority=critical&status=active',
  );

  const DashboardMetric({
    required this.label,
    required this.type,
    required this.route,
    this.icon,
  });

  final String label;
  final RecordType type;

  /// Replaces the type's icon.
  final IconData? icon;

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
