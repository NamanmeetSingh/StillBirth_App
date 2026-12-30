# Dataset build report

Written by `research/check_dataset.py` from the CDC files. Totals only; no records. 2024 is the test year, so it is only counted.

## Records read against the user guides

| File | Year | Read | Guide | Match | Invalid values |
|---|---|---|---|---|---|
| birth | 2018 | 3,801,534 | 3,801,534 | yes | 0 |
| birth | 2019 | 3,757,582 | 3,757,582 | yes | 0 |
| birth | 2020 | 3,619,826 | 3,619,826 | yes | 0 |
| birth | 2021 | 3,669,928 | 3,669,928 | yes | 0 |
| birth | 2022 | 3,676,029 | 3,676,029 | yes | 0 |
| birth | 2023 | 3,605,081 | 3,605,081 | yes | 0 |
| birth | 2024 | 3,638,436 | 3,638,436 | yes | 0 |
| fetal | 2018 | 47,676 | 47,676 | yes | 0 |
| fetal | 2019 | 46,007 | 46,007 | yes | 0 |
| fetal | 2020 | 41,816 | 41,816 | yes | 0 |
| fetal | 2021 | 42,428 | 42,428 | yes | 0 |
| fetal | 2022 | 40,113 | 40,113 | yes | 0 |
| fetal | 2023 | 39,574 | 39,574 | yes | 0 |
| fetal | 2024 | 35,648 | 35,648 | yes | 0 |

## Removed by each rule, and kept

Applied left to right: residents, then one baby, then 28 weeks or more.

| File | Year | Not US resident | Plurality unknown | Twins or more | Gestation unknown | Under 28 weeks | Kept |
|---|---|---|---|---|---|---|---|
| birth | 2018 | 9,822 | 0 | 127,061 | 2,448 | 19,706 | 3,642,497 |
| birth | 2019 | 10,042 | 0 | 123,577 | 2,347 | 19,343 | 3,602,273 |
| birth | 2020 | 6,179 | 0 | 115,312 | 2,420 | 18,456 | 3,477,459 |
| birth | 2021 | 5,636 | 0 | 117,094 | 2,906 | 18,665 | 3,525,627 |
| birth | 2022 | 8,271 | 0 | 117,378 | 2,639 | 18,575 | 3,529,166 |
| birth | 2023 | 9,064 | 0 | 113,046 | 2,589 | 18,475 | 3,461,907 |
| birth | 2024 | 9,502 | 0 | 111,783 | 4,371 | 18,376 | 3,494,404 |
| fetal | 2018 | 113 | 2,702 | 2,218 | 1,279 | 31,337 | 10,027 |
| fetal | 2019 | 131 | 2,416 | 2,078 | 1,178 | 30,544 | 9,660 |
| fetal | 2020 | 94 | 1,560 | 1,911 | 934 | 27,806 | 9,511 |
| fetal | 2021 | 99 | 1,212 | 2,073 | 1,236 | 28,100 | 9,708 |
| fetal | 2022 | 195 | 1,377 | 1,932 | 1,211 | 26,046 | 9,352 |
| fetal | 2023 | 117 | 1,222 | 2,020 | 967 | 26,274 | 8,974 |
| fetal | 2024 | 122 | 1,170 | 1,721 | 1,331 | 22,508 | 8,796 |

Of the fetal deaths with unknown plurality, 0 in 2018 to 2023 were at 28 weeks or more.

## Kept records, 2018 to 2023

| Year | Live births | Fetal deaths | Deaths per 1,000 |
|---|---|---|---|
| 2018 | 3,642,497 | 10,027 | 2.75 |
| 2019 | 3,602,273 | 9,660 | 2.67 |
| 2020 | 3,477,459 | 9,511 | 2.73 |
| 2021 | 3,525,627 | 9,708 | 2.75 |
| 2022 | 3,529,166 | 9,352 | 2.64 |
| 2023 | 3,461,907 | 8,974 | 2.59 |

## Who is in the data, 2018 to 2023

Among known values.

