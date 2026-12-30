// DRAFT rules for a research prototype. No clinician has signed them off; see
// docs/model-and-backend-plan.md. They list what is present. They do not predict
// whether a stillbirth will happen.
import 'models.dart';

const historyLabels = <String, String>{
  'previous_stillbirth': 'Previous stillbirth',
  'previous_growth_restriction': 'Previous growth-restricted baby',
  'previous_abruption': 'Previous placental abruption',
  'previous_caesarean': 'Previous caesarean',
  'diabetes': 'Diabetes before pregnancy',
  'chronic_hypertension': 'Long-term high blood pressure',
  'tobacco': 'Uses tobacco',
  'ivf': 'Conceived by IVF',
  'multiple_pregnancy': 'Twins or more',
};

/// Any one of these at the latest visit means "assess now".
const warningLabels = <String, String>{
  'reduced_movements': 'Reduced or changed fetal movements',
  'bleeding': 'Vaginal bleeding',
  'leaking_fluid': 'Leaking fluid',
  'abdominal_pain': 'Severe abdominal pain',
  'headache_vision': 'Severe headache or vision changes',
};

const findingLabels = <String, String>{
  'gestational_diabetes': 'Gestational diabetes',
  'preeclampsia': 'Pre-eclampsia',
  'small_baby': 'Baby measuring small',
};

enum Level { urgent, factors, clear, delivered }

class Assessment {
  const Assessment(this.level,
      {this.urgent = const [], this.factors = const [], this.recorded});

  final Level level;

  /// The date of the visit behind an "assess now".
  final DateTime? recorded;
  final List<String> urgent;
  final List<String> factors;

  String get label => switch (level) {
        Level.urgent => 'Assess now',
        Level.factors =>
          factors.length == 1 ? '1 risk factor' : '${factors.length} risk factors',
        Level.clear => 'No listed factors',
        Level.delivered => 'Delivered',
      };
}

/// [visits] are this patient's, newest first.
Assessment assess(Patient patient, List<Visit> visits,
    {required DateTime today}) {
  if (patient.deliveredOn != null) return const Assessment(Level.delivered);

  final latest = visits.firstOrNull;
  final found = latest?.findings ?? const <String>{};
  // A visit without a reading must not clear an earlier high one.
  final reading = visits.where((v) => v.systolic != null).firstOrNull;
  final systolic = reading?.systolic ?? 0;
  final diastolic = reading?.diastolic ?? 0;
  final severePressure = systolic >= 160 || diastolic >= 110;

  final urgent = [
    for (final sign in warningLabels.entries)
      if (found.contains(sign.key)) sign.value,
    if (severePressure) 'Blood pressure 160/110 or higher',
  ];

  final factors = [
    for (final item in historyLabels.entries)
      // A previous caesarean is recorded but not counted as a risk factor here.
      if (item.key != 'previous_caesarean' && patient.history.contains(item.key))
        item.value,
    if (patient.age >= 35) 'Age 35 or over',
    // ponytail: one BMI cut-off; a clinician should set it for Indian women.
    if (patient.bmi >= 25) 'BMI 25 or more',
    if (patient.previousBirths == 0 &&
        !patient.history.contains('previous_stillbirth'))
      'No previous birth',
    for (final item in findingLabels.entries)
      if (found.contains(item.key)) item.value,
    if (!severePressure && (systolic >= 140 || diastolic >= 90))
      'Raised blood pressure',
    if (patient.gestationalDays(today) >= 41 * 7) '41 weeks or more',
  ];

  final level = urgent.isNotEmpty
      ? Level.urgent
      : factors.isNotEmpty
          ? Level.factors
          : Level.clear;
  final signs = warningLabels.keys.any(found.contains);
  return Assessment(
    level,
    urgent: urgent,
    factors: factors,
    recorded: urgent.isEmpty ? null : (signs ? latest : reading)?.date,
  );
}
