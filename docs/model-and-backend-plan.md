# Model and backend plan

For an app where doctors enter patient data. Written 30 December 2026. Nothing described here is built yet.

## The short version

1. **"Detection" is not something this app can do.** Stillbirth is diagnosed by ultrasound. The app can prompt urgent assessment when a warning sign is entered, using fixed rules.
2. **"Prediction" from form data is weak.** Show established risk factors first. Add a model only as a clearly labelled research estimate.
3. **One model to start:** logistic regression, at the 28-week visit, trained on US birth and fetal death records, computed on the phone.
4. **Backend:** Supabase (sign-in and database with per-doctor access). No server code of our own.
5. **No real patient data** until ethics approval, consent and regulatory advice are in place.

## What published work shows

| Study | Result | What it means here |
|---|---|---|
| [Western Australia, 2020](https://doi.org/10.1038/s41598-020-62210-9), 953k births | First-visit inputs: AUC 0.60, about 1 in 5 stillbirths caught at a 10% false-positive rate. Adding current complications: 0.80, about half caught, and under 3 in 100 flagged pregnancies end in stillbirth. Logistic regression was within 0.01 of the best method in both. | Start with logistic regression. Its higher 0.84 figure used information from after birth. |
| [External validation, 2022](https://doi.org/10.1002/uog.23757), 491k pregnancies | Three published models: C-statistic 0.53 to 0.65, poor calibration, little or no clinical use. | A published score cannot simply be copied in. |
| [US CDC data, 2020](https://doi.org/10.1007/s13755-020-00105-9) | AUC 0.76 early stillbirth, 0.63 late, on a separate New York City set. | Late stillbirth is the hard case. |
| [US case-control, 2023](https://doi.org/10.1016/j.ajog.2023.06.017) | 85% AUC and 85% positive predictive value, with 1 stillbirth for every 3 live births. | At a real rate of about 0.5%, the same model would be right about 3 flags in 100 (our calculation). |
| [Iran registry, 2021](https://doi.org/10.1186/s12884-021-03658-z) | About 90% accuracy. The top inputs were gestational age and fetal height. | Inputs recorded at delivery leak the answer. |
| [Meta-analysis, 2026](https://doi.org/10.1016/j.eclinm.2026.104138) | Median AUC 0.75 for stillbirth; almost all studies at high risk of bias. | Treat high headline numbers with suspicion. |

Expect an AUC of roughly **0.6 to 0.7** from the model below. Stillbirth after 28 weeks is rare: at a 0.3% risk, a model that flags 10% of women and catches 30% of stillbirths is wrong for more than 99 of every 100 women it flags.

## Data

**Training:** [US NCHS public-use files](https://www.cdc.gov/nchs/data_access/vitalstatsonline.htm), fetal deaths plus births. The [2024 fetal death file](https://ftp.cdc.gov/pub/Health_Statistics/nchs/Dataset_Documentation/DVS/fetaldeath/2024fetaluserguide.pdf) has 19,952 deaths at 20 weeks or more.

- **It has:** mother's age, height, pre-pregnancy BMI, smoking, previous live births (living and since died), time since last live birth, previous caesarean, diabetes and hypertension (before and during pregnancy), infertility treatment, plurality, gestational age.
- **It does not have**, in the 2024 record layout: previous stillbirth or pregnancy loss, previous preterm birth, number of prenatal visits. A previous stillbirth raises risk about five-fold ([meta-analysis](https://doi.org/10.1136/bmj.h3080): 2.5% against 0.4%), so the rules must cover it; the model cannot.
- **Trap:** "unknown" values are more common for fetal deaths than for live births. A model given an "unknown" category would learn that unknown means death.

**Looked at and not suitable for training:**

- [nuMoM2b](https://dash.nichd.nih.gov/explore/study?q=numom2b): about 10,000 pregnancies, so likely only tens of stillbirths. Needs a data use agreement.
- CTG sets ([UCI](https://archive.ics.uci.edu/dataset/193/cardiotocography), [CTU-UHB](https://physionet.org/content/ctu-uhb-ctgdb/)): labelled with fetal state or cord pH in labour, not stillbirth.
- Indian data: the [NICHD Global Network registry](https://clinicaltrials.gov/study/NCT01073475) has sites in Belagavi and Nagpur, but we found no open way to get its records.

## Model

**Question:** for a woman with one baby, alive at 28 weeks, how likely is stillbirth after that, compared with average?

Using only pregnancies that reached 28 weeks means diabetes and blood pressure screening has mostly happened for everyone, and matches the 28-week definition used for international comparison.

**Inputs:** age, height, pre-pregnancy BMI, smoking (before pregnancy and first two trimesters), previous live births, previous child deaths, time since last birth, previous caesarean, pre-existing diabetes, gestational diabetes, chronic hypertension, gestational hypertension or pre-eclampsia, infertility treatment.

**Never used as inputs:**

- Anything known only at or after delivery: gestational age at delivery, birth weight, delivery method, presentation, autopsy, cause of death.
- Missing-value markers.
- Fetal sex. Disclosing it before birth is illegal in India (PCPNDT Act).
- Race, ethnicity, education and month care began, which do not carry over to India. Race and ethnicity are used only to check fairness.

**Training:**

- Train on 2018 to 2022, tune on 2023, test once on 2024.
- Keep every stillbirth and a random 5% of live births, then add ln(0.05) to the intercept.
- Fill missing values without flagging them; also report results on complete records only.
- Run on Google Colab: each year of birth records is several GB unzipped.
- Try gradient-boosted trees only to see how much logistic regression leaves behind.

**Ship it only if**, on 2024, it beats a plain count of risk factors (AUC at least 0.02 higher) and its calibration slope is 0.9 to 1.1. Also report sensitivity and positive predictive value at a 10% flag rate, and results by age, BMI and ethnicity. If it fails, ship the rules alone.

**What the doctor sees:** risk relative to average ("about 2 times"), and which inputs raised it. No absolute percentage: it would be a US figure, and [UN estimates for South Asia](https://data.unicef.org/topic/child-survival/stillbirths/) are several times the US rate. A low estimate never hides a warning sign or risk factor. Always labelled "research estimate, not validated in India, not for clinical decisions".

**In the app:** the coefficients ship as `assets/model.json` and Dart does the arithmetic, so it works offline with no inference server. A test checks Dart gives the same answers as Python. Each saved result records the model version.

## Rules (draft, needs an obstetrician)

**Assess now:** reduced or changed fetal movements; vaginal bleeding; leaking fluid; severe abdominal pain; blood pressure 160/110 or higher, or pre-eclampsia symptoms.

**Risk factors to list:** previous stillbirth; previous growth-restricted baby or abruption; suspected small baby now; age 35 or over; high BMI (cut-off to be set for Indian women); tobacco in any form; first pregnancy; diabetes; hypertension or pre-eclampsia; more than one baby; IVF; 41 weeks or more.

A [meta-analysis from high-income countries](https://doi.org/10.1016/S0140-6736(10)62233-7) supports age, weight, smoking, first pregnancy, a small baby, abruption, diabetes and hypertension. The other items and all thresholds are unsourced drafts. None of this is a protocol until a clinician signs it off.

## Backend

Supabase, in the Mumbai region.

| Table | Holds |
|---|---|
| `patients` | id, doctor id, the clinic's own patient code, created date |
| `visits` | patient id, date, gestational age, the inputs, warning signs, risk factors found, model version, relative risk |

- **Accounts are invite-only.** With open sign-up anyone could register as a doctor.
- **Each doctor sees only their own patients**, enforced in the database (row-level security). A test signs in as a second doctor and confirms they see nothing.
- **No names at first.** A patient code is enough.
- **One patient row is one pregnancy.** Add a pregnancies table if doctors need to follow a woman across several.
- **Deleting a patient deletes their visits.**
- **This repository is public.** Only the publishable key goes in the app. The service key and any patient data stay out.

## App changes

| File | Change |
|---|---|
| `lib/signup_page.dart` | Becomes sign-in; the fake check goes |
| `lib/details_page.dart` | Three free-text boxes become a visit form with numbers and yes/no fields |
| `lib/result_page.dart` (new) | Warning signs first, then risk factors, then the research estimate |
| `lib/risk.dart` (new) | Rules and model arithmetic, with tests |
| `lib/home_page.dart` | Real patient list and doctor name; remove Appointments, Messages and Reports, which have nothing behind them |
| `pubspec.yaml` | Add `supabase_flutter` |

## Law and ethics (India)

This is research notes, not legal advice.

- **Medical device.** [CDSCO's software guidance](https://cdsco.gov.in/opencms/export/sites/CDSCO_WEB/Pdf-documents/Guidance-document-on-Medical-Device-Software-under-MDR-2017.pdf) (July 2026) counts helping predict risk of a disease as driving clinical management. For a life-threatening condition that reads as **Class C**. This applies to the rule prompts as well as the model. Testing or demonstrating it, even without selling it, needs a test licence (Form MD-13, applied for with MD-12). It excludes software that only stores and manages patient information, so build step 1 alone is likely outside these rules. It also excludes software solely for teaching, but says nothing about research prototypes. It also asks cloud-hosted products to state whether the host is empanelled by MeitY.
- **Data protection.** Under the DPDP Rules, the main duties (notice, consent, security, breach reporting, erasure) [apply from May 2027](https://static.pib.gov.in/WriteReadData/specificdocs/documents/2025/nov/doc20251117695301.pdf). The [Act's](https://www.indiacode.nic.in/bitstream/123456789/22037/2/a2023-22.pdf) research exemption does not cover data used to make decisions about a particular person.
- **Ethics.** Research on patient data needs ethics committee approval (ICMR guidelines on AI in health research, 2023).
- **US data.** Use it for statistics only and never try to identify anyone.

## Build order

| Step | Done when |
|---|---|
| 1. Sign-in, patients and visits saved (made-up data only) | A visit is still there after restart; a second doctor cannot see it |
| 2. Warning signs and risk factors | A clinician has signed off the list; each rule has a test |
| 3. Research model | It passes the ship test above; Dart matches Python |
| 4. Before any real patient | Ethics approval, consent, DPDP duties, regulatory advice and test licence, checked against local records |

Steps 1 and 2 are useful without any model.

## Decisions needed

1. Is this a research or portfolio prototype, or meant for real clinic use? Step 4 only applies to the second.
2. Is there an obstetrician to sign off the rules, or a hospital that could share records?
3. Is Supabase acceptable?
4. Can the Appointments, Messages and Reports cards go?

## Not checked

- That every input above is coded the same way in the US birth file as in the fetal death file.
- The PCPNDT and ICMR points come from general knowledge, not from re-reading the texts.
- Whether Indian law gives health data any special treatment beyond the DPDP Act.
- How to get the Stillbirth Collaborative Research Network or Global Network records.

Study details were retrieved from PubMed where the linked article is indexed there.
