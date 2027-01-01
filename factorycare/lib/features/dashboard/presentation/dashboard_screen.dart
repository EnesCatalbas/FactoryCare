// P-5.4 – Pano
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/dashboard_queries.dart';
import '../models/dashboard_metric.dart';
import '../providers/dashboard_providers.dart';
import 'metric_card.dart';
import '../../../app/app_theme.dart';
import '../../../shared/firebase/firestore_collections.dart';

/// Screen 5 — role-aware dashboard. Shows only the metrics the role may query,
/// each fetched with one scoped `count()` query on first display; pull to
/// refresh (or a card's retry) re-queries. No listeners, no polling.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session is! SessionReady) {
      return const Center(child: CircularProgressIndicator());
    }
    final user = session.user;
    final metrics = metricsFor(user, DateTime.now());
    final values = {
      for (final m in metrics) m: ref.watch(dashboardMetricProvider(m)),
    };

    final loaded = values.values.where((v) => v.hasValue).toList();
    final allLoaded = loaded.length == values.length;
    final allZero = allLoaded && loaded.every((v) => v.requireValue.count == 0);
    final anyFailed = values.values.any((v) => v.hasError && !v.hasValue);
    final oldest = loaded.isEmpty
        ? null
        : loaded
              .map((v) => v.requireValue.fetchedAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);

    Future<void> refresh() async {
      for (final m in metrics) {
        ref.invalidate(dashboardMetricProvider(m));
      }
      await Future.wait([
        for (final m in metrics)
          ref
              .read(dashboardMetricProvider(m).future)
              .then<void>((_) {}, onError: (_) {}),
      ]);
    }

    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: refresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = Spacing.sm;
          final width = constraints.maxWidth - 2 * Spacing.md;
          final columns = constraints.maxWidth >= 720 ? 4 : 2;
          double cardWidth(int count) => (width - gap * (count - 1)) / count;
          final urgent = [
            for (final m in urgentMetricsFor(user.roleId))
              if (metrics.contains(m)) m,
          ];
          final others = [
            for (final m in metrics)
              if (!urgent.contains(m)) m,
          ];
          Widget card(DashboardMetric m, {bool emphasized = false}) =>
              MetricCard(
                metric: m,
                value: values[m]!,
                emphasized: emphasized,
                onTap: () => context.go(m.route),
                onRetry: () => ref.invalidate(dashboardMetricProvider(m)),
              );
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(Spacing.md),
            children: [
              Text(
                'Hoş geldiniz, ${user.displayName}',
                style: theme.textTheme.titleLarge,
              ),
              Text(
                '${user.roleLabel} • ${scopeDescription(user.roleId)}',
                style: theme.textTheme.bodyMedium,
              ),
              if (oldest != null)
                Text(
                  'Son güncelleme: ${_hhmm(oldest)} (yenilemek için aşağı çekin)',
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: Spacing.md),
              if (anyFailed) ...[
                const WarningBanner(
                  'Bazı bilgiler alınamadı. İlgili kartlardan tekrar deneyebilirsiniz.',
                ),
                const SizedBox(height: Spacing.sm),
              ],
              if (allZero) ...[
                const _EmptyNote(),
                const SizedBox(height: Spacing.sm),
              ],
              _Shortcut(roleId: user.roleId),
              const SizedBox(height: Spacing.md),
              Text('Öncelikli', style: theme.textTheme.titleMedium),
              const SizedBox(height: Spacing.sm),
              // Same height, also when one label wraps and the other does not.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, m) in urgent.indexed) ...[
                      if (i > 0) const SizedBox(width: gap),
                      Expanded(child: card(m, emphasized: true)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Spacing.md),
              Text('Genel durum', style: theme.textTheme.titleMedium),
              const SizedBox(height: Spacing.sm),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final m in others)
                    SizedBox(width: cardWidth(columns), child: card(m)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// The one action each role starts most often.
class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.roleId});
  final String roleId;

  @override
  Widget build(BuildContext context) {
    final technician = roleId == RoleIds.technician;
    return FilledButton.icon(
      style: technician
          ? null
          : FilledButton.styleFrom(
              backgroundColor: StatusColors.of(context).warning,
            ),
      onPressed: () =>
          context.go(technician ? '/work-orders?status=active' : '/faults/new'),
      icon: Icon(technician ? Icons.assignment_outlined : Icons.add),
      label: Text(technician ? 'İşlerimi aç' : 'Arıza bildir'),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.inbox_outlined, color: Theme.of(context).colorScheme.outline),
      const SizedBox(width: Spacing.sm),
      const Expanded(
        child: Text(
          'Henüz gösterilecek operasyon kaydı yok. Kayıtlar eklendikçe burada görünecek.',
        ),
      ),
    ],
  );
}
