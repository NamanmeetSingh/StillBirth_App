# Tuning report: baselines on 2023

Written by `research/train_baselines.py`. **These are not results.** Settings were chosen and risks recalibrated on 2023, so the figures may lean optimistic. 2024 has not been opened.

Trained on 2018 to 2022 records with no blank: 37,831 fetal deaths and 5% of live births (842,488 to 845,331). Scored on all of 2023: 3,461,907 live births and 8,974 fetal deaths (0.26%). A blank was filled in 22.5% of those deaths and 4.8% of those births; "AUROC, no blanks" leaves such records out. Each cell is the first seed, then the range over five.

## Task A: first visit

| Model | AUROC | AUROC, no blanks | Precision-recall area | Deaths in top 10% (%) | Deaths in top 5% (%) | Log loss | Slope before refit |
|---|---|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 (0.500 to 0.500) | 0.500 (0.500 to 0.500) | 0.0026 (0.0026 to 0.0026) | 9.7 (9.7 to 10.7) | 4.9 (4.8 to 5.5) | 0.01799 (0.01799 to 0.01799) | - |
| M1 Count of risk factors | 0.558 (0.557 to 0.558) | 0.563 (0.563 to 0.563) | 0.0032 (0.0032 to 0.0032) | 15.7 (15.6 to 15.7) | 9.2 (9.2 to 9.6) | 0.01791 (0.01791 to 0.01791) | 0.80 (0.78 to 0.80) |
| M2 Logistic regression, smooth curves | 0.602 (0.601 to 0.602) | 0.604 (0.604 to 0.605) | 0.0046 (0.0046 to 0.0046) | 20.2 (20.2 to 20.3) | 12.9 (12.7 to 12.9) | 0.01776 (0.01776 to 0.01777) | 0.90 (0.89 to 0.90) |
| M3 Elastic net, all pairs | 0.605 (0.604 to 0.605) | 0.608 (0.608 to 0.608) | 0.0048 (0.0048 to 0.0048) | 21.2 (20.8 to 21.3) | 12.9 (12.9 to 13.3) | 0.01774 (0.01774 to 0.01774) | 0.90 (0.89 to 0.90) |
| M4 Boosted trees (LightGBM) | 0.606 (0.605 to 0.606) | 0.609 (0.608 to 0.609) | 0.0048 (0.0048 to 0.0048) | 21.6 (21.1 to 21.6) | 13.2 (13.1 to 13.4) | 0.01774 (0.01774 to 0.01774) | 0.93 (0.92 to 0.93) |

## Task B: whole pregnancy, with undated diagnoses

| Model | AUROC | AUROC, no blanks | Precision-recall area | Deaths in top 10% (%) | Deaths in top 5% (%) | Log loss | Slope before refit |
|---|---|---|---|---|---|---|---|
| M0 Same risk for everyone | 0.500 (0.500 to 0.500) | 0.500 (0.500 to 0.500) | 0.0026 (0.0026 to 0.0026) | 9.7 (9.7 to 10.7) | 4.9 (4.8 to 5.5) | 0.01799 (0.01799 to 0.01799) | - |
| M1 Count of risk factors | 0.557 (0.556 to 0.557) | 0.560 (0.560 to 0.560) | 0.0031 (0.0031 to 0.0031) | 14.8 (14.6 to 14.8) | 8.1 (7.6 to 8.1) | 0.01793 (0.01793 to 0.01793) | 0.77 (0.75 to 0.77) |
| M2 Logistic regression, smooth curves | 0.602 (0.601 to 0.602) | 0.605 (0.605 to 0.605) | 0.0046 (0.0046 to 0.0046) | 20.4 (20.4 to 20.6) | 12.8 (12.7 to 13.0) | 0.01776 (0.01776 to 0.01776) | 0.89 (0.89 to 0.90) |
| M3 Elastic net, all pairs | 0.609 (0.609 to 0.609) | 0.611 (0.611 to 0.611) | 0.0049 (0.0049 to 0.0049) | 21.5 (21.4 to 21.6) | 13.7 (13.4 to 13.7) | 0.01773 (0.01773 to 0.01773) | 0.90 (0.89 to 0.91) |
| M4 Boosted trees (LightGBM) | 0.609 (0.609 to 0.609) | 0.611 (0.611 to 0.611) | 0.0049 (0.0049 to 0.0049) | 22.0 (21.6 to 22.0) | 13.7 (13.6 to 13.7) | 0.01773 (0.01772 to 0.01773) | 0.94 (0.93 to 0.94) |

## Stated in advance, so far

2024 decides these; 2023 only shows where they stand.

| Expectation | Task A | Task B |
|---|---|---|
| M2 beats M1 by at least 0.02 in AUROC | 0.0437 (0.0437 to 0.0440) | 0.0455 (0.0455 to 0.0466) |
| M4 beats M2 by less than 0.01 | 0.0046 (0.0043 to 0.0053) | 0.0070 (0.0069 to 0.0073) |

## M2's odds ratios for the yes or no inputs

First seed. A check that directions make sense, not evidence of cause.

| Input | Task A | Task B |
|---|---|---|
| smoked | 1.80 | 1.17 |
| cesar | 1.05 | 1.05 |
| pdiab | 3.98 | 3.91 |
| phype | 1.70 | 1.73 |
| artec | 0.99 | 0.99 |
| smoked_preg | - | 1.71 |
| gdiab | - | 0.93 |
| ghype | - | 1.09 |

## The count of risk factors, year by year

In records with no blank: the odds ratio for each further factor on task A, and how common some factors were among live births. A slope before refit under 1 means a model fitted on earlier years had to be shrunk for 2023.

| Year | Odds ratio per factor | Age 35+ (%) | BMI 25+ (%) | Smoked (%) | Long-term high blood pressure (%) | IVF or similar (%) |
|---|---|---|---|---|---|---|
| 2018 | 1.47 | 17.7 | 54.4 | 8.4 | 2.0 | 0.9 |
| 2019 | 1.45 | 18.2 | 55.6 | 7.6 | 2.1 | 1.1 |
| 2020 | 1.43 | 18.7 | 56.9 | 7.0 | 2.4 | 1.2 |
| 2021 | 1.37 | 19.4 | 58.0 | 5.8 | 2.6 | 1.3 |
| 2022 | 1.40 | 20.1 | 58.9 | 4.5 | 2.8 | 1.6 |
| 2023 | 1.36 | 20.5 | 59.5 | 3.7 | 3.1 | 1.7 |

## Chosen settings

| Model | Task A | Task B |
|---|---|---|
| M3 | lam 1.01e-07, alpha 0.973 | lam 1.01e-07, alpha 0.973 |
| M4 | num_leaves 16, learning_rate 0.0438, rounds 200, min_data_in_leaf 316, bagging_fraction 0.983, feature_fraction 0.74, lambda_l2 0.0607 | num_leaves 16, learning_rate 0.0438, rounds 200, min_data_in_leaf 316, bagging_fraction 0.983, feature_fraction 0.74, lambda_l2 0.0607 |
