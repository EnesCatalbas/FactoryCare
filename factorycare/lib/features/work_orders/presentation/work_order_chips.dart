// P-8.5 – İş emri listesi
import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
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
      WorkOrderStatus.cancelled => scheme.onSurfaceVariant,
    };
    return StatusBadge(icon: status.icon, label: status.label, color: color);
  }
}
