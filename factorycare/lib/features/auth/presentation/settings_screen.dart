import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_providers.dart';

/// Screen 23 — Settings: account summary, app information and sign-out.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session is! SessionReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = session.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar'),
        leading: BackButton(onPressed: () => context.go('/dashboard')),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(user.displayName),
            subtitle: Text('${user.email}\n${user.roleLabel}'),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/profile'),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('FactoryCare'),
            subtitle: Text('Fabrika bakım ve arıza yönetimi • Sürüm 1.0.0'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Çıkış yap'),
            onTap: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
