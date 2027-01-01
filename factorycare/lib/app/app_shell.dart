// P-4.3 – Kabuk
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/navigation/app_destinations.dart';
import '../features/auth/providers/auth_providers.dart';

/// Role-aware navigation shell for all protected main destinations: a bottom
/// bar with the role's primary destinations and a drawer with everything the
/// role may see, plus profile, settings and sign-out.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session is! SessionReady) {
      // The router redirects away; never render protected content meanwhile.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = session.user;
    final destinations = AppDestinations.forRole(user.roleId);
    final primary = AppDestinations.primaryForRole(user.roleId);
    final current = AppDestinations.forLocation(location);
    final selected = primary.indexWhere((d) => d == current);

    return Scaffold(
      appBar: AppBar(title: Text(current?.label ?? 'FactoryCare')),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              UserAccountHeader(
                name: user.displayName,
                email: user.email,
                role: user.roleLabel,
              ),
              for (final d in destinations)
                ListTile(
                  leading: Icon(d.icon),
                  title: Text(d.label),
                  selected: d == current,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go(d.route);
                  },
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Profilim'),
                onTap: () {
                  Navigator.of(context).pop();
                  context.go('/profile');
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Ayarlar'),
                onTap: () {
                  Navigator.of(context).pop();
                  context.go('/settings');
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Çıkış yap'),
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(sessionProvider.notifier).signOut();
                },
              ),
            ],
          ),
        ),
      ),
      body: child,
      // Secondary destinations (drawer only) have no bottom-bar selection.
      bottomNavigationBar: selected < 0
          ? null
          : NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (i) => context.go(primary[i].route),
              destinations: [
                for (final d in primary)
                  NavigationDestination(icon: Icon(d.icon), label: d.label),
              ],
            ),
    );
  }
}

class UserAccountHeader extends StatelessWidget {
  const UserAccountHeader({
    super.key,
    required this.name,
    required this.email,
    required this.role,
  });

  final String name;
  final String email;
  final String role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.secondary,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
          ),
          Text(email, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text(role, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}
