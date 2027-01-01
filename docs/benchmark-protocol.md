# Stillbirth prediction benchmark: protocol

Version 1.0, 31 December 2026. A draft, written before any record was downloaded. No clinician or statistician has reviewed it. Once frozen, every change is listed at the end.

## Questions

1. How well can birth-record information predict stillbirth at 28 weeks or later when nothing from delivery is used?
2. How much do common analysis mistakes inflate that figure?
3. Can others compare models on the same people, years and scores?

Not covered: clinical use, diagnosing stillbirth, or any claim about India.

## Data

US NCHS public-use birth and fetal death files, 2018 to 2024. Fields and known faults are in the [file comparison](data-comparison.md). Each user downloads the files from CDC; none are stored here. A laptop is enough, with about 2 GB of free disk:

```
pip install -r research/requirements.txt
python research/build_dataset.py --download
python research/build_dataset.py
python research/check_dataset.py
python research/train_baselines.py
python research/train_baselines.py --without-2020-2021
python research/score.py
```

Records are written to `~/stillbirth-data`, outside the repository. Some years also need `unzip`, which on Windows comes with Git.

## Who is included

The same rules for both files, in this order, reporting how many records each removes by year and file:

1. Mother resident in the US (`RESTATUS` is not 4).
2. One baby (`DPLURAL` = 1).
3. 28 weeks or more by obstetric estimate (`OEGest_Comb`). Unknown gestation is dropped.

**Outcome:** 1 for a record from the fetal death file, 0 from the birth file. Induced terminations are not in the fetal death file. Gestation is recorded at delivery, so a death just before 28 weeks and delivered after it is counted. Congenital anomalies are not excluded, because only the birth file records them in their own fields.

## Two tasks

Same people and outcome. Only the inputs differ.

| Input | Field (birth / fetal death) | A: first visit | B: whole pregnancy |
|---|---|---|---|
| Age | `MAGER` | yes | yes |
| Height | `M_Ht_In` | yes | yes |
| BMI before pregnancy | `BMI` | yes | yes |
| Smoked before pregnancy | `CIG_0` | yes | yes |
| Previous live births still living | `PRIORLIVE` | yes | yes |
| Months since last live birth | `ILLB_R` | yes | yes |
| Previous caesarean | `RF_CESAR` | yes | yes |
| Diabetes before pregnancy | `RF_PDIAB` / `RF_DIAB` | yes | yes |
| Long-term high blood pressure | `RF_PHYPE` / `RF_PHYP` | yes | yes |
| IVF or other assisted reproduction | `RF_ARTEC` | yes | yes |
| Smoked in 1st or 2nd trimester | `CIG_1` `CIG_2` | | yes |
| Gestational diabetes | `RF_GDIAB` / `RF_GEST` | | yes |
| Gestational hypertension or pre-eclampsia | `RF_GHYPE` / `RF_GHYP` | | yes |

Task A is a true forward prediction. Task B is not: its diagnoses have no date, so its score is always labelled "with undated diagnoses", never "at 28 weeks".

**Never inputs:**

- anything known at or after delivery: gestation, birth weight, delivery method, presentation, autopsy, cause or time of death;
- eclampsia, which often arises around delivery;
- previous child deaths and live birth order, which are wrong in some fetal death records;
- markers saying a value was missing;
- fetal sex, which may not lawfully be disclosed before birth in India;
- race, ethnicity, education, WIC, marital status and start of prenatal care, which do not carry over. Race and ethnicity are used only to check fairness.

## Preparing inputs

1. Unknown codes and blanks become missing.
2. Training leaves out every record with a missing input. In tuning and test records, each missing value is replaced by one drawn at random from the known values of that input in the training years, deaths and births pooled, without using the outcome.
3. Months since last birth is used only if there is at least one previous live birth still living, and is "none" otherwise. Without this, an interval with no living child would reveal a child death. With one baby, the codes 000 to 003 are impossible and count as missing.

## Years

| Use | Years | Records |
|---|---|---|
| Train | 2018 to 2022 | every fetal death and a random 5% of live births, without records that have a blank |
| Tune and recalibrate | 2023 | all |
| Test | 2024 | all, opened once, after every model is fixed |

There is no shortage of events: the training years hold 48,258 fetal deaths and 17.8 million live births that meet the rules, and 37,831 of those deaths have no blank. The files have no personal identifiers, so a woman with pregnancies in two years cannot be linked.

## Models

| | Model | Why |
|---|---|---|
| M0 | The same risk for everyone | floor |
| M1 | Count of the app's risk factors | what the app does today |
| M2 | Logistic regression, smooth curves for numbers, no interactions | candidate for the app |
| M3 | Elastic net with all pairwise interactions | do interactions matter? |
| M4 | Gradient-boosted trees (LightGBM) | strongest usual method for tables |
| M5 | Small neural network (optional) | |

