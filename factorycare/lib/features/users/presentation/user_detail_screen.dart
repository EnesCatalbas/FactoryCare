// P-11.4 – Kullanıcı listesi ve detayı
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/models/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../machines/providers/machine_providers.dart';
import '../models/user_admin.dart';
import '../providers/user_admin_providers.dart';
import '../../../core/widgets/initials_avatar.dart';

/// Screen 8 — User Detail (Admin only).
class UserDetailScreen extends ConsumerWidget {
  const UserDetailScreen({super.key, required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isAdminProvider)) {
      return AccessDeniedView(onBack: () => context.go('/dashboard'));
    }
    return ref
        .watch(userDetailProvider(uid))
        .when(
          loading: () => const LoadingView(message: 'Kullanıcı yükleniyor...'),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(userDetailProvider(uid)),
            onBack: () => context.go('/users'),
          ),
          data: (u) => u == null
              ? EmptyView(
                  icon: Icons.person_off_outlined,
                  message: 'Kullanıcı bulunamadı.',
                  actionLabel: 'Kullanıcı listesine dön',
                  onAction: () => context.go('/users'),
                )
              : _Content(user: u),
        );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionProvider);
    final isSelf = session is SessionReady && session.user.uid == user.uid;
    final catalog = ref.watch(referenceCatalogProvider).value;
    final factory = catalog?.factory(user.factoryId)?.display;
    String? department;
    for (final d in catalog?.departments ?? const []) {
      if (d.id == user.departmentId) department = d.display;
    }

    Widget row(String l, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(l, style: theme.textTheme.bodySmall),
                ),
                Expanded(child: Text(v)),
              ],
            ),
          );

    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/users'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kullanıcı listesi'),
          ),
        ),
        Row(
          children: [
            InitialsAvatar(user.displayName, radius: 28),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Text(
                user.displayName,
                style: theme.textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [
            StatusBadge(
              icon: Icons.badge_outlined,
              label: roleLabel(user.roleId),
            ),
            StatusBadge(
              icon: user.isActive ? Icons.check_circle_outline : Icons.block,
              label: user.isActive ? 'Aktif' : 'Pasif',
            ),
            if (isSelf)
              const StatusBadge(icon: Icons.person_outline, label: 'Siz'),
          ],
        ),
        const SizedBox(height: Spacing.md),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                row('E-posta', user.email),
                row('Telefon', user.phone),
                row('Görev', user.jobTitle),
                row('Fabrika', factory),
                row('Bölüm', department),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        if (isSelf)
          const Text(
            'Kendi rolünüzü veya durumunuzu değiştiremezsiniz; yalnız profil bilgileriniz düzenlenebilir.',
          ),
        const SizedBox(height: Spacing.sm),
        FilledButton.icon(
          onPressed: () => context.go('/users/${user.uid}/edit'),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Düzenle'),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
