import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/machine_repository.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';
import '../providers/machine_providers.dart';
import 'machine_status_chip.dart';

/// Screen 10 — Machine List: search, line/status filters, paged list.
class MachineListScreen extends ConsumerStatefulWidget {
  const MachineListScreen({super.key});

  @override
  ConsumerState<MachineListScreen> createState() => _MachineListScreenState();
}

class _MachineListScreenState extends ConsumerState<MachineListScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(machineListProvider).filters.search;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  MachineListController get _controller =>
      ref.read(machineListProvider.notifier);

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      final f = ref.read(machineListProvider).filters;
      if (f.search != text.trim()) {
        _controller.setFilters(f.copyWith(search: text.trim()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(machineListProvider);
    final catalog = ref.watch(referenceCatalogProvider);
    final session = ref.watch(sessionProvider);
    final canManage = session is SessionReady && session.user.isStaff;
    final theme = Theme.of(context);

    final lines = catalog.value?.lines ?? const <ReferenceItem>[];

    Widget body;
    if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Makineler yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = state.filters.isEmpty
          ? EmptyView(
              icon: Icons.precision_manufacturing_outlined,
              message: 'Henüz makine kaydı yok.',
              actionLabel: canManage ? 'Makine ekle' : null,
              onAction: canManage ? () => context.go('/machines/new') : null,
            )
          : EmptyView(
              icon: Icons.search_off,
              message: 'Filtreye uygun makine bulunamadı.',
              actionLabel: 'Filtreleri temizle',
              onAction: () {
                _search.clear();
                _controller.setFilters(const MachineFilters());
              },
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
          itemCount: state.items.length + 1,
          itemBuilder: (context, i) {
            if (i == state.items.length) return _footer(state);
            final m = state.items[i];
            return _MachineTile(
              machine: m,
              catalog: catalog.value,
              onTap: () => context.go('/machines/${m.id}'),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/machines/new'),
              icon: const Icon(Icons.add),
              label: const Text('Makine ekle'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              Spacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Ara (kod veya ad başlangıcı)',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Aramayı temizle',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _search.clear();
                              _controller.setFilters(
                                state.filters.copyWith(search: ''),
                              );
                              setState(() {});
                            },
                          ),
                  ),
                  onChanged: (t) {
                    setState(() {});
                    _onSearchChanged(t);
                  },
                ),
                const SizedBox(height: Spacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue:
                            lines.any((l) => l.id == state.filters.lineId)
                            ? state.filters.lineId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Üretim hattı',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Tümü'),
                          ),
                          for (final l in lines)
                            DropdownMenuItem(
                              value: l.id,
                              child: Text(
                                l.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => _controller.setFilters(
                          state.filters.copyWith(lineId: v),
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<MachineStatus?>(
                        isExpanded: true,
                        initialValue: state.filters.status,
                        decoration: const InputDecoration(labelText: 'Durum'),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Tümü'),
                          ),
                          for (final s in MachineStatus.values)
                            DropdownMenuItem(value: s, child: Text(s.label)),
                        ],
                        onChanged: (v) => _controller.setFilters(
                          state.filters.copyWith(status: v),
                        ),
                      ),
                    ),
                  ],
                ),
                if (catalog.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: Spacing.sm),
                    child: Row(
                      children: [
                        const Expanded(
                          child: WarningBanner(
                            'Hat ve kategori adları alınamadı; filtre kullanılamıyor.',
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(referenceCatalogProvider),
                          child: const Text('Tekrar dene'),
                        ),
                      ],
                    ),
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
      // Keep theme usage explicit for contrast on the transparent scaffold.
      extendBody: theme.useMaterial3,
    );
  }

  Widget _footer(MachineListState state) {
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: Column(
          children: [
            ErrorBanner(state.loadMoreError!.message),
            TextButton(
              onPressed: _controller.loadMore,
              child: const Text('Tekrar dene'),
            ),
          ],
        ),
      );
    }
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(Spacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: OutlinedButton(
          onPressed: _controller.loadMore,
          child: const Text('Daha fazla yükle'),
        ),
      );
    }
    if (state.truncated) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: Spacing.md),
        child: WarningBanner(
          'Sonuçlar sınırlandı. Tüm eşleşmeleri görmek için aramayı daraltın.',
        ),
      );
    }
    return const SizedBox(height: Spacing.sm);
  }
}

class _MachineTile extends StatelessWidget {
  const _MachineTile({
    required this.machine,
    required this.catalog,
    required this.onTap,
  });

  final Machine machine;
  final ReferenceCatalog? catalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final location = catalog?.lineLocation(machine.productionLineId);
    final category = catalog?.category(machine.categoryId)?.name;
    final details = [machine.code, ?location, ?category].join(' • ');
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: ListTile(
        onTap: onTap,
        title: Text(machine.name),
        subtitle: Text(details),
        trailing: MachineStatusChip(machine.status),
        isThreeLine: false,
      ),
    );
  }
}
