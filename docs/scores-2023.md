# Scores on 2023: a rehearsal, not results

Written by `research/score.py`. 2023 chose the settings and refitted the risks, so calibration is perfect by construction and the other figures may lean optimistic. 2024 has not been opened.

3,461,907 live births and 8,974 stillbirths (0.26%). A blank was filled in 22.5% of the stillbirths and 4.8% of the live births.

Each figure is the first seed's, with a 95% interval from 1,000 resamples in brackets. Models fitted with the other four seeds give the ranges. Frozen models: `783db65c3fca`; trained without 2020 and 2021: `8e44c01110d1`.

## Task A: first visit

| Model | AUROC | AUROC over seeds | Calibration slope | Observed / expected | Calibration intercept |
|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 [0.500, 0.500] | 0.500 to 0.500 | - | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M1 Count of risk factors | 0.558 [0.552, 0.564] | 0.557 to 0.558 | 1.00 [0.91, 1.09] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M2 Logistic regression, smooth curves | 0.602 [0.596, 0.608] | 0.601 to 0.602 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M3 Elastic net, all pairs | 0.605 [0.599, 0.611] | 0.604 to 0.605 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M4 Boosted trees (LightGBM) | 0.606 [0.600, 0.612] | 0.605 to 0.606 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |

Precision-recall area (beside the stillbirth rate of 0.0026), what the riskiest 10% and 5% hold, and the scaled Brier score.

| Model | PR area | Stillbirths caught, top 10% (%) | Flags that are right, top 10% (%) | Caught, top 5% (%) | Right, top 5% (%) | Scaled Brier (%) |
|---|---|---|---|---|---|---|
| M0 | 0.0026 [0.0025, 0.0026] | 10.0 [10.0, 10.0] | 0.26 [0.25, 0.26] | 5.0 [5.0, 5.0] | 0.26 [0.25, 0.26] | 0.000 [0.000, 0.000] |
| M1 | 0.0032 [0.0031, 0.0033] | 15.8 [15.2, 16.5] | 0.41 [0.39, 0.43] | 9.4 [8.9, 9.9] | 0.48 [0.46, 0.51] | 0.018 [0.014, 0.021] |
| M2 | 0.0046 [0.0044, 0.0048] | 20.2 [19.4, 21.1] | 0.52 [0.50, 0.55] | 12.9 [12.2, 13.5] | 0.67 [0.63, 0.70] | 0.062 [0.051, 0.071] |
| M3 | 0.0048 [0.0046, 0.0051] | 21.2 [20.3, 22.1] | 0.55 [0.52, 0.57] | 12.9 [12.3, 13.6] | 0.67 [0.63, 0.71] | 0.072 [0.060, 0.082] |
| M4 | 0.0048 [0.0045, 0.0051] | 21.6 [20.7, 22.4] | 0.56 [0.53, 0.58] | 13.2 [12.6, 13.9] | 0.68 [0.65, 0.72] | 0.073 [0.062, 0.083] |

### Net benefit, per 10,000 pregnancies

Stillbirths correctly flagged, less false alarms weighted by the threshold. A model helps only where it beats both flagging everyone and flagging no one (0).

| Flag at a risk of | Flag everyone | M0 | M1 | M2 | M3 | M4 |
|---|---|---|---|---|---|---|
| 0.2% | 5.9 | 5.9 | 5.9 | 6.7 | 6.7 | 6.9 |
| 0.3% | -4.2 | 0.0 | 0.8 | 2.6 | 2.7 | 2.7 |
| 0.4% | -14.2 | 0.0 | 0.5 | 1.4 | 1.5 | 1.5 |
| 0.5% | -24.3 | 0.0 | 0.2 | 0.8 | 1.0 | 1.0 |
| 0.6% | -34.4 | 0.0 | 0.1 | 0.6 | 0.7 | 0.7 |
| 0.7% | -44.5 | 0.0 | 0.0 | 0.5 | 0.6 | 0.6 |
| 0.8% | -54.6 | 0.0 | 0.0 | 0.3 | 0.5 | 0.4 |
| 0.9% | -64.7 | 0.0 | 0.0 | 0.3 | 0.4 | 0.4 |
| 1.0% | -74.9 | 0.0 | 0.0 | 0.2 | 0.3 | 0.3 |

### Subgroups

Groups with fewer than 100 stillbirths are too small to judge. A blank is filled with a typical value, so no model can raise the risk of a record for having one.

