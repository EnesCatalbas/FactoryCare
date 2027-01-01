// P-16.2 – Kayıt türü, kart ve rozet
import 'package:flutter/material.dart';

import '../constants/spacing.dart';
import 'record_type.dart';

/// One detail line of a [RecordCard]; the icon says what the text is about.
class RecordLine {
  const RecordLine(this.text, {this.icon});
  final String text;
  final IconData? icon;
}

/// List row shared by all record lists. [type] gives it the icon box and the
/// type name; each list then chooses the lines, badges and [progress] that
/// matter for its own records.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.title,
    required this.onTap,
    this.type,
    this.caption,
    this.status,
    this.lines = const [],
    this.progress,
    this.badges = const [],
    this.leading,
  });

  final String title;
  final VoidCallback onTap;

  /// Null only for rows that are not operational records (users).
  final RecordType? type;

  /// Follows the type name above the title, e.g. a code or a time.
  final String? caption;

  /// Badge beside the caption, for records whose current state comes first.
  final Widget? status;
  final List<RecordLine> lines;
  final Widget? progress;
  final List<Widget> badges;

  /// Shown instead of the type icon (users: initials).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final type = this.type;
    final leading =
        this.leading ?? (type == null ? null : RecordTypeIcon(type));
    final overline = [?type?.label, ?caption].join(' • ');
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (leading != null) ...[
                leading,
                const SizedBox(width: Spacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (overline.isNotEmpty || status != null) ...[
                      // Wraps the badge below the caption when both do not fit.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Spacing.sm,
                        runSpacing: Spacing.xs,
                        children: [
                          Text(
                            overline,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                          ?status,
                        ],
                      ),
                      const SizedBox(height: Spacing.xs),
                    ],
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    for (final line in lines) ...[
                      const SizedBox(height: Spacing.xs),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (line.icon != null) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(line.icon, size: 16, color: muted),
                            ),
                            const SizedBox(width: Spacing.xs),
                          ],
                          Expanded(
                            child: Text(
                              line.text,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (progress != null) ...[
                      const SizedBox(height: Spacing.sm),
                      progress!,
                    ],
                    if (badges.isNotEmpty) ...[
                      const SizedBox(height: Spacing.sm),
                      Wrap(
                        spacing: Spacing.sm,
                        runSpacing: Spacing.xs,
                        children: badges,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
