import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/navigation/app_destinations.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/machine.dart';
import '../providers/machine_providers.dart';
import 'machine_status_chip.dart';

/// Screen 11 — Machine Detail with links to the machine's related records.
class MachineDetailScreen extends ConsumerWidget {
  const MachineDetailScreen({super.key, required this.machineId});

  final String machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = withLocalCopy(
      ref.watch(machineDetailProvider(machineId)),
      ref.watch(localMachineProvider(machineId)),
    );
    return machine.when(
      loading: () => const LoadingView(message: 'Makine yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(machineDetailProvider(machineId)),
        onBack: () => context.go('/machines'),
      ),
      data: (m) => m == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Makine bulunamadı veya erişilebilir değil.',
              actionLabel: 'Makine listesine dön',
              onAction: () => context.go('/machines'),
            )
          : _Content(machine: m),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.machine});
  final Machine machine;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  bool _busy = false;

  Future<void> _toggleActive() async {
    final m = widget.machine;
    final deactivate = m.isActive;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          deactivate
              ? 'Makine devre dışı bırakılsın mı?'
              : 'Makine yeniden etkinleştirilsin mi?',
        ),
        content: Text(
          deactivate
              ? '"${m.name}" devre dışı bırakılacak. Makine silinmez; arıza, iş emri ve bakım geçmişi korunur. Daha sonra yeniden etkinleştirebilirsiniz.'
              : '"${m.name}" yeniden "Çalışıyor" durumuna alınacak.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(deactivate ? 'Devre dışı bırak' : 'Etkinleştir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(machineRepositoryProvider)
          .setStatus(
            m.id,
            deactivate ? MachineStatus.inactive : MachineStatus.operational,
          );
      invalidateMachineData(ref, machineId: m.id);
      if (mounted) {
        showSuccessSnackBar(
          context,
          deactivate
              ? 'Makine devre dışı bırakıldı.'
              : 'Makine yeniden etkinleştirildi.',
        );
      }
    } on AppException catch (e) {
      if (mounted) showErrorSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.machine;
    final theme = Theme.of(context);
    final catalogAsync = ref.watch(referenceCatalogProvider);
    final catalog = catalogAsync.value;
    final session = ref.watch(sessionProvider);
    final user = session is SessionReady ? session.user : null;
    final role = user?.roleId ?? '';
    final canManage = user?.isStaff ?? false;

    final line = catalog?.line(m.productionLineId);
    final factory = catalog?.factory(line?.factoryId);
    final category = catalog?.category(m.categoryId);
    String refText(String? v, bool loaded) =>
        v ?? (loaded ? 'Kayıt bulunamadı' : 'Alınamadı');
    final loaded = catalog != null;

    final links =
        <({IconData icon, String label, String route})>[
              (
                icon: Icons.report_problem_outlined,
                label: 'Arıza bildirimleri',
                route: '/faults?machineId=${m.id}',
              ),
              (
                icon: Icons.assignment_outlined,
                label: 'İş emirleri',
                route: '/work-orders?machineId=${m.id}',
              ),
              (
                icon: Icons.event_repeat_outlined,
                label: 'Bakım planları',
                route: '/maintenance-plans?machineId=${m.id}',
              ),
              (
                icon: Icons.history,
                label: 'Bakım geçmişi',
                route: '/maintenance-plans/records?machineId=${m.id}',
              ),
            ]
            .where(
              (l) => AppDestinations.canAccess(role, Uri.parse(l.route).path),
            )
            .toList();

    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(label, style: theme.textTheme.bodySmall),
                ),
                Expanded(child: Text(value)),
              ],
            ),
          );

    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/machines'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Makine listesi'),
          ),
        ),
        Text(m.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: Spacing.xs),
        Wrap(
          spacing: Spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Kod: ${m.code}', style: theme.textTheme.titleMedium),
            MachineStatusChip(m.status),
          ],
        ),
        const SizedBox(height: Spacing.md),
        if (catalogAsync.hasError)
          const Padding(
            padding: EdgeInsets.only(bottom: Spacing.sm),
            child: WarningBanner('Fabrika, hat ve kategori adları alınamadı.'),
          ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                row('Fabrika', refText(factory?.name, loaded)),
                row('Üretim hattı', refText(line?.name, loaded)),
                row('Kategori', refText(category?.name, loaded)),
                row('Üretici', m.manufacturer),
                row('Model', m.model),
                row('Seri numarası', m.serialNumber),
                row(
                  'Devreye alma',
                  m.commissionedAt == null
                      ? null
                      : formatDate(m.commissionedAt!),
                ),
                row('Notlar', m.notes),
              ],
            ),
          ),
        ),
        if (m.isActive && AppDestinations.canAccess(role, '/faults/new')) ...[
          const SizedBox(height: Spacing.md),
          OutlinedButton.icon(
            onPressed: () => context.go('/faults/new?machineId=${m.id}'),
            icon: const Icon(Icons.report_problem_outlined),
            label: const Text('Arıza bildir'),
          ),
        ],
        if (canManage) ...[
          const SizedBox(height: Spacing.md),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () => context.go('/machines/${m.id}/edit'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Düzenle'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _toggleActive,
                icon: Icon(m.isActive ? Icons.block : Icons.restart_alt),
                label: Text(
                  m.isActive ? 'Devre dışı bırak' : 'Yeniden etkinleştir',
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: Spacing.lg),
        Text('İlgili kayıtlar', style: theme.textTheme.titleMedium),
        const SizedBox(height: Spacing.xs),
        if (links.isEmpty)
          const Text('Bu rol için ilgili kayıt bağlantısı yok.')
        else
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final l in links)
                  ListTile(
                    leading: Icon(l.icon),
                    title: Text(l.label),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(l.route),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