| By | Group | Stillbirths | M2 AUROC | M2 observed / expected | M4 AUROC | M4 observed / expected |
|---|---|---|---|---|---|---|
| Age | Under 20 | 446 | 0.574 [0.548, 0.602] | 1.08 [0.98, 1.18] | 0.570 [0.544, 0.599] | 1.09 [0.98, 1.19] |
| Age | 20 to 34 | 6,453 | 0.589 [0.582, 0.596] | 1.00 [0.98, 1.02] | 0.595 [0.588, 0.603] | 0.99 [0.97, 1.02] |
| Age | 35 to 39 | 1,516 | 0.630 [0.617, 0.644] | 0.96 [0.91, 1.01] | 0.630 [0.615, 0.644] | 0.99 [0.94, 1.04] |
| Age | 40 and over | 559 | 0.604 [0.579, 0.628] | 1.05 [0.96, 1.13] | 0.615 [0.590, 0.640] | 1.03 [0.95, 1.11] |
| BMI before pregnancy | Under 18.5 | 199 | 0.611 [0.566, 0.654] | 0.97 [0.84, 1.09] | 0.629 [0.586, 0.672] | 0.94 [0.82, 1.06] |
| BMI before pregnancy | 18.5 to 24.9 | 2,363 | 0.585 [0.572, 0.596] | 0.88 [0.84, 0.91] | 0.592 [0.580, 0.604] | 0.88 [0.85, 0.92] |
| BMI before pregnancy | 25 to 29.9 | 2,196 | 0.578 [0.566, 0.590] | 0.93 [0.89, 0.97] | 0.581 [0.569, 0.593] | 0.94 [0.90, 0.98] |
| BMI before pregnancy | 30 and over | 3,095 | 0.598 [0.587, 0.607] | 0.89 [0.86, 0.92] | 0.604 [0.594, 0.614] | 0.88 [0.85, 0.91] |
| BMI before pregnancy | Not recorded | 1,121 | 0.568 [0.551, 0.586] | 5.43 [5.11, 5.74] | 0.572 [0.554, 0.589] | 5.34 [5.03, 5.66] |
| Previous living children | None | 3,504 | 0.592 [0.583, 0.601] | 0.93 [0.90, 0.96] | 0.594 [0.585, 0.604] | 0.93 [0.89, 0.96] |
| Previous living children | One or more | 5,129 | 0.614 [0.606, 0.622] | 0.99 [0.96, 1.02] | 0.619 [0.611, 0.626] | 0.99 [0.96, 1.02] |
| Previous living children | Not recorded | 341 | 0.549 [0.517, 0.584] | 28.71 [25.75, 31.76] | 0.556 [0.526, 0.589] | 28.00 [25.15, 30.95] |
| Race and Hispanic origin | Hispanic | 2,103 | 0.589 [0.576, 0.600] | 0.86 [0.82, 0.90] | 0.591 [0.578, 0.603] | 0.86 [0.82, 0.90] |
| Race and Hispanic origin | White | 3,764 | 0.609 [0.600, 0.619] | 0.87 [0.84, 0.90] | 0.614 [0.605, 0.623] | 0.87 [0.84, 0.90] |
| Race and Hispanic origin | Black | 2,084 | 0.573 [0.559, 0.585] | 1.56 [1.49, 1.63] | 0.576 [0.562, 0.589] | 1.55 [1.48, 1.61] |
| Race and Hispanic origin | American Indian or Alaska Native | 91 | too small | too small | too small | too small |
| Race and Hispanic origin | Asian | 373 | 0.579 [0.550, 0.608] | 0.78 [0.71, 0.86] | 0.580 [0.552, 0.610] | 0.80 [0.73, 0.89] |
| Race and Hispanic origin | Native Hawaiian or Pacific Islander | 54 | too small | too small | too small | too small |
| Race and Hispanic origin | More than one race | 179 | 0.582 [0.535, 0.630] | 0.77 [0.67, 0.88] | 0.583 [0.538, 0.630] | 0.77 [0.67, 0.88] |
| Race and Hispanic origin | Origin not recorded | 326 | 0.579 [0.545, 0.612] | 4.16 [3.73, 4.60] | 0.597 [0.566, 0.628] | 4.18 [3.75, 4.62] |

### Sensitivity analyses

Risks were refitted on all records, blanks included. Observed / expected under 1 on records with no blank means the risks run high for complete answers.