M1 counts: age 35 or over, BMI 25 or more, no previous live birth, smoking, diabetes, long-term high blood pressure and IVF, plus on task B gestational diabetes and gestational hypertension. A logistic regression turns the count into a risk.

For all models:

- no class weights and no synthetic oversampling;
- M3 to M5 get 30 random settings each, chosen by log loss on 2023 after recalibration;
- intercept and slope are refitted on 2023, which also undoes the 5% sampling;
- training is repeated with five random seeds (which births are sampled, how blanks are filled) and the range reported.

## Scores, on 2024

**Primary: AUROC**, always shown with the calibration slope and the observed to expected ratio.

Also:

- calibration intercept and plot;
- area under the precision-recall curve, beside the base rate;
- share of stillbirths caught, and share of flags that are right, when the highest-risk 10% and 5% are flagged (ties broken at random);
- scaled Brier score;
- net benefit at risk thresholds from 0.2% to 1%.

95% intervals come from 1,000 bootstrap resamples of 2024. Differences between models use the same resamples.

**Subgroups:** age (under 20, 20 to 34, 35 to 39, 40 and over), BMI class, first birth or not, race and Hispanic origin. AUROC and observed to expected in each. A group with fewer than 100 deaths is reported as too small to judge.

## Expected, stated in advance

1. M2 beats M1 by at least 0.02 in AUROC.
2. M4 beats M2 by less than 0.01.
3. In the mistake study, delivery information inflates AUROC the most.

Published work suggests an AUROC of roughly 0.6 to 0.7. Results are reported whether or not these hold.

## Mistake study

Run after the main results are fixed. Start from M2 and M4 on task B, add one mistake at a time, and report the change in AUROC and in the share of flags that are right.

| | Mistake |
|---|---|
| L1 | "Unknown" kept as its own value |
| L2 | Gestation at delivery as an input |
| L3 | Birth weight as an input |
| L4 | Delivery method as an input |
| L5 | Previous child deaths as an input |
| L6 | Random split of all years instead of a split by year |
| L7 | Scoring on one stillbirth to three live births |
| L8 | All of the above together |

## Sensitivity analyses

- Scoring complete records only, so nothing is filled in.
- Only stillbirths already dead at first assessment with no labour (`ESTOFD` = N), against all live births.
- Training without 2020 and 2021.

## Checks before any model

On 2018 to 2023 only (2024 is only counted):

- record counts match the guides;
- unknown rates match the guides' tables, then are recomputed at 28 weeks or more;
- interval codes, and previous caesarean without a living child, are compared by outcome to see whether the current delivery has leaked into history.

If a check fails, the protocol is changed and the change logged before anything is fitted.

## What goes into the app

Chosen now, so that 2024 does not choose it: **M2 trained on task A**. It ships only if on 2024 it beats M1 by at least 0.02 in AUROC and its calibration slope is 0.9 to 1.1. Otherwise the app keeps the rules alone.

Before it can run there, the app needs time since last birth, and needs "previous births" to mean live births still living.

## Release

