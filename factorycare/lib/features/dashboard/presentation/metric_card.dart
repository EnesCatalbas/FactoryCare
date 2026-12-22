import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../models/dashboard_metric.dart';

/// One dashboard indicator. A failed count shows an error (with retry) and is
/// never rendered as zero; zero is a real, labelled value.
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.metric,
    required this.value,
    required this.onTap,
    required this.onRetry,
  });

  final DashboardMetric metric;
  final AsyncValue<DashboardCount> value;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(metric.icon, color: theme.colorScheme.primary),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      metric.label,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              _body(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    // A refresh that fails after a success must not look current.
    if (value.hasError && !value.hasValue) {
      final error = value.error is AppException
          ? value.error! as AppException
          : const AppException(
              AppErrorKind.unknown,
              'Beklenmeyen bir hata oluştu.',
            );
      final denied = error.kind == AppErrorKind.permissionDenied;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                denied ? Icons.lock_outline : Icons.error_outline,
                size: 18,
                color: theme.colorScheme.error,
              ),
              const SizedBox(width: Spacing.xs),
              Expanded(
                child: Text(
                  denied ? 'Erişim yok' : 'Alınamadı',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
          Text(error.message, style: theme.textTheme.bodySmall),
          if (!denied)
            TextButton(onPressed: onRetry, child: const Text('Tekrar dene')),
        ],
      );
    }
    if (value.isLoading && !value.hasValue) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: Spacing.sm),
        child: SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final count = value.requireValue.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$count', style: theme.textTheme.headlineMedium),
        if (count == 0) Text('Kayıt yok', style: theme.textTheme.bodySmall),
      ],
    );
  }
}