| Scored on | Model | Stillbirths | AUROC | Calibration slope | Observed / expected |
|---|---|---|---|---|---|
| Records with no blank | M2 | 6,952 | 0.604 [0.597, 0.611] | 1.03 [0.98, 1.07] | 0.81 [0.79, 0.83] |
| Records with no blank | M4 | 6,952 | 0.609 [0.602, 0.615] | 1.03 [0.98, 1.07] | 0.81 [0.80, 0.84] |
| Stillbirths dead before labour, against all births | M2 | 4,731 | 0.600 [0.591, 0.608] | - | - |
| Stillbirths dead before labour, against all births | M4 | 4,731 | 0.604 [0.596, 0.612] | - | - |
| Trained without 2020 and 2021 | M2 | 8,974 | 0.601 [0.595, 0.607] | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] |
| Trained without 2020 and 2021 | M4 | 8,974 | 0.604 [0.598, 0.610] | 1.00 [0.95, 1.04] | 1.00 [0.98, 1.02] |

AUROC without 2020 and 2021, less the main model's, on the same records: M2 -0.0007 [-0.0012, -0.0002]; M4 -0.0024 [-0.0034, -0.0014].

## Task B: whole pregnancy, with undated diagnoses

| Model | AUROC | AUROC over seeds | Calibration slope | Observed / expected | Calibration intercept |
|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 [0.500, 0.500] | 0.500 to 0.500 | - | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M1 Count of risk factors | 0.557 [0.551, 0.563] | 0.556 to 0.557 | 1.00 [0.90, 1.10] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M2 Logistic regression, smooth curves | 0.602 [0.596, 0.608] | 0.601 to 0.602 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M3 Elastic net, all pairs | 0.609 [0.603, 0.615] | 0.609 to 0.609 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |
| M4 Boosted trees (LightGBM) | 0.609 [0.603, 0.615] | 0.609 to 0.609 | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] | 0.00 [-0.02, 0.02] |

Precision-recall area (beside the stillbirth rate of 0.0026), what the riskiest 10% and 5% hold, and the scaled Brier score.

| Model | PR area | Stillbirths caught, top 10% (%) | Flags that are right, top 10% (%) | Caught, top 5% (%) | Right, top 5% (%) | Scaled Brier (%) |
|---|---|---|---|---|---|---|
| M0 | 0.0026 [0.0025, 0.0026] | 10.0 [10.0, 10.0] | 0.26 [0.25, 0.26] | 5.0 [5.0, 5.0] | 0.26 [0.25, 0.26] | 0.000 [0.000, 0.000] |
| M1 | 0.0031 [0.0030, 0.0032] | 14.6 [14.0, 15.3] | 0.38 [0.36, 0.39] | 7.8 [7.4, 8.3] | 0.41 [0.38, 0.43] | 0.013 [0.010, 0.015] |
| M2 | 0.0046 [0.0044, 0.0049] | 20.4 [19.6, 21.3] | 0.53 [0.50, 0.55] | 12.8 [12.1, 13.4] | 0.66 [0.62, 0.70] | 0.062 [0.051, 0.072] |
| M3 | 0.0049 [0.0046, 0.0052] | 21.5 [20.6, 22.4] | 0.56 [0.53, 0.58] | 13.7 [12.9, 14.4] | 0.71 [0.67, 0.75] | 0.076 [0.063, 0.087] |
| M4 | 0.0049 [0.0046, 0.0051] | 22.0 [21.1, 22.8] | 0.57 [0.54, 0.59] | 13.7 [12.9, 14.4] | 0.71 [0.67, 0.75] | 0.076 [0.065, 0.087] |

### Net benefit, per 10,000 pregnancies

Stillbirths correctly flagged, less false alarms weighted by the threshold. A model helps only where it beats both flagging everyone and flagging no one (0).

| Flag at a risk of | Flag everyone | M0 | M1 | M2 | M3 | M4 |
|---|---|---|---|---|---|---|
| 0.2% | 5.9 | 5.9 | 6.0 | 6.7 | 6.8 | 6.9 |
| 0.3% | -4.2 | 0.0 | 1.0 | 2.6 | 2.9 | 2.8 |
| 0.4% | -14.2 | 0.0 | 0.1 | 1.4 | 1.6 | 1.6 |
| 0.5% | -24.3 | 0.0 | 0.0 | 0.9 | 1.0 | 1.0 |
| 0.6% | -34.4 | 0.0 | 0.0 | 0.6 | 0.8 | 0.7 |
| 0.7% | -44.5 | 0.0 | 0.0 | 0.5 | 0.6 | 0.5 |
| 0.8% | -54.6 | 0.0 | 0.0 | 0.3 | 0.5 | 0.5 |
| 0.9% | -64.7 | 0.0 | 0.0 | 0.3 | 0.4 | 0.4 |
| 1.0% | -74.9 | 0.0 | 0.0 | 0.2 | 0.3 | 0.3 |

