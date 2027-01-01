// P-16.2 – Kayıt türü, kart ve rozet
import 'package:flutter/material.dart';

import '../constants/spacing.dart';

/// Visual identity of each kind of record, the same on lists, details, the
/// dashboard, reports and links. The colors only tint the icon box and stay
/// clear of the status red/orange/green; the label always names the type too.
enum RecordType {
  machine(
    'Makine',
    Icons.precision_manufacturing_outlined,
    Color(0xFF0B5563),
    Color(0xFFDCF0F3),
  ),
  fault(
    'Arıza',
    Icons.report_problem_outlined,
    Color(0xFF8A3324),
    Color(0xFFFAE5DF),
  ),
  workOrder(
    'İş emri',
    Icons.assignment_outlined,
    Color(0xFF4A3C9A),
    Color(0xFFEBE8FB),
  ),
  maintenancePlan(
    'Bakım planı',
    Icons.event_repeat_outlined,
    Color(0xFF7E2A5A),
    Color(0xFFF8E6F0),
  ),
  maintenanceRecord(
    'Bakım kaydı',
    Icons.build_circle_outlined,
    Color(0xFF7E2A5A),
    Color(0xFFF8E6F0),
  ),
  sparePart(
    'Yedek parça',
    Icons.inventory_2_outlined,
    Color(0xFF5C4A1F),
    Color(0xFFF2ECDC),
  ),
  location(
    'Konum',
    Icons.factory_outlined,
    Color(0xFF44505C),
    Color(0xFFE8ECF0),
  );

  const RecordType(this.label, this.icon, this.color, this.container);

  final String label;
  final IconData icon;

  /// Icon color; readable on [container] and on white.
  final Color color;
  final Color container;
}

/// Tinted icon box that identifies a record's type. Decorative: the type is
/// also written next to it.
class RecordTypeIcon extends StatelessWidget {
  const RecordTypeIcon(this.type, {super.key, this.size = 40, this.icon});

  final RecordType type;
  final double size;

  /// Replaces the type's icon, for a special case of the same type.
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: type.container,
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Icon(icon ?? type.icon, size: size * 0.55, color: type.color),
    ),
  );
}

/// Opening of a detail page: what kind of record this is, then its title.
class RecordHeader extends StatelessWidget {
  const RecordHeader({super.key, required this.type, required this.title});

  final RecordType type;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RecordTypeIcon(type, size: 48),
        const SizedBox(width: Spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                type.label,
                style: theme.textTheme.labelLarge?.copyWith(color: type.color),
              ),
              Text(title, style: theme.textTheme.headlineSmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Row that opens a related record or list of another type.
class RecordLinkTile extends StatelessWidget {
  const RecordLinkTile({
    super.key,
    required this.type,
    required this.label,
    required this.onTap,
  });

  final RecordType type;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: RecordTypeIcon(type, size: 36),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
