// P-12.1 – Rapor modeli ve sorgu
import '../../../shared/firebase/firestore_collections.dart';
import '../../dashboard/data/dashboard_queries.dart';
import '../models/report.dart';

/// Plain description of a report query, used for both the count and the list so
/// they always agree and share one index. Being data, tests can assert scoping.
class ReportQuery {
  const ReportQuery({
    required this.collection,
    required this.filters,
    required this.orderBy,
    required this.descending,
  });

  final String collection;
  final List<QueryFilter> filters;
  final String orderBy;
  final bool descending;
}

/// Builds the query for [f] as seen by the user, or null when the role may not
/// report on that section. The owner constraint is part of the query itself:
/// nothing outside the role's scope is ever requested.
ReportQuery? reportQueryFor(
  ReportFilters f, {
  required String uid,
  required String roleId,
  required DateTime now,
}) {
  if (!ReportSection.forRole(roleId).contains(f.section)) return null;
  final ownerField = switch ((roleId, f.section)) {
    (RoleIds.operator, _) => 'reporterId',
    (RoleIds.technician, ReportSection.workOrders) => 'assignedTechnicianId',
    (RoleIds.technician, _) => 'performedById',
    _ => null,
  };
  final date = f.section.dateField;
  final isPlans = f.section == ReportSection.plans;
  final p = f.period;
  return ReportQuery(
    collection: f.section.collection,
    orderBy: date ?? 'name',
    descending: date != null && !isPlans,
    filters: [
      if (ownerField != null) QueryFilter(ownerField, FilterOp.equals, uid),
      if (f.status != null) QueryFilter('status', FilterOp.equals, f.status!),
      if (date != null)
        if (p.days == null) ...[
          QueryFilter(date, FilterOp.greaterOrEqual, p.from!),
          QueryFilter(
            date,
            FilterOp.lessOrEqual,
            // Last microsecond of the inclusive end day.
            DateTime(
              p.to!.year,
              p.to!.month,
              p.to!.day + 1,
            ).subtract(const Duration(microseconds: 1)),
          ),
        ] else if (isPlans)
          // Plans look ahead: due within N days, including overdue ones.
          QueryFilter(
            date,
            FilterOp.lessOrEqual,
            now.add(Duration(days: p.days!)),
          )
        else
          QueryFilter(
            date,
            FilterOp.greaterOrEqual,
            now.subtract(Duration(days: p.days!)),
          ),
    ],
  );
}