### Subgroups

Groups with fewer than 100 stillbirths are too small to judge. A blank is filled with a typical value, so no model can raise the risk of a record for having one.

| By | Group | Stillbirths | M2 AUROC | M2 observed / expected | M4 AUROC | M4 observed / expected |
|---|---|---|---|---|---|---|
| Age | Under 20 | 446 | 0.573 [0.548, 0.599] | 1.07 [0.97, 1.17] | 0.566 [0.539, 0.594] | 1.09 [0.98, 1.19] |
| Age | 20 to 34 | 6,453 | 0.590 [0.583, 0.597] | 1.00 [0.98, 1.02] | 0.599 [0.592, 0.606] | 0.99 [0.97, 1.02] |
| Age | 35 to 39 | 1,516 | 0.630 [0.617, 0.644] | 0.96 [0.91, 1.01] | 0.632 [0.618, 0.646] | 0.99 [0.94, 1.04] |
| Age | 40 and over | 559 | 0.604 [0.579, 0.628] | 1.05 [0.97, 1.13] | 0.613 [0.588, 0.637] | 1.02 [0.94, 1.11] |
| BMI before pregnancy | Under 18.5 | 199 | 0.620 [0.576, 0.664] | 0.97 [0.84, 1.09] | 0.649 [0.608, 0.691] | 0.94 [0.82, 1.06] |
| BMI before pregnancy | 18.5 to 24.9 | 2,363 | 0.586 [0.574, 0.597] | 0.87 [0.84, 0.91] | 0.594 [0.582, 0.605] | 0.88 [0.85, 0.92] |
| BMI before pregnancy | 25 to 29.9 | 2,196 | 0.579 [0.566, 0.591] | 0.93 [0.89, 0.97] | 0.585 [0.573, 0.597] | 0.94 [0.90, 0.98] |
| BMI before pregnancy | 30 and over | 3,095 | 0.595 [0.584, 0.605] | 0.89 [0.86, 0.92] | 0.606 [0.596, 0.616] | 0.88 [0.85, 0.91] |
| BMI before pregnancy | Not recorded | 1,121 | 0.568 [0.551, 0.586] | 5.42 [5.10, 5.73] | 0.573 [0.556, 0.590] | 5.31 [5.00, 5.62] |
| Previous living children | None | 3,504 | 0.593 [0.584, 0.603] | 0.93 [0.89, 0.96] | 0.599 [0.590, 0.609] | 0.93 [0.89, 0.96] |
| Previous living children | One or more | 5,129 | 0.615 [0.607, 0.623] | 0.99 [0.96, 1.02] | 0.621 [0.613, 0.629] | 0.99 [0.96, 1.02] |
| Previous living children | Not recorded | 341 | 0.547 [0.515, 0.583] | 28.70 [25.76, 31.76] | 0.552 [0.521, 0.588] | 27.86 [25.04, 30.81] |
| Race and Hispanic origin | Hispanic | 2,103 | 0.590 [0.576, 0.601] | 0.87 [0.83, 0.90] | 0.593 [0.580, 0.605] | 0.87 [0.83, 0.90] |
| Race and Hispanic origin | White | 3,764 | 0.608 [0.599, 0.618] | 0.87 [0.84, 0.90] | 0.615 [0.606, 0.624] | 0.87 [0.84, 0.90] |
| Race and Hispanic origin | Black | 2,084 | 0.574 [0.560, 0.586] | 1.56 [1.49, 1.63] | 0.582 [0.567, 0.594] | 1.54 [1.48, 1.61] |
| Race and Hispanic origin | American Indian or Alaska Native | 91 | too small | too small | too small | too small |
| Race and Hispanic origin | Asian | 373 | 0.582 [0.552, 0.613] | 0.79 [0.71, 0.87] | 0.588 [0.558, 0.619] | 0.81 [0.74, 0.90] |
| Race and Hispanic origin | Native Hawaiian or Pacific Islander | 54 | too small | too small | too small | too small |
| Race and Hispanic origin | More than one race | 179 | 0.581 [0.535, 0.629] | 0.77 [0.67, 0.88] | 0.585 [0.540, 0.632] | 0.77 [0.67, 0.88] |
| Race and Hispanic origin | Origin not recorded | 326 | 0.578 [0.544, 0.610] | 4.16 [3.72, 4.60] | 0.595 [0.562, 0.626] | 4.17 [3.74, 4.61] |

