# Results: scores on 2024

Written by `research/score.py`.

3,494,404 live births and 8,796 stillbirths (0.25%). A blank was filled in 22.2% of the stillbirths and 4.9% of the live births.

Each figure is the first seed's, with a 95% interval from 1,000 resamples in brackets. Models fitted with the other four seeds give the ranges. Frozen models: `783db65c3fca`; trained without 2020 and 2021: `8e44c01110d1`.

## Task A: first visit

| Model | AUROC | AUROC over seeds | Calibration slope | Observed / expected | Calibration intercept |
|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 [0.500, 0.500] | 0.500 to 0.500 | - | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M1 Count of risk factors | 0.561 [0.555, 0.566] | 0.561 to 0.562 | 1.01 [0.92, 1.10] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M2 Logistic regression, smooth curves | 0.601 [0.594, 0.607] | 0.600 to 0.602 | 0.98 [0.94, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M3 Elastic net, all pairs | 0.602 [0.595, 0.608] | 0.601 to 0.603 | 0.98 [0.93, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M4 Boosted trees (LightGBM) | 0.603 [0.597, 0.609] | 0.602 to 0.605 | 0.98 [0.94, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |

Precision-recall area (beside the stillbirth rate of 0.0025), what the riskiest 10% and 5% hold, and the scaled Brier score.

| Model | PR area | Stillbirths caught, top 10% (%) | Flags that are right, top 10% (%) | Caught, top 5% (%) | Right, top 5% (%) | Scaled Brier (%) |
|---|---|---|---|---|---|---|
| M0 | 0.0025 [0.0025, 0.0026] | 10.0 [10.0, 10.0] | 0.25 [0.25, 0.26] | 5.0 [5.0, 5.0] | 0.25 [0.25, 0.26] | 0.000 [-0.001, 0.000] |
| M1 | 0.0031 [0.0030, 0.0032] | 15.4 [14.7, 16.0] | 0.39 [0.37, 0.40] | 8.9 [8.3, 9.4] | 0.44 [0.42, 0.47] | 0.016 [0.013, 0.020] |
| M2 | 0.0044 [0.0042, 0.0046] | 20.6 [19.8, 21.4] | 0.52 [0.49, 0.54] | 12.6 [11.9, 13.3] | 0.63 [0.60, 0.67] | 0.052 [0.041, 0.062] |
| M3 | 0.0045 [0.0043, 0.0048] | 20.8 [19.9, 21.6] | 0.52 [0.50, 0.54] | 13.0 [12.3, 13.8] | 0.65 [0.62, 0.69] | 0.063 [0.052, 0.073] |
| M4 | 0.0046 [0.0043, 0.0048] | 21.1 [20.3, 22.0] | 0.53 [0.51, 0.55] | 13.1 [12.3, 13.8] | 0.66 [0.62, 0.69] | 0.065 [0.055, 0.076] |

### Net benefit, per 10,000 pregnancies

Stillbirths correctly flagged, less false alarms weighted by the threshold. A model helps only where it beats both flagging everyone and flagging no one (0).

| Flag at a risk of | Flag everyone | M0 | M1 | M2 | M3 | M4 |
|---|---|---|---|---|---|---|
| 0.2% | 5.1 | 5.1 | 5.3 | 6.2 | 6.1 | 6.0 |
| 0.3% | -4.9 | 0.0 | 0.6 | 2.4 | 2.4 | 2.5 |
| 0.4% | -15.0 | 0.0 | 0.2 | 1.2 | 1.3 | 1.3 |
| 0.5% | -25.0 | 0.0 | 0.1 | 0.8 | 0.9 | 0.9 |
| 0.6% | -35.1 | 0.0 | 0.0 | 0.6 | 0.7 | 0.7 |
| 0.7% | -45.2 | 0.0 | 0.0 | 0.4 | 0.5 | 0.5 |
| 0.8% | -55.3 | 0.0 | 0.0 | 0.3 | 0.4 | 0.4 |
| 0.9% | -65.5 | 0.0 | 0.0 | 0.2 | 0.2 | 0.2 |
| 1.0% | -75.6 | 0.0 | 0.0 | 0.1 | 0.1 | 0.2 |

### Subgroups

Groups with fewer than 100 stillbirths are too small to judge. A blank is filled with a value drawn at random from the training years, so no model can raise the risk of a record for having one.

| By | Group | Stillbirths | M2 AUROC | M2 observed / expected | M4 AUROC | M4 observed / expected |
|---|---|---|---|---|---|---|
| Age | Under 20 | 441 | 0.567 [0.539, 0.595] | 1.10 [1.00, 1.20] | 0.563 [0.535, 0.590] | 1.11 [1.01, 1.21] |
| Age | 20 to 34 | 6,175 | 0.588 [0.580, 0.595] | 0.96 [0.93, 0.98] | 0.591 [0.583, 0.598] | 0.95 [0.93, 0.97] |
| Age | 35 to 39 | 1,635 | 0.624 [0.610, 0.637] | 1.00 [0.96, 1.05] | 0.626 [0.613, 0.640] | 1.04 [0.99, 1.09] |
| Age | 40 and over | 545 | 0.594 [0.570, 0.619] | 0.98 [0.90, 1.07] | 0.605 [0.582, 0.629] | 0.97 [0.89, 1.05] |
| BMI before pregnancy | Under 18.5 | 191 | 0.626 [0.582, 0.664] | 0.95 [0.82, 1.09] | 0.635 [0.593, 0.677] | 0.92 [0.80, 1.07] |
| BMI before pregnancy | 18.5 to 24.9 | 2,395 | 0.588 [0.577, 0.599] | 0.89 [0.85, 0.93] | 0.589 [0.579, 0.601] | 0.90 [0.86, 0.94] |
| BMI before pregnancy | 25 to 29.9 | 2,139 | 0.587 [0.575, 0.599] | 0.89 [0.85, 0.93] | 0.593 [0.581, 0.605] | 0.90 [0.86, 0.94] |
| BMI before pregnancy | 30 and over | 3,032 | 0.600 [0.590, 0.611] | 0.86 [0.83, 0.89] | 0.603 [0.592, 0.614] | 0.85 [0.82, 0.88] |
| BMI before pregnancy | Not recorded | 1,039 | 0.549 [0.531, 0.567] | 4.82 [4.51, 5.10] | 0.547 [0.529, 0.565] | 4.75 [4.45, 5.03] |
| Previous living children | None | 3,539 | 0.582 [0.572, 0.591] | 0.92 [0.89, 0.95] | 0.582 [0.572, 0.592] | 0.92 [0.89, 0.95] |
| Previous living children | One or more | 4,919 | 0.613 [0.605, 0.621] | 0.95 [0.92, 0.97] | 0.615 [0.607, 0.624] | 0.95 [0.92, 0.98] |
| Previous living children | Not recorded | 338 | 0.580 [0.546, 0.613] | 19.73 [17.72, 21.70] | 0.582 [0.549, 0.614] | 19.14 [17.17, 21.05] |
| Race and Hispanic origin | Hispanic | 2,060 | 0.580 [0.566, 0.593] | 0.81 [0.78, 0.85] | 0.580 [0.566, 0.593] | 0.81 [0.78, 0.85] |
| Race and Hispanic origin | White | 3,757 | 0.606 [0.597, 0.617] | 0.88 [0.85, 0.91] | 0.608 [0.598, 0.618] | 0.88 [0.85, 0.91] |
| Race and Hispanic origin | Black | 1,960 | 0.563 [0.551, 0.578] | 1.52 [1.45, 1.59] | 0.568 [0.556, 0.582] | 1.51 [1.44, 1.57] |
| Race and Hispanic origin | American Indian or Alaska Native | 89 | too small | too small | too small | too small |
| Race and Hispanic origin | Asian | 368 | 0.609 [0.578, 0.639] | 0.73 [0.66, 0.81] | 0.609 [0.579, 0.639] | 0.75 [0.67, 0.83] |
| Race and Hispanic origin | Native Hawaiian or Pacific Islander | 59 | too small | too small | too small | too small |
| Race and Hispanic origin | More than one race | 183 | 0.603 [0.558, 0.645] | 0.77 [0.66, 0.89] | 0.602 [0.557, 0.643] | 0.77 [0.66, 0.88] |
| Race and Hispanic origin | Origin not recorded | 320 | 0.605 [0.575, 0.632] | 3.79 [3.37, 4.17] | 0.603 [0.573, 0.633] | 3.80 [3.38, 4.19] |

### Sensitivity analyses

Risks were refitted on all records, blanks included. Stillbirth records have more blanks than birth records, so leaving records with a blank out lowers the stillbirth rate. An observed / expected under 1 on the rest follows from that, and does not by itself show that the risks run high.

| Scored on | Model | Stillbirths | AUROC | Calibration slope | Observed / expected |
|---|---|---|---|---|---|
| Records with no blank | M2 | 6,845 | 0.603 [0.596, 0.610] | 0.99 [0.95, 1.04] | 0.80 [0.78, 0.82] |
| Records with no blank | M4 | 6,845 | 0.605 [0.598, 0.612] | 0.98 [0.94, 1.03] | 0.80 [0.78, 0.82] |
| Stillbirths dead before labour, against all births | M2 | 4,712 | 0.594 [0.585, 0.603] | - | - |
| Stillbirths dead before labour, against all births | M4 | 4,712 | 0.596 [0.587, 0.604] | - | - |
| Trained without 2020 and 2021 | M2 | 8,796 | 0.600 [0.593, 0.606] | 0.98 [0.94, 1.03] | 0.97 [0.95, 0.99] |
| Trained without 2020 and 2021 | M4 | 8,796 | 0.602 [0.596, 0.608] | 0.98 [0.94, 1.03] | 0.97 [0.95, 0.99] |

AUROC without 2020 and 2021, less the main model's, on the same records: M2 -0.0008 [-0.0013, -0.0002]; M4 -0.0007 [-0.0018, 0.0003].

## Task B: whole pregnancy, with undated diagnoses

| Model | AUROC | AUROC over seeds | Calibration slope | Observed / expected | Calibration intercept |
|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 [0.500, 0.500] | 0.500 to 0.500 | - | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M1 Count of risk factors | 0.557 [0.551, 0.563] | 0.556 to 0.557 | 0.96 [0.87, 1.06] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M2 Logistic regression, smooth curves | 0.602 [0.595, 0.608] | 0.600 to 0.603 | 0.98 [0.94, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M3 Elastic net, all pairs | 0.606 [0.599, 0.612] | 0.604 to 0.607 | 0.99 [0.94, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |
| M4 Boosted trees (LightGBM) | 0.606 [0.600, 0.612] | 0.604 to 0.607 | 0.98 [0.94, 1.02] | 0.97 [0.95, 0.99] | -0.03 [-0.05, -0.01] |

Precision-recall area (beside the stillbirth rate of 0.0025), what the riskiest 10% and 5% hold, and the scaled Brier score.

| Model | PR area | Stillbirths caught, top 10% (%) | Flags that are right, top 10% (%) | Caught, top 5% (%) | Right, top 5% (%) | Scaled Brier (%) |
|---|---|---|---|---|---|---|
| M0 | 0.0025 [0.0025, 0.0026] | 10.0 [10.0, 10.0] | 0.25 [0.25, 0.26] | 5.0 [5.0, 5.0] | 0.25 [0.25, 0.26] | 0.000 [-0.001, 0.000] |
| M1 | 0.0029 [0.0029, 0.0030] | 13.9 [13.3, 14.5] | 0.35 [0.33, 0.37] | 7.3 [6.9, 7.8] | 0.37 [0.35, 0.39] | 0.010 [0.008, 0.013] |
| M2 | 0.0044 [0.0042, 0.0046] | 20.7 [19.9, 21.6] | 0.52 [0.50, 0.54] | 12.8 [12.1, 13.5] | 0.64 [0.60, 0.68] | 0.052 [0.041, 0.061] |
| M3 | 0.0047 [0.0044, 0.0049] | 21.3 [20.4, 22.1] | 0.53 [0.51, 0.56] | 13.4 [12.6, 14.1] | 0.67 [0.63, 0.71] | 0.069 [0.058, 0.080] |
| M4 | 0.0046 [0.0044, 0.0049] | 21.4 [20.5, 22.2] | 0.54 [0.51, 0.56] | 13.3 [12.5, 14.0] | 0.67 [0.63, 0.71] | 0.069 [0.058, 0.080] |

### Net benefit, per 10,000 pregnancies

Stillbirths correctly flagged, less false alarms weighted by the threshold. A model helps only where it beats both flagging everyone and flagging no one (0).

| Flag at a risk of | Flag everyone | M0 | M1 | M2 | M3 | M4 |
|---|---|---|---|---|---|---|
| 0.2% | 5.1 | 5.1 | 5.4 | 6.2 | 6.1 | 6.1 |
| 0.3% | -4.9 | 0.0 | 0.6 | 2.4 | 2.5 | 2.5 |
| 0.4% | -15.0 | 0.0 | 0.0 | 1.2 | 1.4 | 1.4 |
| 0.5% | -25.0 | 0.0 | 0.0 | 0.8 | 1.0 | 0.9 |
| 0.6% | -35.1 | 0.0 | 0.0 | 0.6 | 0.7 | 0.7 |
| 0.7% | -45.2 | 0.0 | 0.0 | 0.4 | 0.6 | 0.5 |
| 0.8% | -55.3 | 0.0 | 0.0 | 0.3 | 0.5 | 0.4 |
| 0.9% | -65.5 | 0.0 | 0.0 | 0.1 | 0.3 | 0.3 |
| 1.0% | -75.6 | 0.0 | 0.0 | 0.1 | 0.2 | 0.2 |

### Subgroups

Groups with fewer than 100 stillbirths are too small to judge. A blank is filled with a value drawn at random from the training years, so no model can raise the risk of a record for having one.

| By | Group | Stillbirths | M2 AUROC | M2 observed / expected | M4 AUROC | M4 observed / expected |
|---|---|---|---|---|---|---|
| Age | Under 20 | 441 | 0.575 [0.548, 0.602] | 1.10 [1.00, 1.20] | 0.576 [0.550, 0.602] | 1.11 [1.01, 1.21] |
| Age | 20 to 34 | 6,175 | 0.589 [0.581, 0.596] | 0.96 [0.93, 0.98] | 0.594 [0.586, 0.601] | 0.95 [0.93, 0.98] |
| Age | 35 to 39 | 1,635 | 0.625 [0.611, 0.638] | 1.01 [0.96, 1.05] | 0.629 [0.616, 0.643] | 1.04 [0.99, 1.09] |
| Age | 40 and over | 545 | 0.596 [0.572, 0.620] | 0.98 [0.90, 1.07] | 0.609 [0.585, 0.632] | 0.96 [0.88, 1.05] |
| BMI before pregnancy | Under 18.5 | 191 | 0.624 [0.582, 0.663] | 0.95 [0.82, 1.09] | 0.634 [0.591, 0.674] | 0.92 [0.79, 1.06] |
| BMI before pregnancy | 18.5 to 24.9 | 2,395 | 0.589 [0.577, 0.600] | 0.89 [0.85, 0.93] | 0.593 [0.581, 0.605] | 0.90 [0.86, 0.93] |
| BMI before pregnancy | 25 to 29.9 | 2,139 | 0.587 [0.575, 0.599] | 0.89 [0.85, 0.93] | 0.594 [0.582, 0.607] | 0.90 [0.86, 0.94] |
| BMI before pregnancy | 30 and over | 3,032 | 0.601 [0.590, 0.612] | 0.86 [0.83, 0.89] | 0.606 [0.595, 0.617] | 0.85 [0.82, 0.88] |
| BMI before pregnancy | Not recorded | 1,039 | 0.554 [0.536, 0.571] | 4.81 [4.51, 5.10] | 0.556 [0.538, 0.572] | 4.72 [4.43, 5.00] |
| Previous living children | None | 3,539 | 0.582 [0.572, 0.591] | 0.92 [0.89, 0.95] | 0.585 [0.576, 0.594] | 0.92 [0.89, 0.95] |
| Previous living children | One or more | 4,919 | 0.615 [0.607, 0.623] | 0.95 [0.92, 0.98] | 0.619 [0.612, 0.628] | 0.95 [0.92, 0.98] |
| Previous living children | Not recorded | 338 | 0.575 [0.543, 0.608] | 19.72 [17.70, 21.68] | 0.578 [0.546, 0.611] | 19.07 [17.11, 20.97] |
| Race and Hispanic origin | Hispanic | 2,060 | 0.584 [0.570, 0.596] | 0.81 [0.78, 0.85] | 0.587 [0.573, 0.599] | 0.81 [0.78, 0.85] |
| Race and Hispanic origin | White | 3,757 | 0.605 [0.595, 0.615] | 0.88 [0.85, 0.90] | 0.607 [0.598, 0.617] | 0.88 [0.85, 0.90] |
| Race and Hispanic origin | Black | 1,960 | 0.564 [0.551, 0.577] | 1.52 [1.45, 1.58] | 0.572 [0.560, 0.586] | 1.50 [1.43, 1.57] |
| Race and Hispanic origin | American Indian or Alaska Native | 89 | too small | too small | too small | too small |
| Race and Hispanic origin | Asian | 368 | 0.611 [0.581, 0.642] | 0.73 [0.66, 0.81] | 0.613 [0.582, 0.643] | 0.76 [0.68, 0.84] |
| Race and Hispanic origin | Native Hawaiian or Pacific Islander | 59 | too small | too small | too small | too small |
| Race and Hispanic origin | More than one race | 183 | 0.609 [0.566, 0.651] | 0.77 [0.66, 0.89] | 0.608 [0.565, 0.650] | 0.77 [0.66, 0.88] |
| Race and Hispanic origin | Origin not recorded | 320 | 0.611 [0.583, 0.638] | 3.79 [3.37, 4.17] | 0.613 [0.583, 0.643] | 3.80 [3.38, 4.18] |

### Sensitivity analyses

Risks were refitted on all records, blanks included. Stillbirth records have more blanks than birth records, so leaving records with a blank out lowers the stillbirth rate. An observed / expected under 1 on the rest follows from that, and does not by itself show that the risks run high.

| Scored on | Model | Stillbirths | AUROC | Calibration slope | Observed / expected |
|---|---|---|---|---|---|
| Records with no blank | M2 | 6,845 | 0.603 [0.596, 0.610] | 1.00 [0.95, 1.04] | 0.80 [0.78, 0.82] |
| Records with no blank | M4 | 6,845 | 0.607 [0.600, 0.613] | 0.98 [0.93, 1.03] | 0.80 [0.78, 0.82] |
| Stillbirths dead before labour, against all births | M2 | 4,712 | 0.595 [0.586, 0.604] | - | - |
| Stillbirths dead before labour, against all births | M4 | 4,712 | 0.600 [0.591, 0.608] | - | - |
| Trained without 2020 and 2021 | M2 | 8,796 | 0.601 [0.594, 0.607] | 0.98 [0.94, 1.02] | 0.97 [0.95, 0.99] |
| Trained without 2020 and 2021 | M4 | 8,796 | 0.605 [0.598, 0.611] | 0.99 [0.94, 1.03] | 0.97 [0.95, 0.99] |

AUROC without 2020 and 2021, less the main model's, on the same records: M2 -0.0010 [-0.0016, -0.0004]; M4 -0.0014 [-0.0026, -0.0002].

## Stated in advance


| AUROC difference | Task A | Task B |
|---|---|---|
| M2 minus M1 | 0.0399 [0.0352, 0.0449] | 0.0446 [0.0396, 0.0498] |
| M3 minus M2 | 0.0011 [-0.0003, 0.0026] | 0.0045 [0.0025, 0.0063] |
| M4 minus M2 | 0.0022 [0.0006, 0.0040] | 0.0046 [0.0028, 0.0065] |

| Expectation | Task A | Task B |
|---|---|---|
| M2 beats M1 by at least 0.02 | yes | yes |
| M4 beats M2 by less than 0.01 | yes | yes |

## What goes into the app

M2 on task A beats M1 by 0.040 (needs 0.02) with a calibration slope of 0.98 (needs 0.9 to 1.1): **it ships**.

## Calibration

![Calibration of M2 and M4 in 2024](scores-2024-calibration.png)

| Tenth, low to high | A M2: given / died (%) | A M4: given / died (%) | B M2: given / died (%) | B M4: given / died (%) |
|---|---|---|---|---|
| 1 | 0.156 / 0.148 | 0.143 / 0.139 | 0.156 / 0.150 | 0.142 / 0.141 |
| 2 | 0.181 / 0.168 | 0.172 / 0.171 | 0.181 / 0.165 | 0.171 / 0.169 |
| 3 | 0.197 / 0.182 | 0.189 / 0.203 | 0.197 / 0.176 | 0.188 / 0.191 |
| 4 | 0.210 / 0.216 | 0.206 / 0.196 | 0.210 / 0.222 | 0.205 / 0.193 |
| 5 | 0.224 / 0.219 | 0.220 / 0.220 | 0.224 / 0.214 | 0.221 / 0.213 |
| 6 | 0.239 / 0.229 | 0.239 / 0.230 | 0.239 / 0.232 | 0.239 / 0.232 |
| 7 | 0.256 / 0.246 | 0.258 / 0.231 | 0.256 / 0.247 | 0.257 / 0.245 |
| 8 | 0.278 / 0.272 | 0.284 / 0.276 | 0.278 / 0.274 | 0.283 / 0.271 |
| 9 | 0.313 / 0.313 | 0.324 / 0.314 | 0.314 / 0.310 | 0.322 / 0.318 |
| 10 | 0.524 / 0.518 | 0.545 / 0.531 | 0.526 / 0.520 | 0.554 / 0.537 |
