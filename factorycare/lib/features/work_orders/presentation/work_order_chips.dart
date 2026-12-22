import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../models/work_order.dart';

/// Status as icon + text, never color alone.
class WorkOrderStatusChip extends StatelessWidget {
  const WorkOrderStatusChip(this.status, {super.key});
  final WorkOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final color = switch (status) {
      WorkOrderStatus.open => scheme.error,
      WorkOrderStatus.assigned || WorkOrderStatus.inProgress => colors.warning,
      WorkOrderStatus.completed => colors.success,
      WorkOrderStatus.cancelled => scheme.outline,
    };
    return Chip(
      avatar: Icon(status.icon, size: 18, color: color),
      label: Text(status.label),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: color),
      backgroundColor: color.withValues(alpha: 0.10),
    );
  }
}
