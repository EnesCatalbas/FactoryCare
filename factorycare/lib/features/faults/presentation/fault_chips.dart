// P-7.5 – Arıza listesi
import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
import '../models/fault_report.dart';

/// Status/priority shown as icon + text, never color alone.
class FaultStatusChip extends StatelessWidget {
  const FaultStatusChip(this.status, {super.key});
  final FaultStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final color = switch (status) {
      FaultStatus.open => scheme.error,
      FaultStatus.triaged || FaultStatus.inProgress => colors.warning,
      FaultStatus.resolved => colors.success,
      FaultStatus.closed || FaultStatus.cancelled => scheme.onSurfaceVariant,
    };
    return StatusBadge(icon: status.icon, label: status.label, color: color);
  }
}

Color faultPriorityColor(BuildContext context, FaultPriority priority) {
  final scheme = Theme.of(context).colorScheme;
  return switch (priority) {
    FaultPriority.critical => scheme.error,
    FaultPriority.high => StatusColors.of(context).warning,
    FaultPriority.normal => scheme.primary,
    FaultPriority.low => scheme.onSurfaceVariant,
  };
}

class FaultPriorityChip extends StatelessWidget {
  const FaultPriorityChip(this.priority, {super.key});
  final FaultPriority priority;

  @override
  Widget build(BuildContext context) => StatusBadge(
    icon: priority.icon,
    label: priority.label,
    color: faultPriorityColor(context, priority),
  );
}

String formatDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// "5 dakika önce" for the last week, the full date for anything older.
String formatRelative(DateTime d, {DateTime? now}) {
  final age = (now ?? DateTime.now()).difference(d);
  if (age.isNegative || age.inDays >= 7) return formatDateTime(d);
  if (age.inMinutes < 1) return 'Az önce';
  if (age.inHours < 1) return '${age.inMinutes} dakika önce';
  if (age.inDays < 1) return '${age.inHours} saat önce';
  return '${age.inDays} gün önce';
}
