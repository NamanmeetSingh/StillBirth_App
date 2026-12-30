import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../rules.dart';
import '../theme.dart';
import '../widgets.dart';
import 'forms.dart';
import 'patient_page.dart';

const _filters = <(Level?, String)>[
  (null, 'All'),
  (Level.urgent, 'Assess now'),
  (Level.factors, 'Risk factors'),
  (Level.clear, 'No listed factors'),
  (Level.delivered, 'Delivered'),
];

class PatientsPage extends StatefulWidget {
  const PatientsPage({super.key, this.initialFilter});

  final Level? initialFilter;

  @override
  State<PatientsPage> createState() => _PatientsPageState();
}

class _PatientsPageState extends State<PatientsPage> {
  late Level? _filter = widget.initialFilter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final query = _query.trim().toLowerCase();

    // Most urgent first, then by name (the list already is).
    final rows = [
      for (final p in state.patients) (p, state.assessmentFor(p)),
    ];
    final shown = [
      for (final level in Level.values)
        if (_filter == null || _filter == level)
          ...rows.where((row) =>
              row.$2.level == level &&
              '${row.$1.name} ${row.$1.code}'.toLowerCase().contains(query)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Patients'),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-patient',
        onPressed: () => openForm(context, const PatientForm()),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add patient'),
      ),
      body: PageBody(
        maxWidth: 720,
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search by name or code',
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (level, label) in _filters)
                ChoiceChip(
                  label: Text(label),
                  selected: _filter == level,
                  onSelected: (_) => setState(() => _filter = level),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            EmptyState(
              icon: Icons.person_search_outlined,
              message: state.patients.isEmpty
                  ? 'No patients yet'
                  : 'No patient matches',
            ),
          for (final (patient, assessment) in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _PatientCard(patient, assessment),
            ),
        ],
      ),
    );
  }
}

class _PatientCard extends StatelessWidget {
  const _PatientCard(this.patient, this.assessment);

  final Patient patient;
  final Assessment assessment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final details = [
      patient.code,
      '${patient.age} years',
      if (patient.deliveredOn == null)
        formatGestation(patient.gestationalDays(DateTime.now()))
      else
        'delivered ${formatDate(patient.deliveredOn!)}',
    ].join(' · ');

    return Card(
      child: InkWell(
        onTap: () => openPatient(context, patient.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Avatar(patient.name),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(patient.name, style: theme.textTheme.titleMedium),
                    Text(details, style: TextStyle(color: muted)),
                    const SizedBox(height: 6),
                    Pill(assessment.label, level: assessment.level),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