| Input | Live births | Fetal deaths |
|---|---|---|
| Age, mean years | 29.3 | 29.4 |
| Height, mean inches | 64.1 | 64.0 |
| BMI, mean | 27.5 | 29.0 |
| Smoked before pregnancy, % | 6.2 | 11.4 |
| No previous living child, % | 39.3 | 40.6 |
| Previous caesarean, % | 15.4 | 16.4 |
| Diabetes before pregnancy, % | 1.1 | 5.3 |
| Gestational diabetes, % | 7.6 | 7.5 |
| Long-term high blood pressure, % | 2.5 | 5.9 |
| Gestational hypertension, % | 8.4 | 10.1 |
| Assisted reproduction, % | 1.3 | 1.1 |

## Unknown rates against the guides (%)

All US residents; fetal deaths at 20 weeks or more.

| File | Item | Year | Guide | Built | Within 0.25 |
|---|---|---|---|---|---|
| birth | Height | 2018 | 0.5 | 0.5 | yes |
| birth | Height | 2019 | 0.5 | 0.5 | yes |
| birth | Height | 2020 | 0.4 | 0.5 | yes |
| birth | Height | 2021 | 0.5 | 0.5 | yes |
| birth | Height | 2022 | 0.5 | 0.5 | yes |
| birth | Height | 2023 | 0.5 | 0.6 | yes |
| birth | Smoked before pregnancy | 2018 | 0.4 | 0.5 | yes |
| birth | Smoked before pregnancy | 2019 | 0.5 | 0.5 | yes |
| birth | Smoked before pregnancy | 2020 | 0.4 | 0.4 | yes |
| birth | Smoked before pregnancy | 2021 | 0.4 | 0.4 | yes |
| birth | Smoked before pregnancy | 2022 | 0.4 | 0.4 | yes |
| birth | Smoked before pregnancy | 2023 | 0.4 | 0.4 | yes |
| fetal | Height | 2018 | 6.1 | 6.2 | yes |
| fetal | Height | 2019 | 5.9 | 5.9 | yes |
| fetal | Height | 2020 | 5.8 | 5.8 | yes |
| fetal | Height | 2021 | 5.9 | 6.1 | yes |
| fetal | Height | 2022 | 6.3 | 6.3 | yes |
| fetal | Height | 2023 | 6.5 | 6.5 | yes |
| fetal | Smoked before pregnancy | 2018 | 6.9 | 6.9 | yes |
| fetal | Smoked before pregnancy | 2019 | 8.1 | 8.0 | yes |
| fetal | Smoked before pregnancy | 2020 | 8.0 | 7.9 | yes |
| fetal | Smoked before pregnancy | 2021 | 8.0 | 8.0 | yes |
| fetal | Smoked before pregnancy | 2022 | 8.6 | 8.6 | yes |
| fetal | Smoked before pregnancy | 2023 | 8.9 | 9.1 | yes |

## Unknown at 28 weeks or more, one baby, 2018 to 2023 (%)

| Input | Live births | Fetal deaths |
|---|---|---|
| Height | 0.5 | 5.3 |
| BMI | 2.1 | 11.3 |
| Smoked before pregnancy | 0.4 | 7.6 |
| Previous live births | 0.1 | 3.1 |
| Months since last birth | 4.2 | 10.2 |
| Previous caesarean | 0.1 | 4.6 |
| Diabetes before pregnancy | 0.1 | 4.6 |
| Long-term high blood pressure | 0.1 | 4.6 |
| Assisted reproduction | 0.2 | 4.7 |
| Smoked in 1st trimester | 0.4 | 7.6 |
| Smoked in 2nd trimester | 0.4 | 7.6 |
| Gestational diabetes | 0.1 | 4.6 |
| Gestational hypertension | 0.1 | 4.6 |

## History fields by outcome, 2018 to 2023 (%)

| Check | Live births | Fetal deaths |
|---|---|---|
| No living child, yet previous caesarean | 0.19 | 0.56 |
| No living child, yet a date for a last live birth | 0.37 | 0.60 |
| Living child, interval of 0 to 3 months | 0.00 | 0.00 |
| A previous child who died | 1.10 | 12.57 |

Previous child who died, by year (%):

| Year | Live births | Fetal deaths |
|---|---|---|
| 2018 | 1.12 | 13.81 |
| 2019 | 1.14 | 12.28 |
| 2020 | 1.09 | 12.41 |
| 2021 | 1.08 | 12.48 |
| 2022 | 1.09 | 12.68 |
| 2023 | 1.09 | 11.65 |
