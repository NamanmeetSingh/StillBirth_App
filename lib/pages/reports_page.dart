import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../rules.dart';
import '../theme.dart';
import '../widgets.dart';

/// Counts across this doctor's patients, worked out on the device.
class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final today = DateTime.now();

    final levels = {for (final level in Level.values) level: 0};
    final factors = <String, int>{};
    final stages = {
      'Under 14 weeks': 0,
      '14 to 27 weeks': 0,
      '28 to 36 weeks': 0,
      '37 weeks or more': 0,
    };

    for (final p in state.patients) {
      final a = state.assessmentFor(p);
      levels[a.level] = levels[a.level]! + 1;
      if (a.level == Level.delivered) continue;
      for (final f in a.factors) {
        factors[f] = (factors[f] ?? 0) + 1;
      }
      final weeks = p.gestationalDays(today) ~/ 7;
      final stage = stages.keys.elementAt(weeks < 14
          ? 0
          : weeks < 28
              ? 1
              : weeks < 37
                  ? 2
                  : 3);
      stages[stage] = stages[stage]! + 1;
    }

    final common = factors.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = state.patients.length;
    final active = total - levels[Level.delivered]!;
    final open = state.appointments.where((a) => !a.done);
    final overdue =
        open.where((a) => a.startsAt.isBefore(dateOnly(today))).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      body: PageBody(
        maxWidth: 720,
        children: [
          if (total == 0)
            const EmptyState(
                icon: Icons.insert_chart_outlined,
                message: 'Reports appear once you have patients')
          else ...[
            _Chart('Patients by status', total, [
              ('Assess now', levels[Level.urgent]!),
              ('With risk factors', levels[Level.factors]!),
              ('No listed factors', levels[Level.clear]!),
              ('Delivered', levels[Level.delivered]!),
            ]),
            _Chart('Most common risk factors', active, [
              for (final e in common.take(6)) (e.key, e.value),
            ]),
            _Chart('Stage of pregnancy', active, [
              for (final e in stages.entries) (e.key, e.value),
            ]),
            _Chart('Appointments', state.appointments.length, [
              ('Upcoming', open.length - overdue),
              ('Overdue', overdue),
              ('Done', state.appointments.length - open.length),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Labelled bars, each a share of [total].
class _Chart extends StatelessWidget {
  const _Chart(this.title, this.total, this.rows);

  final String title;
  final int total;
  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              spacing: 14,
              children: [
                if (rows.isEmpty) const Text('Nothing to count yet'),
                for (final (label, count) in rows)
                  Semantics(
                    label: '$label: $count of $total',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(label)),
                            Text('$count'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: total == 0 ? 0 : count / total,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
