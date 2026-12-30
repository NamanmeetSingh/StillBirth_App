import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'forms.dart';
import 'patient_page.dart';

class AppointmentsPage extends StatelessWidget {
  const AppointmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final today = dateOnly(DateTime.now());
    final open = state.appointments.where((a) => !a.done);
    final sections = [
      ('Overdue', open.where((a) => a.startsAt.isBefore(today)).toList()),
      ('Today', open.where((a) => daysBetween(today, a.startsAt) == 0).toList()),
      ('Upcoming', open.where((a) => daysBetween(today, a.startsAt) > 0).toList()),
      // Most recent first.
      ('Done', state.appointments.reversed.where((a) => a.done).take(20).toList()),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointments'),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      floatingActionButton: state.patients.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add-appointment',
              onPressed: () => openForm(context, const AppointmentForm()),
              icon: const Icon(Icons.add),
              label: const Text('Schedule'),
            ),
      body: PageBody(
        maxWidth: 720,
        children: [
          if (state.appointments.isEmpty)
            const EmptyState(
                icon: Icons.event_available_outlined,
                message: 'No appointments yet'),
          for (final (title, items) in sections)
            if (items.isNotEmpty) ...[
              SectionTitle(title),
              for (final appointment in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppointmentTile(appointment),
                ),
            ],
        ],
      ),
    );
  }
}

/// One appointment with its "done" tick box; tapping opens the patient.
class AppointmentTile extends StatelessWidget {
  const AppointmentTile(this.appointment, {super.key, this.showPatient = true});

  final Appointment appointment;
  final bool showPatient;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final patient = state.patient(appointment.patientId);
    final overdue = !appointment.done &&
        appointment.startsAt.isBefore(dateOnly(DateTime.now()));
    final when = '${overdue ? 'Overdue · ' : ''}'
        '${formatDay(appointment.startsAt)}, '
        '${formatTime(appointment.startsAt)}';

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 4, right: 4),
        leading: Checkbox(
          value: appointment.done,
          semanticLabel: 'Done',
          onChanged: (done) => tryChange(context,
              () => state.saveAppointment(appointment.withDone(done!))),
        ),
        title: Text(
          showPatient ? (patient?.name ?? 'Unknown patient') : appointment.purpose,
          style: appointment.done
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle: Text(
          showPatient ? '$when · ${appointment.purpose}' : when,
          style: overdue ? TextStyle(color: colors.error) : null,
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Appointment actions',
          onSelected: (_) async {
            final sure = await confirm(context,
                title: 'Delete this appointment?',
                message: 'This cannot be undone.',
                action: 'Delete');
            if (sure && context.mounted) {
              await tryChange(
                  context, () => state.deleteAppointment(appointment.id));
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'delete', child: Text('Delete appointment')),
          ],
        ),
        onTap: showPatient && patient != null
            ? () => openPatient(context, patient.id)
            : null,
      ),
    );
  }
}
