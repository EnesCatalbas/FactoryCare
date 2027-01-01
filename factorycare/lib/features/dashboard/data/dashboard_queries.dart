// P-5.1 – Göstergeler ve sorgular
import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../models/dashboard_metric.dart';

enum FilterOp { equals, isIn, greaterOrEqual, lessOrEqual }

class QueryFilter {
  const QueryFilter(this.field, this.op, this.value);
  final String field;
  final FilterOp op;

  /// A `String`, a `List` of strings or a `DateTime` (converted to a Timestamp by the repository).
  final Object value;

  @override
  String toString() => '$field ${op.name} $value';
}

/// Plain description of a count query: one collection plus filters. Keeping it
/// as data lets tests assert that every role's query is scoped (and therefore
/// accepted by Firestore Rules) without a Firestore instance.
class MetricQuery {
  const MetricQuery(this.collection, this.filters);
  final String collection;
  final List<QueryFilter> filters;
}

const activeFaultStatuses = ['open', 'triaged', 'in_progress'];
const openWorkOrderStatuses = ['open', 'assigned', 'in_progress'];
const assignedWorkOrderStatuses = ['assigned', 'in_progress'];
const completedMaintenanceDays = 30;

/// Builds the count query for [metric] as seen by [user], or null when the role
/// has no access to that metric (the card is then not shown). Queries are
/// always constrained to what Firestore Rules allow the role to read; the
/// dashboard never counts everything and hides the rest in the UI.
///
/// Technician fault metrics are intentionally absent: Rules do not yet allow a
/// Technician to read `fault_reports` (see docs/firebase-setup.md, known limits).
MetricQuery? metricQueryFor(
  DashboardMetric metric,
  AppUser user,
  DateTime now,
) {
  final role = user.roleId;
  final isStaff = role == RoleIds.admin || role == RoleIds.maintenanceManager;
  final isTechnician = role == RoleIds.technician;
  final isOperator = role == RoleIds.operator;

  QueryFilter ownFaults() =>
      QueryFilter('reporterId', FilterOp.equals, user.uid);

  switch (metric) {
    case DashboardMetric.machines:
      // Every active user may read machines.
      return const MetricQuery(FirestoreCollections.machines, []);

    case DashboardMetric.activeFaults:
      if (!isStaff && !isOperator) return null;
      return MetricQuery(FirestoreCollections.faultReports, [
        if (isOperator) ownFaults(),
        const QueryFilter('status', FilterOp.isIn, activeFaultStatuses),
      ]);

    case DashboardMetric.criticalFaults:
      if (!isStaff && !isOperator) return null;
      return MetricQuery(FirestoreCollections.faultReports, [
        if (isOperator) ownFaults(),
        const QueryFilter('priority', FilterOp.equals, 'critical'),
        const QueryFilter('status', FilterOp.isIn, activeFaultStatuses),
      ]);

    case DashboardMetric.openWorkOrders:
      if (isStaff) {
        return const MetricQuery(FirestoreCollections.workOrders, [
          QueryFilter('status', FilterOp.isIn, openWorkOrderStatuses),
        ]);
      }
      if (isTechnician) {
        return MetricQuery(FirestoreCollections.workOrders, [
          QueryFilter('assignedTechnicianId', FilterOp.equals, user.uid),
          const QueryFilter('status', FilterOp.isIn, assignedWorkOrderStatuses),
        ]);
      }
      return null;

    case DashboardMetric.pendingPlans:
      if (!isStaff && !isTechnician) return null;
      // Active plans whose due date has arrived.
      return MetricQuery(FirestoreCollections.maintenancePlans, [
        const QueryFilter('status', FilterOp.equals, 'active'),
        QueryFilter('nextDueAt', FilterOp.lessOrEqual, now),
      ]);

    case DashboardMetric.completedMaintenance:
      if (!isStaff && !isTechnician) return null;
      return MetricQuery(FirestoreCollections.maintenanceRecords, [
        if (isTechnician)
          QueryFilter('performedById', FilterOp.equals, user.uid),
        QueryFilter(
          'performedAt',
          FilterOp.greaterOrEqual,
          now.subtract(const Duration(days: completedMaintenanceDays)),
        ),
      ]);
  }
}

/// Metrics shown to [user], in display order.
List<DashboardMetric> metricsFor(AppUser user, DateTime now) => [
  for (final m in DashboardMetric.values)
    if (metricQueryFor(m, user, now) != null) m,
];

/// Short Turkish description of the data scope shown on the dashboard.
String scopeDescription(String roleId) => switch (roleId) {
  RoleIds.admin ||
  RoleIds.maintenanceManager => 'Kapsam: tüm operasyon kayıtları',
  RoleIds.technician => 'Kapsam: size atanan işler ve kendi bakım kayıtlarınız',
  RoleIds.operator => 'Kapsam: kendi arıza bildirimleriniz ve makineler',
  _ => '',
};

/// Metrics that need attention first; shown larger at the top of the dashboard.
List<DashboardMetric> urgentMetricsFor(String roleId) =>
    roleId == RoleIds.technician
    ? const [DashboardMetric.openWorkOrders, DashboardMetric.pendingPlans]
    : const [DashboardMetric.criticalFaults, DashboardMetric.activeFaults];
