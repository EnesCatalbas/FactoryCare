// P-6.6 – Makine listesi
import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
import '../models/machine.dart';

Color machineStatusColor(BuildContext context, MachineStatus status) {
  final scheme = Theme.of(context).colorScheme;
  final colors = StatusColors.of(context);
  return switch (status) {
    MachineStatus.operational => colors.success,
    MachineStatus.underMaintenance => colors.warning,
    MachineStatus.outOfService => scheme.error,
    MachineStatus.inactive => scheme.onSurfaceVariant,
  };
}

/// Status shown as icon + text (never color alone).
class MachineStatusChip extends StatelessWidget {
  const MachineStatusChip(this.status, {super.key});
  final MachineStatus status;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      icon: status.icon,
      label: status.label,
      color: machineStatusColor(context, status),
    );
  }
}
