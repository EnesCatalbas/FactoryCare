// P-11.6 – Roller ve izinler
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../data/user_admin_validation.dart';
import '../models/user_admin.dart';
import '../providers/user_admin_providers.dart';

/// Screen 9 — Role & Permission catalogue (Admin only). Exactly four fixed
/// roles; only descriptions are editable. Definitions never grant access:
/// `users.roleId` and the Firestore Rules decide.
class RolesScreen extends ConsumerStatefulWidget {
  const RolesScreen({super.key});

  @override
  ConsumerState<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends ConsumerState<RolesScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _seed() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final n = await ref
          .read(userAdminRepositoryProvider)
          .seedMissingDefinitions();
      ref.invalidate(roleDefinitionsProvider);
      ref.invalidate(permissionDefinitionsProvider);
      if (mounted) {
        showSuccessSnackBar(
          context,
          n == 0 ? 'Eksik tanım yok.' : '$n tanım oluşturuldu.',
        );
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editDescription({
    required String title,
    required String initial,
    required Future<void> Function(String) save,
    required VoidCallback onSaved,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _DescriptionDialog(title: title, initial: initial, save: save),
    );
    if (saved == true) onSaved();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminProvider)) {
      return AccessDeniedView(onBack: () => context.go('/dashboard'));
    }
    final roles = ref.watch(roleDefinitionsProvider);
    final perms = ref.watch(permissionDefinitionsProvider);
    final repo = ref.read(userAdminRepositoryProvider);

    return roles.when(
      loading: () => const LoadingView(message: 'Roller yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () {
          ref.invalidate(roleDefinitionsProvider);
          ref.invalidate(permissionDefinitionsProvider);
        },
        onBack: () => context.go('/dashboard'),
      ),
      data: (stored) {
        final byId = {for (final r in stored) r.id: r};
        final missingRoles = [
          for (final id in RoleIds.all)
            if (!byId.containsKey(id)) id,
        ];
        final storedPerms = perms.value ?? const <PermissionDefinition>[];
        final missingPerms =
            DefinitionCatalog.permissions.length -
            DefinitionCatalog.permissions
                .where((p) => storedPerms.any((s) => s.id == p.id))
                .length;
        final seedNeeded =
            missingRoles.isNotEmpty || (perms.hasValue && missingPerms > 0);
        return ListView(
          padding: const EdgeInsets.all(Spacing.md),
          children: [
            Text(
              'Roller ve izinler',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: Spacing.xs),
            const Text(
              'Sistemde tam olarak dört sabit rol vardır; rol eklenemez veya silinemez. '
              'Bu tanımlar bilgi amaçlıdır: erişimi kullanıcının rolü ve Firestore Rules belirler.',
            ),
            const SizedBox(height: Spacing.md),
            if (_error != null) ...[
              ErrorBanner(_error!),
              const SizedBox(height: Spacing.sm),
            ],
            if (seedNeeded) ...[
              WarningBanner(
                missingRoles.isEmpty
                    ? '$missingPerms izin tanımı eksik.'
                    : 'Eksik rol tanımı: ${missingRoles.map(roleLabel).join(', ')}. '
                          'Eksik tanım hiçbir kullanıcıya ek yetki vermez.',
              ),
              const SizedBox(height: Spacing.sm),
              BusyButton(
                busy: _busy,
                onPressed: _seed,
                label: 'Eksik tanımları oluştur',
              ),
              const SizedBox(height: Spacing.md),
            ],
            for (final id in RoleIds.all)
              Card(
                margin: const EdgeInsets.only(bottom: Spacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              roleLabel(id),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const StatusBadge(
                            icon: Icons.lock_outline,
                            label: 'Sistem rolü',
                          ),
                        ],
                      ),
                      Text(
                        byId[id]?.description ?? 'Tanım henüz oluşturulmadı.',
                      ),
                      if (byId[id] != null) ...[
                        Text('${byId[id]!.permissionIds.length} izin tanımlı'),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _editDescription(
                              title: '${roleLabel(id)} açıklaması',
                              initial: byId[id]!.description,
                              save: (v) => repo.updateRoleDescription(id, v),
                              onSaved: () =>
                                  ref.invalidate(roleDefinitionsProvider),
                            ),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Açıklamayı düzenle'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: Spacing.md),
            Text(
              'İzin kataloğu',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.xs),
            perms.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Row(
                children: [
                  const Expanded(
                    child: WarningBanner('İzin kataloğu alınamadı.'),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(permissionDefinitionsProvider),
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
              data: (list) => list.isEmpty
                  ? const Text('İzin tanımı yok.')
                  : Column(
                      children: [
                        for (final (i, p) in _byResource(list).indexed) ...[
                          if (i == 0 ||
                              _byResource(list)[i - 1].resource != p.resource)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Spacing.sm,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _resourceLabel(p.resource),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ),
                          Card(
                            margin: const EdgeInsets.only(bottom: Spacing.xs),
                            child: ListTile(
                              title: Text(p.name),
                              subtitle: Text(
                                '${p.resource}.${p.action}'
                                '${p.description == null ? '' : '\n${p.description}'}',
                              ),
                              isThreeLine: p.description != null,
                              trailing: IconButton(
                                tooltip: 'Açıklamayı düzenle',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _editDescription(
                                  title: p.name,
                                  initial: p.description ?? '',
                                  save: (v) =>
                                      repo.updatePermissionDescription(p.id, v),
                                  onSaved: () => ref.invalidate(
                                    permissionDefinitionsProvider,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: Spacing.xl),
          ],
        );
      },
    );
  }
}

/// Owns its controller so it is disposed together with the dialog route.
class _DescriptionDialog extends StatefulWidget {
  const _DescriptionDialog({
    required this.title,
    required this.initial,
    required this.save,
  });

  final String title;
  final String initial;
  final Future<void> Function(String) save;

  @override
  State<_DescriptionDialog> createState() => _DescriptionDialogState();
}

class _DescriptionDialogState extends State<_DescriptionDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final err = UserValidators.description(_controller.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save(_controller.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      maxLines: 3,
      decoration: InputDecoration(labelText: 'Açıklama', errorText: _error),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: const Text('Kaydet'),
      ),
    ],
  );
}

/// Keeps the permissions of one module together, in the stored order.
List<PermissionDefinition> _byResource(List<PermissionDefinition> list) {
  final order = <String>{for (final p in list) p.resource}.toList();
  return [for (final r in order) ...list.where((p) => p.resource == r)];
}

String _resourceLabel(String resource) => switch (resource) {
  'machines' => 'Makineler',
  'faults' => 'Arızalar',
  'work_orders' => 'İş emirleri',
  'maintenance' => 'Bakım',
  'inventory' => 'Stok',
  'users' => 'Kullanıcılar',
  'roles' => 'Roller',
  'reports' => 'Raporlar',
  _ => 'Diğer',
};
