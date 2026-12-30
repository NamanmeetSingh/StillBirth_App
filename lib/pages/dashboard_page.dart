import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../rules.dart';
import '../theme.dart';
import '../widgets.dart';
import 'appointments_page.dart';
import 'forms.dart';
import 'patient_page.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage(
      {super.key, required this.onShowPatients, required this.onShowSchedule});

  final void Function(Level? filter) onShowPatients;
  final VoidCallback onShowSchedule;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final now = DateTime.now();
    final today = dateOnly(now);

    final urgent = <(Patient, Assessment)>[];
    var active = 0;
    var withFactors = 0;
    for (final p in state.patients) {
      final a = state.assessmentFor(p);
      if (a.level == Level.delivered) continue;
      active++;
      if (a.level == Level.urgent) urgent.add((p, a));
      if (a.level == Level.factors) withFactors++;
    }

    final open = state.appointments.where((a) => !a.done).toList();
    final overdue = open.where((a) => a.startsAt.isBefore(today)).toList();
    final upcoming = open.where((a) => !a.startsAt.isBefore(today)).toList();
    final thisWeek =
        upcoming.where((a) => daysBetween(today, a.startsAt) < 7).length;

    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Antenatal Watch'),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-patient',
        onPressed: () => openForm(context, const PatientForm()),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add patient'),
      ),
      body: PageBody(
        children: [
          Text('$greeting,',
              style: theme.textTheme.titleMedium?.copyWith(color: muted)),
          Text(state.doctorName,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          Text(
            [
              if (state.specialty.isNotEmpty) state.specialty,
              formatDate(now),
            ].join(' · '),
            style: TextStyle(color: muted),
          ),
          if (state.isDemo) ...[
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                leading: Icon(Icons.science_outlined),
                title: Text('Demo with made-up patients'),
                subtitle: Text('Changes are lost when you leave.'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (state.patients.isEmpty)
            EmptyState(
              icon: Icons.people_outline,
              message: 'No patients yet. Add one, or load made-up patients '
                  'to look around.',
              actions: [
                OutlinedButton.icon(
                  onPressed: () =>
                      tryChange(context, state.loadSampleData),
                  icon: const Icon(Icons.dataset_outlined),
                  label: const Text('Load sample data'),
                ),
              ],
            )
          else ...[
            _Stats([
              _Stat('Pregnancies', active, Icons.pregnant_woman, Level.clear,
                  () => onShowPatients(null)),
              _Stat('Assess now', urgent.length, Icons.warning_amber_rounded,
                  Level.urgent, () => onShowPatients(Level.urgent)),
              _Stat('With risk factors', withFactors, Icons.fact_check_outlined,
                  Level.factors, () => onShowPatients(Level.factors)),
              _Stat('Booked this week', thisWeek, Icons.event_outlined,
                  Level.delivered, onShowSchedule),
            ]),
            const SectionTitle('Needs attention'),
            if (urgent.isEmpty && overdue.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('No warning signs or overdue appointments'),
                ),
              ),
            for (final (patient, assessment) in urgent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _UrgentCard(patient, assessment),
              ),
            for (final appointment in overdue)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppointmentTile(appointment),
              ),
            SectionTitle('Coming up',
                action: TextButton(
                    onPressed: onShowSchedule, child: const Text('See all'))),
            if (upcoming.isEmpty)
              const Card(
                child: ListTile(title: Text('Nothing booked')),
              ),
            for (final appointment in upcoming.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppointmentTile(appointment),
              ),
          ],
          const SizedBox(height: 16),
          Text(disclaimer,
              style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );
  }
}

class _Stat {
  const _Stat(this.label, this.value, this.icon, this.level, this.onTap);

  final String label;
  final int value;
  final IconData icon;
  final Level level;
  final VoidCallback onTap;
}

/// Two tiles a row on phones, four on wide screens; a row shares one height.
class _Stats extends StatelessWidget {
  const _Stats(this.stats);

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 700 ? 4 : 2;
      return Column(
        children: [
          for (var i = 0; i < stats.length; i += columns)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    for (final stat in stats.skip(i).take(columns))
                      Expanded(child: _tile(context, stat)),
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _tile(BuildContext context, _Stat stat) {
    final theme = Theme.of(context);
    final (background, foreground) = levelColors(context, stat.level);
    return Card(
      child: InkWell(
        onTap: stat.onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(stat.icon, size: 22, color: foreground),
              ),
              const SizedBox(height: 12),
              Text('${stat.value}',
                  style: theme.textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              Text(stat.label,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _UrgentCard extends StatelessWidget {
  const _UrgentCard(this.patient, this.assessment);

  final Patient patient;
  final Assessment assessment;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = levelColors(context, Level.urgent);
    return Card(
      color: background,
      child: ListTile(
        textColor: foreground,
        iconColor: foreground,
        leading: const Icon(Icons.warning_amber_rounded),
        title: Text(
            '${patient.name} · '
            '${formatGestation(patient.gestationalDays(DateTime.now()))}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(assessment.urgent.join(', ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openPatient(context, patient.id),
      ),
    );
  }
}
