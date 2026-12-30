// The three data entry screens. Ranges match the database's checks.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../models.dart';
import '../rules.dart';
import '../widgets.dart';

void openForm(BuildContext context, Widget form) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => form));

const _gap = SizedBox(height: 12);

String? _required(String? value, String message) =>
    (value ?? '').trim().isEmpty ? message : null;

String? _number(String? value, num min, num max,
    {bool optional = false, bool whole = true}) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return optional ? null : 'Required';
  final number = whole ? int.tryParse(text) : double.tryParse(text);
  // Written this way round so that "NaN" is refused too.
  if (number != null && number >= min && number <= max) return null;
  return 'Enter $min to $max';
}

Widget _numberField(
  String label,
  TextEditingController controller,
  num min,
  num max, {
  bool optional = false,
  bool whole = true,
  String? Function(String?)? validator,
}) =>
    TextFormField(
      key: Key(label),
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.numberWithOptions(decimal: !whole),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(whole ? r'[0-9]' : r'[0-9.]')),
      ],
      textInputAction: TextInputAction.next,
      validator: validator ??
          (v) => _number(v, min, max, optional: optional, whole: whole),
    );

/// A read-only field that opens the date picker.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onPicked,
  });

  final String label;
  final DateTime? value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) {
    return FormField<DateTime>(
      validator: (_) => value == null ? 'Choose a date' : null,
      builder: (field) => InkWell(
        key: Key(label),
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          // Or the keyboard comes back over the form when the picker closes.
          FocusManager.instance.primaryFocus?.unfocus();
          final today = dateOnly(DateTime.now());
          var initial = value ?? today;
          if (initial.isBefore(first)) initial = first;
          if (initial.isAfter(last)) initial = last;
          final picked = await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: first,
            lastDate: last,
          );
          if (picked != null) {
            onPicked(picked);
            field.didChange(picked);
          }
        },
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            errorText: field.errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          child: value == null ? null : Text(formatDate(value!)),
        ),
      ),
    );
  }
}

/// The frame shared by the forms: validate, save once, then close.
class _FormPage extends StatefulWidget {
  const _FormPage({
    required this.title,
    required this.onSave,
    required this.children,
    this.afterSave,
  });

  final String title;

  /// Returns false to keep the form open, for example when saving failed.
  final Future<bool> Function() onSave;

  /// Runs once saving has finished, before the form closes.
  final Future<void> Function()? afterSave;
  final List<Widget> children;

