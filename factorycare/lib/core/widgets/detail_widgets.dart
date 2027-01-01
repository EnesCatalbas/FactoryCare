// P-16.3 – Detay ve form bileşenleri
import 'package:flutter/material.dart';

import '../constants/spacing.dart';
import 'feedback_widgets.dart';

/// Scrollable content with the screen's main action fixed below it, within
/// thumb reach. Because the action can be pressed while a problem is scrolled
/// out of view, a new field error or [ErrorBanner] is scrolled into view.
class ActionBarLayout extends StatefulWidget {
  const ActionBarLayout({super.key, required this.children, this.action});

  final List<Widget> children;
  final Widget? action;

  @override
  State<ActionBarLayout> createState() => _ActionBarLayoutState();
}

class _ActionBarLayoutState extends State<ActionBarLayout> {
  final _content = GlobalKey();

  /// The problem last scrolled to, so that rebuilds do not move the list.
  String? _shown;

  @override
  void didUpdateWidget(ActionBarLayout old) {
    super.didUpdateWidget(old);
    _revealProblem();
  }

  void _revealProblem({bool again = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Element? found;
      String? message;
      void visit(Element element) {
        if (found != null) return;
        final widget = element.widget;
        if (widget is ErrorBanner) {
          message = widget.message;
        } else if (widget is InputDecorator) {
          message = widget.decoration.errorText;
        }
        if (message != null) {
          found = element;
        } else {
          element.visitChildren(visit);
        }
      }

      _content.currentContext?.visitChildElements(visit);
      if (found != null && (again || message != _shown)) {
        Scrollable.ensureVisible(
          found!,
          alignment: 0.1,
          duration: const Duration(milliseconds: 200),
        );
      }
      _shown = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              key: _content,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
          ),
        ),
        if (widget.action != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: Spacing.maxContentWidth,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    // Pressing again scrolls back to a problem still there.
                    child: Listener(
                      onPointerUp: (_) => _revealProblem(again: true),
                      child: widget.action,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Heading above a group of related form fields.
class FormSection extends StatelessWidget {
  const FormSection(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.md),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

/// Where a record is in its lifecycle: one bar per stage and the next stage in
/// words. The current stage itself is named by the status badge.
class StatusSteps extends StatelessWidget {
  const StatusSteps({super.key, required this.stages, required this.current});

  final List<String> stages;

  /// Index of the current stage in [stages].
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = current >= stages.length - 1;
    final caption =
        'Aşama ${current + 1}/${stages.length}'
        '${last ? '' : ' • Sırada: ${stages[current + 1]}'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StageBar(count: stages.length, current: current),
        const SizedBox(height: Spacing.xs),
        Text(caption, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// One bar per lifecycle stage, filled up to [current]. Decorative: the stage
/// is always named beside it.
class StageBar extends StatelessWidget {
  const StageBar({super.key, required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: Spacing.xs),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= current ? scheme.primary : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dot and rail that turn a list of cards into a history timeline.
class TimelineEntry extends StatelessWidget {
  const TimelineEntry({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned(
          left: 5,
          top: 0,
          bottom: 0,
          child: Container(width: 2, color: scheme.outlineVariant),
        ),
        Positioned(
          left: 0,
          top: 20,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 24),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ],
    );
  }
}
