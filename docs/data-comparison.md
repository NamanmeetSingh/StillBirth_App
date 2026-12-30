# US birth and fetal death files compared

Written 31 December 2026 from the NCHS user guides for data years 2018 to 2024. **No records were downloaded**, so this is what the documents say, not what the data contains.

Guides: [birth files](https://ftp.cdc.gov/pub/Health_Statistics/nchs/Dataset_Documentation/DVS/natality/) · [fetal death files](https://ftp.cdc.gov/pub/Health_Statistics/nchs/Dataset_Documentation/DVS/fetaldeath/)

## Verdict

- Every planned input has a field in both files in all seven years.
- "Unknown" is far more common for fetal deaths, so a missing value on its own hints at the answer.
- "Previous child deaths" is unreliable and should be dropped.
- Diagnoses made during pregnancy have no date.

## Shared fields

| Input | Birth field | Fetal death field | Unknown |
|---|---|---|---|
| Mother's age | `MAGER` | `MAGER` | filled in by NCHS |
| Height | `M_Ht_In` | `M_Ht_In` | 99 |
| Weight before pregnancy | `PWgt_R` | `PWgt_R` | 999 |
| BMI before pregnancy | `BMI` | `BMI` | 99.9 |
| Cigarettes: before, 1st and 2nd trimester | `CIG_0` `CIG_1` `CIG_2` | same | 99 |
| Previous live births still living | `PRIORLIVE` | `PRIORLIVE` | 99 |
| Months since last live birth | `ILLB_R` | `ILLB_R` | 999 (888 = no earlier birth, 000-003 = same delivery) |
| Previous caesarean | `RF_CESAR` | `RF_CESAR` | U |
| Diabetes before pregnancy | `RF_PDIAB` | `RF_DIAB` | U |
| Gestational diabetes | `RF_GDIAB` | `RF_GEST` | U |
| Long-term high blood pressure | `RF_PHYPE` | `RF_PHYP` | U |
| Gestational hypertension or pre-eclampsia | `RF_GHYPE` | `RF_GHYP` | U |
| Eclampsia | `RF_EHYPE` | `RF_ECLAM` | U |
| Infertility treatment | `RF_INFTR` | `RF_INFTR` | U |
| Number of babies | `DPLURAL` | `DPLURAL` | |
| Weeks of gestation (obstetric estimate) | `OEGest_Comb` | `OEGest_Comb` | 99 |

The numeric unknown codes are the same from 2018 to 2024. The Y/N/U codes were read in the 2024 guides only. Areas that do not report an item leave it blank, so treat blanks as missing too. Column positions differ between the two files: a build script needs each file's own layout.

## How often items are unknown (%)

Fetal deaths here means all deaths at 20 weeks or more.

| Item | 2018 births | 2018 fetal | 2024 births | 2024 fetal |
|---|---|---|---|---|
| Height | 0.5 | 6.1 | 0.6 | 6.4 |
| Weight before pregnancy | 2.0 | 11.3 | 2.1 | 12.2 |
| Smoking | 0.4 | 6.9 | 0.5 | 9.0 |
| Risk factors (diabetes, hypertension, caesarean, infertility) | 0.1 | 4.6 | 0.2 | 5.0 |
| Time since last birth | 3.2 | 11.9 | 2.9 | 11.9 |
| Live birth order | 0.3 | 4.8 | 0.4 | 6.0 |

The guide says unknowns are more common for earlier deaths, so the figures at 28 weeks or more should be lower. Only the records will show by how much.

## In one file only, so not usable as inputs

- **Births only:** previous preterm birth, other previous pregnancy outcomes, number of prenatal visits, weight gain, marital status, father's race and education, payment source, congenital anomalies.
- **Fetal deaths only:** estimated time of death, autopsy, cause of death (not stated for 32% in 2024).
- **In neither:** previous stillbirth.

## Traps

1. **Previous child deaths (`PRIORDEAD`).** The guides say some records counted the current fetal death as an earlier child who died: Florida in 2022 and 2023; Florida, Illinois, Indiana and Nebraska in 2024. The public files do not say which state a record is from, so these cannot be removed. Drop `PRIORDEAD` and live birth order, which counts it. Check `ILLB_R` in the records for the same fault. The records, checked later, show the gap in every year from 2018: see the [build report](dataset-report.md).
2. **No diagnosis dates.** Gestational diabetes and hypertension are recorded as yes, no or unknown for the whole pregnancy. A longer pregnancy has more time to be diagnosed, and a prediction made at 28 weeks would be using later information. Define two tasks: at the first visit (history only), and with pregnancy diagnoses added, reported as undated.
3. **Congenital anomalies** have their own fields for births only. For fetal deaths they appear only as a cause of death, often missing. Excluding them would treat the two groups differently, so keep them and say so.
4. **Deaths during labour** can be identified (`ESTOFD`), but some areas do not report it. Keep all deaths in the main analysis and repeat it on deaths known to be before labour.
5. **No geography.** The public files carry no state, so the only split available is by year.

## Size

In 2024: 3,628,934 births, and 19,837 fetal deaths at 20 weeks or more to US residents, of which 9,274 were at 28 weeks or more (125 had no gestation). These counts include twins and more.

## Not checked

- Anything in the records themselves.
- Whether the wording of each definition changed between years.
