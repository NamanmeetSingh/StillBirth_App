import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../rules.dart';
import '../widgets.dart';
import 'appointments_page.dart';
import 'forms.dart';

void openPatient(BuildContext context, String id) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PatientPage(patientId: id)),
    );

class PatientPage extends StatelessWidget {
  const PatientPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final patient = state.patient(patientId);
    if (patient == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
            icon: Icons.person_off_outlined,
            message: 'This patient has been removed'),
      );
    }

    final assessment = state.assessmentFor(patient);
    final visits = state.visitsFor(patient.id);
    final appointments = state.appointmentsFor(patient.id);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final delivered = patient.deliveredOn != null;

    Future<void> delete() async {
      final sure = await confirm(context,
          title: 'Delete ${patient.name}?',
          message: 'Their visits and appointments are deleted too. '
              'This cannot be undone.',
          action: 'Delete');
      if (!sure || !context.mounted) return;
      final navigator = Navigator.of(context);
      if (await tryChange(context, () => state.deletePatient(patient.id))) {
        navigator.pop();
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(patient.name),
        actions: [
          IconButton(
            tooltip: 'Edit patient',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => openForm(context, PatientForm(patient: patient)),
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            onSelected: (action) {
              if (action == 'delete') {
                delete();
              } else {
                tryChange(
                    context,
                    () => state.savePatient(patient
                        .withDelivery(delivered ? null : DateTime.now())));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'delivery',
                  child: Text(
                      delivered ? 'Undo delivered' : 'Mark as delivered')),
              const PopupMenuItem(
                  value: 'delete', child: Text('Delete patient')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openForm(context,
            VisitForm(patient: patient, previous: visits.firstOrNull)),
        icon: const Icon(Icons.add),
        label: const Text('Add visit'),
      ),
      body: PageBody(
        maxWidth: 720,
        children: [
          _Summary(patient),
          const SizedBox(height: 12),
          _AssessmentCard(assessment),
          if (patient.history.isNotEmpty) ...[
            const SectionTitle('History'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in historyLabels.entries)
                  if (patient.history.contains(item.key))
                    Chip(label: Text(item.value)),
              ],
            ),
          ],
          const SectionTitle('Visits'),
          if (visits.isEmpty)
            Card(
              child: ListTile(
                  title: Text('No visits recorded',
                      style: TextStyle(color: muted))),
            ),
          for (final visit in visits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _VisitCard(patient, visit),
            ),
          SectionTitle('Appointments',
              action: TextButton.icon(
                onPressed: () =>
                    openForm(context, AppointmentForm(patientId: patient.id)),
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Schedule'),
              )),
          if (appointments.isEmpty)
            Card(
              child: ListTile(
                  title: Text('Nothing booked',
                      style: TextStyle(color: muted))),
            ),
          for (final appointment in appointments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppointmentTile(appointment, showPatient: false),
            ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.patient);

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget fact(String label, String value) => SizedBox(
          width: 130,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(patient.name, radius: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(patient.name, style: theme.textTheme.titleLarge),
                      Text(patient.code),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                if (patient.deliveredOn == null)
                  fact('Gestation today',
                      formatGestation(patient.gestationalDays(DateTime.now())))
                else
                  fact('Delivered', formatDate(patient.deliveredOn!)),
                fact('Due date', formatDate(patient.dueDate)),
                fact('Age', '${patient.age} years'),
                fact('BMI at booking', patient.bmi.toStringAsFixed(1)),
                fact('Previous births', '${patient.previousBirths}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssessmentCard extends StatelessWidget {
  const _AssessmentCard(this.assessment);

  final Assessment assessment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground) = levelColors(context, assessment.level);
    final urgent = assessment.level == Level.urgent;

    return Card(
      color: urgent ? background : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: urgent ? foreground : null),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!urgent)
                Pill(assessment.label, level: assessment.level)
              else
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: foreground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(assessment.label,
                          style: theme.textTheme.titleLarge?.copyWith(
                              color: foreground, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              if (urgent) ...[
                const SizedBox(height: 12),
                Text(
                    'Recorded ${formatDay(assessment.recorded!).toLowerCase()}. '
                    'Assess mother and baby without delay.',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                for (final item in assessment.urgent) Text('•  $item'),
              ],
              if (assessment.factors.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Risk factors present',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: urgent ? foreground : null)),
                const SizedBox(height: 4),
                for (final item in assessment.factors) Text('•  $item'),
              ],
              if (assessment.level == Level.clear) ...[
                const SizedBox(height: 12),
                const Text('None of the listed factors is recorded. This does '
                    'not mean the pregnancy is free of risk.'),
              ],
              if (assessment.level != Level.delivered) ...[
                const SizedBox(height: 12),
                Text('Draft rules, not clinically validated.',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: urgent
                            ? foreground
                            : theme.colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard(this.patient, this.visit);

  final Patient patient;
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final measures = [
      if (visit.weightKg != null) '${visit.weightKg!.toStringAsFixed(1)} kg',
      if (visit.systolic != null)
        'BP ${visit.systolic}/${visit.diastolic}',
    ].join(' · ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                      '${formatDate(visit.date)} · '
                      '${formatGestation(patient.gestationalDays(visit.date))}',
                      style: theme.textTheme.titleSmall),
                ),
                IconButton(
                  tooltip: 'Delete visit',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    final sure = await confirm(context,
                        title: 'Delete this visit?',
                        message: 'This cannot be undone.',
                        action: 'Delete');
                    if (sure && context.mounted) {
                      await tryChange(
                          context, () => state.deleteVisit(visit.id));
                    }
                  },
                ),
              ],
            ),
            if (measures.isNotEmpty) Text(measures),
            if (visit.findings.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in warningLabels.entries)
                    if (visit.findings.contains(item.key))
                      Pill(item.value, level: Level.urgent),
                  for (final item in findingLabels.entries)
                    if (visit.findings.contains(item.key))
                      Pill(item.value, level: Level.factors),
                ],
              ),
            ],
            if (visit.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(visit.notes,
                  style:
                      TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
