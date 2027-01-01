// P-16.3 – Detay ve form bileşenleri
import 'package:flutter/material.dart';

import '../constants/spacing.dart';

/// Compact list filter: a button showing "label: selection" that opens the
/// options in a bottom sheet.
class FilterMenu<T> extends StatelessWidget {
  const FilterMenu({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;

  /// Selectable values with their Turkish names, in display order.
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = options.where((o) => o.$1 == value).firstOrNull;
    final active = selected != null && selected != options.first;
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: active
            ? scheme.primaryContainer
            : scheme.surfaceContainerLow,
        padding: const EdgeInsets.only(left: Spacing.md, right: Spacing.sm),
      ),
      onPressed: () => _open(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              '$label: ${selected?.$2 ?? options.first.$2}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    // A record, so that choosing a null value differs from dismissing.
    final choice = await showModalBottomSheet<(T,)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: Spacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final o in options)
              ListTile(
                title: Text(o.$2),
                selected: o.$1 == value,
                trailing: o.$1 == value ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop((o.$1,)),
              ),
          ],
        ),
      ),
    );
    if (choice != null) onChanged(choice.$1);
  }
}
