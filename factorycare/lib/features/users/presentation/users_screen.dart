import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/text/turkish.dart';
import '../../../core/widgets/state_views.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../../maintenance/presentation/maintenance_widgets.dart';
import '../models/user_admin.dart';
import '../providers/user_admin_providers.dart';

/// Screen 7 — User Management (Admin only). Lists only what is needed for the
/// job: name, role, status; contact data stays on the detail screen.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key, this.initialFilters = const UserFilters()});
  final UserFilters initialFilters;

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  String _search = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(userListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  UserListController get _controller => ref.read(userListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminProvider)) {
      return AccessDeniedView(onBack: () => context.go('/dashboard'));
    }
    final state = ref.watch(userListProvider);
    final f = state.filters;
    final q = searchKey(_search);
    final shown = [
      for (final u in state.items)
        if (q.isEmpty || searchKey(u.displayName).contains(q)) u,
    ];

    Widget body;
    if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Kullanıcılar yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = EmptyView(
        icon: Icons.group_outlined,
        message: f.isEmpty
            ? 'Henüz kullanıcı yok.'
            : 'Filtreye uygun kullanıcı bulunamadı.',
        actionLabel: f.isEmpty ? null : 'Filtreleri temizle',
        onAction: f.isEmpty
            ? null
            : () => _controller.setFilters(const UserFilters()),
      );
    } else if (shown.isEmpty && !state.hasMore) {
      body = const EmptyView(
        icon: Icons.search_off,
        message: 'Aramaya uygun kullanıcı bulunamadı.',
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _controller.refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            0,
            Spacing.md,
            Spacing.xl * 2,
          ),
          itemCount: shown.length + 1,
          itemBuilder: (context, i) {
            if (i == shown.length) {
              return PagedFooter(
                hasMore: state.hasMore,
                loadingMore: state.loadingMore,
                loadMoreError: state.loadMoreError?.message,
                onLoadMore: _controller.loadMore,
              );
            }
            return _UserTile(
              user: shown[i],
              onTap: () => context.go('/users/${shown[i].uid}'),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Ada göre ara (yüklenen kayıtlar)',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: Spacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('role-${f.roleId}'),
                        isExpanded: true,
                        initialValue: f.roleId,
                        decoration: const InputDecoration(labelText: 'Rol'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tümü'),
                          ),
                          for (final r in RoleIds.all)
                            DropdownMenuItem<String?>(
                              value: r,
                              child: Text(roleLabel(r)),
                            ),
                        ],
                        onChanged: (v) =>
                            _controller.setFilters(f.copyWith(roleId: v)),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('status-${f.status}'),
                        isExpanded: true,
                        initialValue: f.status,
                        decoration: const InputDecoration(labelText: 'Durum'),
                        items: const [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tümü'),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'active',
                            child: Text('Aktif'),
                          ),
                          DropdownMenuItem<String?>(
                            value: 'inactive',
                            child: Text('Pasif'),
                          ),
                        ],
                        onChanged: (v) =>
                            _controller.setFilters(f.copyWith(status: v)),
                      ),
                    ),
                  ],
                ),
                if (state.error != null && state.items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Spacing.sm),
                    child: WarningBanner(
                      'Liste güncellenemedi; gösterilenler eski olabilir. ${state.error!.message}',
                    ),
                  ),
              ],
            ),
          ),
          if (state.loading && state.items.isNotEmpty)
            const LinearProgressIndicator(),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap});
  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    final active = user.isActive;
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.displayName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (user.jobTitle != null) Text(user.jobTitle!),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.sm,
                children: [
                  Chip(
                    avatar: const Icon(Icons.badge_outlined, size: 18),
                    label: Text(roleLabel(user.roleId)),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    avatar: Icon(
                      active ? Icons.check_circle_outline : Icons.block,
                      size: 18,
                      color: active ? colors.success : colors.warning,
                    ),
                    label: Text(active ? 'Aktif' : 'Pasif'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