  @override
  State<_FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<_FormPage> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(
            content: Text('Check the fields marked in red')));
      return;
    }
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final saved = await widget.onSave();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!saved) return;
    await widget.afterSave?.call();
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Form(
        key: _form,
        // A scroll view with a column, so off-screen fields are still validated.
        child: PageBody(
          maxWidth: 560,
          children: [
            const SizedBox(height: 8),
            ...widget.children,
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('save'),
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class PatientForm extends StatefulWidget {
  const PatientForm({super.key, this.patient});

  /// Null when adding a new patient.
  final Patient? patient;

  @override
  State<PatientForm> createState() => _PatientFormState();
}

class _PatientFormState extends State<PatientForm> {
  late final _old = widget.patient;
  late final _name = TextEditingController(text: _old?.name);
  late final _code = TextEditingController(text: _old?.code);
  late final _age = TextEditingController(text: _old?.age.toString());
  late final _height = TextEditingController(text: _old?.heightCm.toString());
  late final _weight = TextEditingController(text: _old?.weightKg.toString());
  late final _births =
      TextEditingController(text: (_old?.previousBirths ?? 0).toString());
  late DateTime? _due = _old?.dueDate;
  late final Set<String> _history = {...?_old?.history};

  @override
  void dispose() {
    for (final c in [_name, _code, _age, _height, _weight, _births]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _save() {
    final state = AppScope.of(context);
    return tryChange(
      context,
      () => state.savePatient(Patient(
        id: _old?.id ?? newId(),
        code: _code.text.trim(),
        name: _name.text.trim(),
        age: int.parse(_age.text),
        heightCm: int.parse(_height.text),
        weightKg: double.parse(_weight.text),
        dueDate: _due!,
        previousBirths: int.parse(_births.text),
        history: _history,
        deliveredOn: _old?.deliveredOn,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final earliest = today.subtract(const Duration(days: 60));
    final due = _old?.dueDate;

    return _FormPage(
      title: _old == null ? 'Add patient' : 'Edit patient',
      onSave: _save,
      children: [
        TextFormField(
          key: const Key('Patient name'),
          controller: _name,
          decoration: const InputDecoration(labelText: 'Patient name'),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: 100,
          validator: (v) => _required(v, "Enter the patient's name"),
        ),
        TextFormField(
          key: const Key('Patient code'),
          controller: _code,
          decoration: const InputDecoration(
              labelText: 'Patient code',
              helperText: "Your clinic's own number for this pregnancy"),
          textInputAction: TextInputAction.next,
          maxLength: 40,
          validator: (v) => _required(v, 'Enter a patient code'),
        ),
        // Without this, Age's floating label lands on the help text above.
        _gap,
        _numberField('Age (years)', _age, 10, 60),
        _gap,
        _numberField('Height (cm)', _height, 100, 220),
        _gap,
        _numberField('Booking weight (kg)', _weight, 25, 250, whole: false),
        _gap,
        _numberField('Previous births', _births, 0, 20),
        _gap,
        _DateField(
          label: 'Due date',
          value: _due,
          first: due != null && due.isBefore(earliest) ? due : earliest,
          last: today.add(const Duration(days: 300)),
          onPicked: (d) => setState(() => _due = d),
        ),
        const SectionTitle('History'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in historyLabels.entries)
              FilterChip(
                label: Text(item.value),
                selected: _history.contains(item.key),
                onSelected: (on) => setState(() =>
                    on ? _history.add(item.key) : _history.remove(item.key)),
              ),
          ],
        ),
      ],
    );
  }
}

class VisitForm extends StatefulWidget {
  const VisitForm({super.key, required this.patient, this.previous});

  final Patient patient;

  /// The last visit, whose diagnoses start out ticked.
  final Visit? previous;

  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final _weight = TextEditingController();
  final _systolic = TextEditingController();
  final _diastolic = TextEditingController();
  final _notes = TextEditingController();
  // Diagnoses carry over; warning signs are asked afresh every time.
  late final _found = <String>{
    ...?widget.previous?.findings.where(findingLabels.containsKey),
  };
  late final bool _carriedOver = _found.isNotEmpty;
  DateTime _date = dateOnly(DateTime.now());
  Visit? _saved;

  @override
  void dispose() {
    for (final c in [_weight, _systolic, _diastolic, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _save() async {
    final state = AppScope.of(context);
    final visit = Visit(
      id: newId(),
      patientId: widget.patient.id,
      date: _date,
      weightKg: double.tryParse(_weight.text),
      systolic: int.tryParse(_systolic.text),
      diastolic: int.tryParse(_diastolic.text),
      findings: _found,
      notes: _notes.text.trim(),
    );
    if (!await tryChange(context, () => state.saveVisit(visit))) return false;
    _saved = visit;
    return true;
  }

  Future<void> _warnIfUrgent() async {
    final result = assess(widget.patient, [_saved!], today: DateTime.now());
    if (result.level == Level.urgent && mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          icon: Icon(Icons.warning_amber_rounded,
              color: Theme.of(context).colorScheme.error),
          title: const Text('Assess now'),
          content: Text('${result.urgent.join('\n')}\n\n'
              'Assess mother and baby without delay.'),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Understood')),
          ],
        ),
      );
    }
  }

  /// Blood pressure is both numbers or neither.
  String? _pressure(String? value, String other, num min, num max) {
    if ((value ?? '').isEmpty && other.isNotEmpty) return 'Enter both numbers';
    return _number(value, min, max, optional: true);
  }

  List<Widget> _checks(Map<String, String> labels) => [
        for (final item in labels.entries)
          CheckboxListTile(
            title: Text(item.value),
            value: _found.contains(item.key),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (on) => setState(() =>
                on! ? _found.add(item.key) : _found.remove(item.key)),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    return _FormPage(
      title: 'Visit · ${widget.patient.name}',
      onSave: _save,
      afterSave: _warnIfUrgent,
      children: [
        _DateField(
          label: 'Visit date',
          value: _date,
          first: today.subtract(const Duration(days: 300)),
          last: today,
          onPicked: (d) => setState(() => _date = d),
        ),
        const SectionTitle('Warning signs today'),
        ..._checks(warningLabels),
        const SectionTitle('Measurements'),
        _numberField('Weight (kg)', _weight, 25, 250,
            optional: true, whole: false),
        _gap,
        _numberField('Systolic BP', _systolic, 60, 260,
            validator: (v) => _pressure(v, _diastolic.text, 60, 260)),
        _gap,
        _numberField('Diastolic BP', _diastolic, 30, 180,
            validator: (v) => _pressure(v, _systolic.text, 30, 180)),
        const SectionTitle('Findings'),
        if (_carriedOver)
          const Text('Ticked from the last visit. Untick anything that no '
              'longer applies.'),
        ..._checks(findingLabels),
        _gap,
        TextFormField(
          controller: _notes,
          decoration: const InputDecoration(labelText: 'Notes (optional)'),
          maxLines: 3,
          maxLength: 1000,
        ),
      ],
    );
  }
}

const _purposes = [
  'Routine check',
  'Growth scan',
  'Blood pressure check',
  'Glucose test',
];

class AppointmentForm extends StatefulWidget {
  const AppointmentForm({super.key, this.patientId});

  /// Preselected when opened from a patient's page.
  final String? patientId;

  @override
  State<AppointmentForm> createState() => _AppointmentFormState();
}

class _AppointmentFormState extends State<AppointmentForm> {
  late String? _patient = widget.patientId;
  final _purpose = TextEditingController();
  DateTime _date = dateOnly(DateTime.now()).add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _purpose.dispose();
    super.dispose();
  }

  Future<bool> _save() {
    final state = AppScope.of(context);
    return tryChange(
      context,
      () => state.saveAppointment(Appointment(
        id: newId(),
        patientId: _patient!,
        startsAt: DateTime(
            _date.year, _date.month, _date.day, _time.hour, _time.minute),
        purpose: _purpose.text.trim(),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final today = dateOnly(DateTime.now());

    return _FormPage(
      title: 'New appointment',
      onSave: _save,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _patient,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Patient'),
          items: [
            for (final p in state.patients)
              DropdownMenuItem(
                  value: p.id,
                  child: Text('${p.name} (${p.code})',
                      overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (id) => _patient = id,
          validator: (id) => id == null ? 'Choose a patient' : null,
        ),
        _gap,
        _DateField(
          label: 'Date',
          value: _date,
          first: today,
          last: today.add(const Duration(days: 300)),
          onPicked: (d) => setState(() => _date = d),
        ),
        _gap,
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final picked =
                await showTimePicker(context: context, initialTime: _time);
            if (picked != null) setState(() => _time = picked);
          },
          child: InputDecorator(
            decoration: const InputDecoration(
                labelText: 'Time', suffixIcon: Icon(Icons.schedule)),
            child: Text(
                formatTime(DateTime(0, 1, 1, _time.hour, _time.minute))),
          ),
        ),
        _gap,
        TextFormField(
          key: const Key('Purpose'),
          controller: _purpose,
          decoration: const InputDecoration(labelText: 'Purpose'),
          maxLength: 120,
          validator: (v) => _required(v, 'Say what the visit is for'),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final purpose in _purposes)
              ActionChip(
                label: Text(purpose),
                onPressed: () => _purpose.text = purpose,
              ),
          ],
        ),
      ],
    );
  }
}
