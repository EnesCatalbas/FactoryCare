import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/providers/auth_providers.dart';

/// Temporary protected landing page (screen 5 Dashboard is implemented in P05).
class HomePlaceholderScreen extends ConsumerWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = session is SessionReady ? session.user.displayName : '';
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('FactoryCare'),
        actions: [
          IconButton(
            tooltip: 'Profilim',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.go('/profile'),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.precision_manufacturing,
                size: 72,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text('Hoş geldiniz, $name', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Fabrika bakım ve arıza yönetimi'),
            ],
          ),
        ),
      ),
    );
  }
}