### Sensitivity analyses

Risks were refitted on all records, blanks included. Observed / expected under 1 on records with no blank means the risks run high for complete answers.

| Scored on | Model | Stillbirths | AUROC | Calibration slope | Observed / expected |
|---|---|---|---|---|---|
| Records with no blank | M2 | 6,952 | 0.605 [0.598, 0.611] | 1.03 [0.98, 1.08] | 0.81 [0.79, 0.83] |
| Records with no blank | M4 | 6,952 | 0.611 [0.604, 0.618] | 1.03 [0.98, 1.07] | 0.81 [0.80, 0.84] |
| Stillbirths dead before labour, against all births | M2 | 4,731 | 0.600 [0.591, 0.609] | - | - |
| Stillbirths dead before labour, against all births | M4 | 4,731 | 0.607 [0.598, 0.615] | - | - |
| Trained without 2020 and 2021 | M2 | 8,974 | 0.601 [0.596, 0.607] | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] |
| Trained without 2020 and 2021 | M4 | 8,974 | 0.606 [0.601, 0.612] | 1.00 [0.96, 1.04] | 1.00 [0.98, 1.02] |

AUROC without 2020 and 2021, less the main model's, on the same records: M2 -0.0008 [-0.0014, -0.0003]; M4 -0.0028 [-0.0040, -0.0018].

## Stated in advance

Shown for the rehearsal only; 2024 decides.

| AUROC difference | Task A | Task B |
|---|---|---|
| M2 minus M1 | 0.0437 [0.0389, 0.0485] | 0.0455 [0.0407, 0.0506] |
| M3 minus M2 | 0.0034 [0.0017, 0.0051] | 0.0072 [0.0048, 0.0092] |
| M4 minus M2 | 0.0046 [0.0027, 0.0065] | 0.0070 [0.0051, 0.0091] |

| Expectation | Task A | Task B |
|---|---|---|
| M2 beats M1 by at least 0.02 | yes | yes |
| M4 beats M2 by less than 0.01 | yes | yes |

## What goes into the app

M2 on task A beats M1 by 0.044 (needs 0.02) with a calibration slope of 1.00 (needs 0.9 to 1.1): this cannot be judged on the year that refitted the risks.

The app's copy keeps M2's coefficients and slope, so it ranks as M2 does, and takes its level from 2023 records with no blank (`research/app_model.json`, `027cc314c85c`). Observed / expected:

| Level set on | All records | Records with no blank |
|---|---|---|
| All 2023 records (the benchmark's M2) | 1.00 [0.98, 1.02] | 0.81 [0.79, 0.83] |
| 2023 records with no blank (the app's) | 1.23 [1.20, 1.25] | 1.00 [0.98, 1.02] |

One level cannot fit both: more stillbirth records than birth records have a blank, so records with none die less often.

## Calibration

![Calibration of M2 and M4 in 2023](scores-2023-calibration.png)

| Tenth, low to high | A M2: given / died (%) | A M4: given / died (%) | B M2: given / died (%) | B M4: given / died (%) |
|---|---|---|---|---|
| 1 | 0.156 / 0.145 | 0.143 / 0.135 | 0.156 / 0.146 | 0.141 / 0.136 |
| 2 | 0.181 / 0.181 | 0.172 / 0.175 | 0.181 / 0.176 | 0.170 / 0.169 |
| 3 | 0.197 / 0.188 | 0.189 / 0.184 | 0.197 / 0.188 | 0.188 / 0.186 |
| 4 | 0.210 / 0.213 | 0.206 / 0.217 | 0.210 / 0.214 | 0.205 / 0.209 |
| 5 | 0.225 / 0.219 | 0.221 / 0.228 | 0.224 / 0.224 | 0.221 / 0.226 |
| 6 | 0.240 / 0.251 | 0.240 / 0.250 | 0.240 / 0.248 | 0.240 / 0.249 |
| 7 | 0.257 / 0.252 | 0.259 / 0.254 | 0.256 / 0.253 | 0.258 / 0.256 |
| 8 | 0.279 / 0.276 | 0.285 / 0.273 | 0.279 / 0.280 | 0.284 / 0.271 |
| 9 | 0.316 / 0.337 | 0.326 / 0.311 | 0.315 / 0.328 | 0.324 / 0.317 |
| 10 | 0.525 / 0.523 | 0.545 / 0.559 | 0.527 / 0.529 | 0.555 / 0.568 |
