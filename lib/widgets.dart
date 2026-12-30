import 'package:flutter/material.dart';

import 'data.dart';
import 'models.dart';
import 'rules.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "Today", "Tomorrow", "Yesterday" or the date.
String formatDay(DateTime d) => switch (daysBetween(DateTime.now(), d)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => formatDate(d),
    };

/// 228 days is "32w 4d".
String formatGestation(int days) =>
    days < 0 ? 'Check due date' : '${days ~/ 7}w ${days % 7}d';

const disclaimer = 'Research prototype with draft rules that no clinician has '
    'signed off. Not for clinical decisions.';

/// Runs a save and reports a failure in a snack bar. True if it worked.
Future<bool> tryChange(
    BuildContext context, Future<void> Function() change) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await change();
    return true;
  } on DataError catch (e) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}

Future<bool> confirm(BuildContext context,
    {required String title,
    required String message,
    required String action}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// A scrolling page body that stays readable on a wide window.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 960});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        // The bottom space lets the last item scroll clear of a floating button.
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.message, this.actions = const []});

  final IconData icon;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 48, color: colors.outline),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: actions),
          ],
        ],
      ),
    );
  }
}

/// Background and text colour for each level, in both themes.
(Color, Color) levelColors(BuildContext context, Level level) {
  final colors = Theme.of(context).colorScheme;
  final dark = colors.brightness == Brightness.dark;
  return switch (level) {
    Level.urgent => (colors.errorContainer, colors.onErrorContainer),
    Level.factors => dark
        ? (const Color(0xFF4A3800), const Color(0xFFFFDF96))
        : (const Color(0xFFFFE9B0), const Color(0xFF573E00)),
    Level.clear => (colors.secondaryContainer, colors.onSecondaryContainer),
    Level.delivered => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
  };
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.level, this.icon});

  final String text;
  final Level level;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = levelColors(context, level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(text,
                style: TextStyle(
                    color: foreground,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.radius = 22});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.onPrimaryContainer,
      child: ExcludeSemantics(
        child: Text(initials,
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
