import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../models/machine.dart';

/// Status shown as icon + text (never color alone).
class MachineStatusChip extends StatelessWidget {
  const MachineStatusChip(this.status, {super.key});
  final MachineStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final color = switch (status) {
      MachineStatus.operational => colors.success,
      MachineStatus.underMaintenance => colors.warning,
      MachineStatus.outOfService => scheme.error,
      MachineStatus.inactive => scheme.outline,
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
