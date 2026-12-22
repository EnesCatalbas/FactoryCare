import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';

class PlanStatusChip extends StatelessWidget {
  const PlanStatusChip(this.status, {super.key});
  final PlanStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = StatusColors.of(context);
    final color = switch (status) {
      PlanStatus.active => colors.success,
      PlanStatus.paused => colors.warning,
      PlanStatus.retired => scheme.outline,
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

String formatDay(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String formatStamp(DateTime d) =>
    '${formatDay(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Footer of a paged list (load more / retry / spacing).
class PagedFooter extends StatelessWidget {
  const PagedFooter({
    super.key,
    required this.hasMore,
    required this.loadingMore,
    required this.loadMoreError,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreError;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: Column(
          children: [
            ErrorBanner(loadMoreError!),
            TextButton(onPressed: onLoadMore, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }
    if (loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(Spacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: OutlinedButton(
          onPressed: onLoadMore,
          child: const Text('Daha fazla yükle'),
        ),
      );
    }
    return const SizedBox(height: Spacing.sm);
  }
}

/// Machine name lookup shared by tiles; falls back gracefully if unavailable.
String machineLabel(WidgetRef ref, String machineId, {String? snapshot}) {
  final labels = ref.watch(machineLabelsProvider).value;
  return labels?[machineId] ?? snapshot ?? 'Makine';
}

/// Message shown instead of a list the role cannot use.
class NotAvailableView extends StatelessWidget {
  const NotAvailableView({super.key});

  @override
  Widget build(BuildContext context) => const EmptyView(
    icon: Icons.lock_outline,
    message: 'Bu bölüm rolünüz için kullanılamıyor.',
  );
}
