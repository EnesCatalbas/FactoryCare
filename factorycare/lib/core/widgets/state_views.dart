import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/spacing.dart';
import '../errors/app_exception.dart';
import 'feedback_widgets.dart';

/// Centered, width-limited block used by all full-area states.
class _StateLayout extends StatelessWidget {
  const _StateLayout({
    required this.icon,
    required this.title,
    this.message,
    this.color,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? message;
  final Color? color;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Spacing.maxContentWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 56, color: color ?? theme.colorScheme.outline),
              const SizedBox(height: Spacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              if (message != null) ...[
                const SizedBox(height: Spacing.sm),
                Text(message!, textAlign: TextAlign.center),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: Spacing.md),
                ...actions,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading state for a content area.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = 'Yükleniyor...'});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: Spacing.md),
        Text(message),
      ],
    ),
  );
}

/// Empty state. Pass [actionLabel]/[onAction] only for roles allowed to create.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: icon,
    title: message,
    actions: [
      if (actionLabel != null && onAction != null)
        FilledButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

/// Error state. Permission errors explain the access problem and offer a safe
/// way back instead of a retry; other errors offer "Tekrar dene".
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.retryLabel = 'Tekrar dene',
    this.onBack,
  });

  final Object error;
  final VoidCallback? onRetry;
  final String retryLabel;

  /// Safe return (e.g. to the dashboard), used for permission errors.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final e = error is AppException
        ? error as AppException
        : mapFirestoreError(error);
    final color = Theme.of(context).colorScheme.error;
    if (e.kind == AppErrorKind.permissionDenied) {
      return AccessDeniedView(message: e.message, onBack: onBack);
    }
    return _StateLayout(
      icon: e.kind == AppErrorKind.network
          ? Icons.cloud_off
          : Icons.error_outline,
      color: color,
      title: 'Bir sorun oluştu',
      message: e.message,
      actions: [
        if (onRetry != null)
          FilledButton(onPressed: onRetry, child: Text(retryLabel)),
      ],
    );
  }
}

/// Shown when the role is not allowed to see a screen or its data.
class AccessDeniedView extends StatelessWidget {
  const AccessDeniedView({
    super.key,
    this.message = 'Bu bölüme erişim yetkiniz yok.',
    this.onBack,
  });

  final String message;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: Icons.lock_outline,
    color: Theme.of(context).colorScheme.error,
    title: 'Erişim reddedildi',
    message:
        '$message Rolünüze tanımlı bölümlere gezinme menüsünden ulaşabilirsiniz.',
    actions: [
      if (onBack != null)
        OutlinedButton(onPressed: onBack, child: const Text('Panele dön')),
    ],
  );
}

/// Renders an [AsyncValue] with the shared loading/empty/error states. When a
/// refresh fails but older data exists, the data stays visible together with a
/// warning, so stale data is never presented as current.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.builder,
    this.isEmpty,
    this.emptyMessage = 'Kayıt bulunamadı.',
    this.emptyAction,
    this.onRetry,
    this.onBack,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final bool Function(T data)? isEmpty;
  final String emptyMessage;

  /// Optional CTA, provided only to roles allowed to create records.
  final Widget? emptyAction;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    if (value.hasError && !value.hasValue) {
      return ErrorView(error: value.error!, onRetry: onRetry, onBack: onBack);
    }
    if (!value.hasValue) return const LoadingView();

    final data = value.requireValue;
    if (isEmpty?.call(data) ?? false) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          EmptyView(message: emptyMessage),
          ?emptyAction,
        ],
      );
    }
    if (value.hasError) {
      final e = value.error is AppException
          ? value.error! as AppException
          : mapFirestoreError(value.error!);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.sm),
            child: WarningBanner(
              'Veriler güncellenemedi; gösterilen bilgiler eski olabilir. ${e.message}',
            ),
          ),
          Expanded(child: builder(data)),
        ],
      );
    }
    return builder(data);
  }
}

/// Route placeholder that keeps a documented screen's identity until its
/// feature prompt implements it.
class FeaturePlaceholderScreen extends StatelessWidget {
  const FeaturePlaceholderScreen({
    super.key,
    required this.title,
    this.icon = Icons.construction_outlined,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      EmptyView(icon: icon, message: '$title bölümü henüz hazır değil.');
}
