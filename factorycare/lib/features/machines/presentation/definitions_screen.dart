// P-6.9 – Tanımlar
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/reference_item.dart';
import '../providers/machine_providers.dart';
import 'reference_dialog.dart';

enum _Action { edit, toggle, delete }

/// Screen 24 — definitions (Admin/Manager): factories, departments, lines,
/// categories and warehouses. Only an Admin deletes one, once it is inactive
/// and unused; the Rules and the repository enforce this.
class DefinitionsScreen extends ConsumerStatefulWidget {
  const DefinitionsScreen({super.key});

  @override
  ConsumerState<DefinitionsScreen> createState() => _DefinitionsScreenState();
}

class _DefinitionsScreenState extends ConsumerState<DefinitionsScreen> {
  ReferenceKind _kind = ReferenceKind.factory;
  bool _busy = false;

  static String _tabLabel(ReferenceKind kind) => switch (kind) {
    ReferenceKind.factory => 'Fabrikalar',
    ReferenceKind.department => 'Bölümler',
    ReferenceKind.productionLine => 'Üretim hatları',
    ReferenceKind.machineCategory => 'Kategoriler',
    ReferenceKind.warehouse => 'Depolar',
  };

  void _reload(ReferenceKind kind) {
    ref.invalidate(referenceListProvider(kind));
    ref.invalidate(referenceCatalogProvider);
  }

  Future<void> _edit([ReferenceItem? item]) async {
    final kind = _kind;
    final saved = await showReferenceDialog(context, kind, item: item);
    if (saved == null || !mounted) return;
    _reload(kind);
    showSuccessSnackBar(
      context,
      item == null ? '${kind.label} eklendi.' : 'Değişiklikler kaydedildi.',
    );
  }

  /// Asks first, then runs [action]; the list is reloaded in every case, so a
  /// refused change shows the current server state.
  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() action,
    required String successMessage,
    bool destructive = false,
  }) async {
    final kind = _kind;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || _busy) return;
    setState(() => _busy = true);
    await runWithFeedback(context, action, successMessage: successMessage);
    if (!mounted) return;
    setState(() => _busy = false);
    _reload(kind);
  }

  Future<void> _run(_Action action, ReferenceItem item) {
    final repo = ref.read(referenceRepositoryProvider);
    switch (action) {
      case _Action.edit:
        return _edit(item);
      case _Action.toggle when item.isActive:
        return _confirmAndRun(
          title: 'Kayıt devre dışı bırakılsın mı?',
          message:
              '"${item.name}" yeni kayıtlarda seçilemez. Onu kullanan mevcut '
              'kayıtlar değişmez.',
          confirmLabel: 'Devre dışı bırak',
          action: () => repo.setActive(item, false),
          successMessage: 'Kayıt devre dışı bırakıldı.',
        );
      case _Action.toggle:
        return _confirmAndRun(
          title: 'Kayıt etkinleştirilsin mi?',
          message: '"${item.name}" yeniden seçilebilir olacak.',
          confirmLabel: 'Etkinleştir',
          action: () => repo.setActive(item, true),
          successMessage: 'Kayıt etkinleştirildi.',
        );
      case _Action.delete:
        return _confirmAndRun(
          title: 'Kayıt kalıcı olarak silinsin mi?',
          message:
              '"${item.name}" silinecek. Bu işlem geri alınamaz. Kullanılan '
              'kayıtlar silinmez.',
          confirmLabel: 'Sil',
          action: () => repo.delete(item),
          successMessage: 'Kayıt silindi.',
          destructive: true,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final AppUser? user = session is SessionReady ? session.user : null;
    if (user == null || !user.isStaff) {
      return AccessDeniedView(onBack: () => context.go('/dashboard'));
    }
    final isAdmin = user.roleId == RoleIds.admin;
    final list = ref.watch(referenceListProvider(_kind));
    final catalog = ref.watch(referenceCatalogProvider).value;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _edit,
        icon: const Icon(Icons.add),
        label: Text('Yeni ${_kind.label.toLowerCase()}'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              Spacing.sm,
            ),
            child: Row(
              children: [
                for (final kind in ReferenceKind.values)
                  Padding(
                    padding: const EdgeInsets.only(right: Spacing.sm),
                    child: ChoiceChip(
                      label: Text(_tabLabel(kind)),
                      selected: kind == _kind,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _kind = kind),
                    ),
                  ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: AsyncValueView<List<ReferenceItem>>(
              value: list,
              isEmpty: (items) => items.isEmpty,
              emptyMessage: 'Bu türde henüz kayıt yok.',
              onRetry: () => _reload(_kind),
              onBack: () => context.go('/dashboard'),
              builder: (items) => RefreshIndicator(
                onRefresh: () async {
                  _reload(_kind);
                  try {
                    await ref.read(referenceListProvider(_kind).future);
                  } catch (_) {
                    // Shown by the list itself.
                  }
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    0,
                    Spacing.md,
                    Spacing.xl * 3,
                  ),
                  children: [
                    if (isAdmin)
                      const Padding(
                        padding: EdgeInsets.only(bottom: Spacing.sm),
                        child: Text(
                          'Yalnızca devre dışı ve hiç kullanılmayan kayıtlar '
                          'silinebilir.',
                        ),
                      ),
                    for (final item in items)
                      _DefinitionTile(
                        item: item,
                        parents: [
                          ?catalog?.factory(item.factoryId)?.name,
                          ?catalog?.department(item.departmentId)?.name,
                          ?item.location,
                        ],
                        canDelete: isAdmin && !item.isActive,
                        onAction: _busy ? null : (a) => _run(a, item),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DefinitionTile extends StatelessWidget {
  const _DefinitionTile({
    required this.item,
    required this.parents,
    required this.canDelete,
    required this.onAction,
  });

  final ReferenceItem item;
  final List<String> parents;
  final bool canDelete;
  final ValueChanged<_Action>? onAction;

  @override
  Widget build(BuildContext context) {
    final active = item.isActive;
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: Spacing.md),
        title: Text(item.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text([item.code, ...parents].join(' • ')),
            const SizedBox(height: Spacing.xs),
            StatusBadge(
              icon: active ? Icons.check_circle_outline : Icons.block,
              label: active ? 'Aktif' : 'Devre dışı',
              color: active ? StatusColors.of(context).success : null,
            ),
          ],
        ),
        trailing: PopupMenuButton<_Action>(
          tooltip: '${item.name} işlemleri',
          enabled: onAction != null,
          onSelected: (a) => onAction?.call(a),
          itemBuilder: (_) => [
            const PopupMenuItem(value: _Action.edit, child: Text('Düzenle')),
            PopupMenuItem(
              value: _Action.toggle,
              child: Text(active ? 'Devre dışı bırak' : 'Etkinleştir'),
            ),
            if (canDelete)
              const PopupMenuItem(value: _Action.delete, child: Text('Sil')),
          ],
        ),
      ),
    );
  }
}
