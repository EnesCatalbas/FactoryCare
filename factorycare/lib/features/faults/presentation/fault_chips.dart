import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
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
      FaultStatus.closed || FaultStatus.cancelled => scheme.outline,
    };
    return _Chip(status.icon, status.label, color);
  }
}

class FaultPriorityChip extends StatelessWidget {
  const FaultPriorityChip(this.priority, {super.key});
  final FaultPriority priority;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final color = switch (priority) {
      FaultPriority.critical => scheme.error,
      FaultPriority.high => colors.warning,
      FaultPriority.normal => scheme.primary,
      FaultPriority.low => scheme.outline,
    };
    return _Chip(priority.icon, priority.label, color);
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label, this.color);
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(icon, size: 18, color: color),
    label: Text(label),
    visualDensity: VisualDensity.compact,
    side: BorderSide(color: color),
    backgroundColor: color.withValues(alpha: 0.10),
  );
}

String formatDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}
