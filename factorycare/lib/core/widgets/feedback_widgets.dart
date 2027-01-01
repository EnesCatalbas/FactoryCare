// P-1.3 – Durum görünümleri ve geri bildirim
import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../constants/spacing.dart';
import '../errors/app_exception.dart';

/// Inline error message (icon + text; never color alone).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _Banner(
      icon: Icons.error_outline,
      message: message,
      background: scheme.errorContainer,
      foreground: scheme.onErrorContainer,
    );
  }
}

/// Inline confirmation shown only after an operation really succeeded.
class SuccessBanner extends StatelessWidget {
  const SuccessBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final color = StatusColors.of(context).success;
    return _Banner(
      icon: Icons.check_circle_outline,
      message: message,
      background: color.withValues(alpha: 0.12),
      foreground: color,
    );
  }
}

/// Inline warning, e.g. "showing data that could not be refreshed".
class WarningBanner extends StatelessWidget {
  const WarningBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final color = StatusColors.of(context).warning;
    return _Banner(
      icon: Icons.warning_amber_rounded,
      message: message,
      background: color.withValues(alpha: 0.12),
      foreground: color,
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.message,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String message;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: Spacing.sm),
          Expanded(
            child: Text(message, style: TextStyle(color: foreground)),
          ),
        ],
      ),
    );
  }
}

/// Filled button that locks itself and shows a spinner while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.busy,
    required this.onPressed,
    required this.label,
  });

  final bool busy;
  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label),
  );
}

void showSuccessSnackBar(BuildContext context, String message) =>
    _showSnackBar(context, message, Icons.check_circle_outline, isError: false);

void showErrorSnackBar(BuildContext context, String message) =>
    _showSnackBar(context, message, Icons.error_outline, isError: true);

void _showSnackBar(
  BuildContext context,
  String message,
  IconData icon, {
  required bool isError,
}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Floats high enough to leave a screen's fixed action button usable.
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(
          Spacing.md,
          0,
          Spacing.md,
          Spacing.xl * 2 + Spacing.md,
        ),
        backgroundColor: isError
            ? scheme.error
            : StatusColors.of(context).success,
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: Spacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// Runs a write/action and reports its real outcome. The success message is
/// shown only after [action] completes without throwing; any failure (including
/// permission errors) shows the typed error message instead. Returns true on
/// success.
Future<bool> runWithFeedback(
  BuildContext context,
  Future<void> Function() action, {
  required String successMessage,
}) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      showErrorSnackBar(context, mapFirestoreError(e).message);
    }
    return false;
  }
  if (context.mounted) showSuccessSnackBar(context, successMessage);
  return true;
}