Public code that rebuilds every table from the CDC files, fixed seeds, pinned package versions, a model card, a [TRIPOD+AI](https://doi.org/10.1136/bmj-2023-078378) checklist and a [PROBAST+AI](https://doi.org/10.1136/bmj-2024-082505) self-assessment.

To add a model: train on 2018 to 2022, tune on 2023, score 2024 with the shared code and report every score above. Repeated use will wear out 2024 as a test, so 2025 becomes the next untouched year once its fetal death file is published.

## Limits known in advance

- US records only. Nothing here shows a model works in India.
- No previous stillbirth, growth restriction or abruption.
- Diagnoses are undated, and gestation is measured at delivery.
- Smoking means cigarettes, not other tobacco.
- Filling blanks does not remove every difference in record quality between deaths and births.

## Use of the data

The files are public and de-identified, for statistical use only, with no attempt to identify anyone. Before publishing, ask your institution whether it needs an ethics approval or exemption.

## Still open

- Where this will be published.
- An obstetrician to review the inputs, and a statistician to review the scoring.

## Changes

31 December 2026, after building the data and running the checks, before any model. The numbers are in the [build report](dataset-report.md).

- Record counts match all 14 user guides, and unknown rates for height and smoking are within 0.25 points of them.
- Plurality has two codes beyond the guides' 1 to 4: 9 (unknown) and 5 (five or more). Neither is one baby, so both are removed. No fetal death with unknown plurality in 2018 to 2023 was at 28 weeks or more.
- Assisted reproduction code `X` (no infertility treatment) counts as no.
- A previous child who died is recorded for 12.6% of fetal deaths against 1.1% of live births, in every year. The guides' warning names only some states and years. The field stays excluded as an input.
- A previous caesarean with no living child appears for 0.56% of fetal deaths against 0.19% of live births. This is small and may be real history, so the input is unchanged.
- Code validity was also checked in 2024, which only shows that the file was read correctly.

31 December 2026, before the first fit, settling details the text left open:

- Smoking is yes or no: a count above zero before pregnancy, or in the 1st or 2nd trimester. On task B, M1 counts either.
- Months since last birth recorded as "no earlier live birth" (888), with a living child, count as missing.
- M2's smooth curves are restricted cubic splines with fixed knots, listed in the code. M3 adds to M2's terms the product of every pair of inputs that can occur together.
- M3's and M4's 30 settings are compared on the first seed. The chosen one is then trained with all five.
- M5, marked optional, is not trained.

31 December 2026, after a first fit scored on 2023, before 2024 was opened:

- Filled blanks told models the outcome. A blank was filled for 22.5% of 2023 fetal deaths and 4.7% of births, and filling linked inputs separately makes odd pairs: smoking in pregnancy but not before, or a previous caesarean with no living child. Such filled records died at 4.6% to 5.5%, against about 0.6% where the pair was recorded, and the first boosted trees scored them higher for it.
- Training now leaves out every record with a blank. Everyone is still scored, with blanks filled as before. In a trial on one seed, the trees' mean risk for the odd filled records fell from about 1.3% to 0.5%, and their lead over M2 on task B fell from 0.012 to 0.007 in AUROC.
- AUROC on records without blanks is reported beside the main figure, to show what filling adds.

31 December 2026, scoring details fixed before 2024 was opened:

- Calibration slope and intercept come from a logistic regression of the outcome on the model's log odds. The intercept is refitted with the slope held at 1.
- Records tied on risk at the 10% and 5% cut-offs share the last places in proportion, which is the average over random tie-breaking.
- Net benefit is shown per 10,000 pregnancies at 0.2%, 0.3% and so on up to 1%.
- The scaled Brier score compares with giving everyone that year's stillbirth rate.
- Intervals are the 2.5th to 97.5th percentiles of 1,000 resamples of the first seed's scores; the other seeds give a range. Subgroup intervals are shown for M2 and M4.
- BMI is split at 18.5, 25 and 30. "First birth or not" means no previous living child, or at least one. Subgroups use recorded values, and a blank is its own group.
- For stillbirths dead before labour, only AUROC is reported.

31 December 2026, before the check without 2020 and 2021 was fitted and before 2024 was opened:

- The check trains on 2018, 2019 and 2022 with the same five seeds, so its training records are the main ones less those of 2020 and 2021.
- M3 and M4 keep the settings chosen for the main models, with no new search. Risks are refitted on 2023 as usual.
- Blanks in 2023 and 2024 are filled as for the main models, so both are scored on identical records.
- M2 and M4 are reported, with their difference in AUROC from the main models on the same resamples. The check changes nothing about what goes into the app.

1 January 2027, before 2024 was opened:

- The app's copy of M2 (task A, first seed) takes a new level: its intercept is refitted so that as many stillbirths are expected as occurred among 2023 records with no blank. Coefficients and slope are unchanged, so its ranking, the condition for shipping and every benchmark score stay as they were. It is frozen in `research/app_model.json`.
- This lowers its risks by about 19%. On those records the benchmark's M2 expects 23% more stillbirths than occurred, but that follows from which records are left out: 22.5% of 2023 stillbirths had a blank against 4.8% of births, so the rate falls from 2.59 to 2.10 per 1,000. The lower level is right only if pregnancies whose records have a blank are unlike those the app will see. If blanks come from how a death is reported, it understates risk.
- 2024 reports observed / expected at both levels, on all records and on records with no blank.

1 January 2027, later the same day, before 2024 was opened:

- The new level above is withdrawn. The app's model is M2 on task A from the first seed, as frozen in `research/frozen_models.json`, with the level of all 2023 records. The separate app file and its code are removed.
- Reason: at a first visit every question gets an answer, and whether the record of that pregnancy will later have gaps is not yet known. The lower level would understate risk if blanks come mostly from how a death is reported, as seems likely: records missing the number of previous living children held 28.7 times the stillbirths M2 expected. The data cannot prove this.
- 2024 reports M2's observed / expected on all records and on records with no blank, as before.

1 January 2027, 2024 opened:

- 2024 was scored once, with the models as they stood at commit a76a94e: [results](scores-2024.md).
- The first two expectations held. M2 beats M1 by 0.040 (task A) and 0.045 (task B) in AUROC, and M4 beats M2 by 0.002 and 0.005. The mistake study, which the third concerns, has not been run.
- M2 on task A meets the condition for going into the app: 0.040 over M1, calibration slope 0.98.
- A separate row-by-row calculation reproduced the main figures for M1, M2 and M4, and M2's and M4's for Black women and for records with no blank.
- After the run, wording in the report was corrected: it had said that observed / expected under 1 on records with no blank means the risks run high. No figure changed.
- Anything changed from here on is changed after seeing 2024.
