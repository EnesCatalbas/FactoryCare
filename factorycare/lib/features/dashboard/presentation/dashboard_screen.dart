import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/dashboard_queries.dart';
import '../providers/dashboard_providers.dart';
import 'metric_card.dart';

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
          final columns = constraints.maxWidth >= 720 ? 3 : 2;
          final cardWidth =
              (constraints.maxWidth - 2 * Spacing.md - gap * (columns - 1)) /
              columns;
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
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final m in metrics)
                    SizedBox(
                      width: cardWidth,
                      child: MetricCard(
                        metric: m,
                        value: values[m]!,
                        onTap: () => context.go(m.route),
                        onRetry: () =>
                            ref.invalidate(dashboardMetricProvider(m)),
                      ),
                    ),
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
