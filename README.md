# Antenatal Watch

Antenatal visit records for doctors that flag stillbirth warning signs and list known risk factors for each pregnancy. Built with Flutter and Supabase, for Android and the web.

> **Research prototype.** The rules are drafts that no clinician has signed off. The app does not predict or detect stillbirth, is not a medical device, and must not be used for clinical decisions or real patient data.

| Home | Patients | Patient record |
|---|---|---|
| ![Home, light](docs/screenshots/home-light.png) | ![Patients, light](docs/screenshots/patients-light.png) | ![Record, light](docs/screenshots/record-light.png) |
| ![Home, dark](docs/screenshots/home-dark.png) | ![Patients, dark](docs/screenshots/patients-dark.png) | ![Record, dark](docs/screenshots/record-dark.png) |

All names and figures shown are made up.

## Features

- **Home:** who needs assessment now, overdue and upcoming follow-ups.
- **Patients:** search, filter by status, add, edit, mark as delivered, delete.
- **Visits:** warning signs, weight, blood pressure and findings, with an immediate prompt when something is urgent.
- **Schedule:** book follow-ups and tick them off.
- **Reports:** caseload by status, common risk factors, stage of pregnancy.
- **Light and dark mode**, and layouts for both phones and wide screens.
- **Demo mode** with made-up patients. No account or network needed.
- **Accounts:** each doctor sees only their own patients, enforced by the database.

## How a patient is flagged

The rules are in [`lib/rules.dart`](lib/rules.dart). There is no machine-learning model.

**Assess now**, if the latest visit records any of:

- reduced or changed fetal movements, vaginal bleeding, leaking fluid, severe abdominal pain, severe headache or vision changes;

or if the latest blood pressure reading is 160/110 or higher.

**Risk factors listed:** previous stillbirth, growth-restricted baby or placental abruption; diabetes; long-term high blood pressure; tobacco use; IVF; twins or more; age 35 or over; BMI 25 or more; no previous birth; gestational diabetes; pre-eclampsia; baby measuring small; blood pressure 140/90 or higher; 41 weeks or more.

"No listed factors" means only that none of the above is recorded. It does not mean the pregnancy is safe.

## Run it

Needs Flutter 3.44 or later. Android builds need JDK 17.

```
flutter pub get
flutter run -d chrome --web-port 3000
```

Choose **Try the demo with made-up patients**. For a phone or emulator, use `flutter run` with the device connected.

## Backend

The app points at a hosted Supabase project by default ([`lib/config.dart`](lib/config.dart)). The key in that file is the publishable key, which is meant to be public; row-level security is what protects the data.

To use your own project:

1. Create a project at [supabase.com](https://supabase.com).
2. Run [`supabase/migrations/20261230000000_init.sql`](supabase/migrations/20261230000000_init.sql) in its SQL editor.
3. Pass its details when running or building:

```
flutter run -d chrome --web-port 3000 --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co --dart-define=SUPABASE_KEY=YOUR-PUBLISHABLE-KEY
```

Things to know about sign-up:

- New accounts must confirm their email. Supabase's built-in email service [only delivers to members of your Supabase organisation](https://supabase.com/docs/guides/auth/auth-smtp) and sends very few messages an hour. Set up your own SMTP provider before anyone else needs to sign up.
- The confirmation link opens the project's **Site URL** (by default `http://localhost:3000`). Change it in the Supabase dashboard when you host the web app.
- Anyone can create an account. Turn sign-ups off in the dashboard if only invited doctors should get in.
- Free projects are paused after a period without use and can be restored from the dashboard.

## Test

```
flutter analyze
flutter test
```

The tests cover the rules, the screens in demo mode (including a small phone with large text), and the signed-in path against a stand-in server.

To redraw the screenshots above:

```
flutter test tool/screenshots_test.dart --update-goldens
```

## Layout

| Path | Holds |
|---|---|
| `lib/rules.dart` | Warning signs and risk factors |
| `lib/models.dart` | Patient, visit, appointment |
| `lib/data.dart` | Demo (in memory) and Supabase storage |
| `lib/pages/` | Screens and forms |
| `supabase/migrations/` | Database tables and access rules |
| `research/` | Builds the benchmark data, trains the baselines and scores them ([how](docs/benchmark-protocol.md#data)) |
| `docs/` | [Model and backend plan](docs/model-and-backend-plan.md), [benchmark protocol](docs/benchmark-protocol.md), [data file comparison](docs/data-comparison.md), [dataset report](docs/dataset-report.md), [tuning report](docs/tuning-report.md), [2024 results](docs/scores-2024.md), screenshots |

## Not done

- No prediction model in the app yet. On 2024, the test year, the first-visit logistic regression met the [protocol](docs/benchmark-protocol.md)'s condition for going in, but it ranks pregnancies weakly (AUROC 0.60) and 52% more stillbirths occurred among Black women than it expected ([results](docs/scores-2024.md)).
- No password reset in the app.
- Android and web only are tested. The iOS, macOS, Windows and Linux folders are unbuilt.
- Android release builds are signed with the debug key and use the placeholder ID `com.example.my_flutter_app`. Both must change before publishing to a store.
