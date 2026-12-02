# Data: social jetlag and depression (NHANES 2021–2023)

## Description

The National Health and Nutrition Examination Survey (NHANES) is a nationally representative CDC survey
that combines interviews, physical examinations and laboratory tests. We use the August 2021–August 2023
cycle (files with suffix `_L`), downloaded with `nhanesA::nhanes(<file>, translated = FALSE)` and joined
on `SEQN`.

`scripts/data_cleaning.Rmd` builds two files (CSV, git-ignored):
- `data/sjl_dep.csv`: 5,064 adults × 35 columns: `id` (the CDC respondent ID `SEQN`), the treatment
  (binary and in hours), the outcome, 30 candidate covariates and average sleep hours. Incomplete
  covariates are kept as `NA`.
- `data/sjl_dep_complete.csv`: the 4,307 rows (85%) with all 30 covariates. **The analysis uses this
  file.**

Raw downloads are cached in `data/raw_sjl.csv` (re-downloaded automatically when an item is added).
Exploratory outputs are in `results/eda/`: `missingness.csv` (all 5,064), and on the complete cases
`table1.csv` (by treatment group), `balance_raw.csv` (unadjusted ASMD with `std.diff`), `cor_A_Y.csv`,
histograms and a box plot.

**Sample.** DEMO_L 11,933 → MEC examined (`RIDSTATR == 2`) 8,860 → age ≥ 20 6,064 → not pregnant
(`RIDEXPRG != 1`) 6,023 → social jetlag observed 5,885 → PHQ-9 complete 5,064 → all 30 covariates
observed 4,307. Age ≥ 20 because `DMDEDUC2` and `MCQ160L` are asked of adults 20+ only.

**Missing data** (in the 5,064): `income_poverty_ratio` 11.8%, `food_insecure` 6.3%, all other columns
≤ 1%. Survey weights are not used: the estimand is the in-sample ACE.

## Variables

### 1. Data dictionary

**Coding.**
- Binary variables are 0/1 integers (1 = yes); the column name says what 1 means.
- Multi-level categorical variables are factors written to the CSV as text labels. After `read.csv()`,
  re-create them with `factor(x, levels = ...)` using these levels (first level = reference):
  - gender: Male, Female
  - race: NH White, Mexican American, Other Hispanic, NH Black, NH Asian, Other/multiracial
  - education: Less than high school, High school/GED, Some college or more
  - season: Nov-Apr, May-Oct
  - work_status: Working, Retired, Student, Homemaker, Unable to work, Other/looking for work
  - smoking_status: Never, Former, Current
- NHANES refused / don't-know codes are `NA`. The codes differ by variable and are given in the table
  (yes/no items: 7/9 unless stated).

**Data dictionary.** "Summary" is over all 5,064 rows and "Complete cases" over the 4,307 rows of
`sjl_dep_complete.csv` (no `NA`): % with value 1 for binary columns, counts for factors (same order as
in Summary), median [min–max] for numeric columns. Codes were checked in the CDC 2021–23 codebooks.

| Column | Description | Type / values | NHANES source → derivation | Summary | % NA | Complete cases |
|---|---|---|---|---|---|---|
| **ID** | | | | | | |
| `id` | respondent ID | integer | `SEQN` (real CDC identifier) | — | 0 | — |
| **Treatment** | | | | | | |
| `sjl_ge1h` | social jetlag ≥ 1 h (**treatment A**) | binary | `sjl_hours` ≥ 1 (Roenneberg et al. 2012) | 39.7% | 0 | 40.2% |
| `sjl_hours` | social jetlag: \|weekend mid-sleep − weekday mid-sleep\| on the 24-h clock (Wittmann et al. 2006) | hours, 0–12 | SLQ_L: mid-sleep = (bedtime + sleep hours / 2) mod 24, weekdays `SLQ300` + `SLD012`, weekends `SLQ320` + `SLD013`; circular difference. Clock times "77777"/"99999"/blank → NA | 0.5 [0–12], mean 0.92 | 0 | 0.5 [0–11.5], mean 0.92 |
| **Outcome** | | | | | | |
| `phq9_score` | PHQ-9 total (**main outcome Y**) | 0–27 | DPQ_L: sum of `DPQ010`–`DPQ090` (each 0–3; 7/9 → NA); NA if any item missing | 2 [0–26], mean 3.96 | 0 | 2 [0–26], mean 3.99 |
| **Demographics** | | | | | | |
| `age` | age at screening | years, 20–80 (80 = 80+) | DEMO_L `RIDAGEYR` | 58 [20–80] | 0 | 57 [20–80] |
| `gender` | sex | factor, 2 levels | `RIAGENDR` 1 Male, 2 Female | Male 2,308; Female 2,756 | 0 | Male 1,951; Female 2,356 |
| `race` | race / Hispanic origin | factor, 6 levels | `RIDRETH3` 3 NH White, 1 Mexican American, 2 Other Hispanic, 4 NH Black, 6 NH Asian, 7 Other/multiracial | NH White 3,143; Mex. Am. 320; Oth. Hisp. 481; NH Black 565; NH Asian 227; Other 328 | 0 | NH White 2,737; Mex. Am. 255; Oth. Hisp. 386; NH Black 457; NH Asian 193; Other 279 |
| `education` | highest education | factor, 3 levels | `DMDEDUC2` 1–2 Less than high school, 3 High school/GED, 4–5 Some college or more; 7/9 → NA | 518; 1,024; 3,520 | 0 | 410; 849; 3,048 |
| `married` | married or living with partner | binary | `DMDMARTZ` == 1 (2 widowed/divorced/separated, 3 never married → 0); 77/99 → NA | 54.5% | 0.1 | 55.0% |
| `household_size` | people in household | integer, 1–7 (7 = 7+) | `DMDHHSIZ` | 2 [1–7] | 0 | 2 [1–7] |
| `born_us` | born in the 50 states or DC | binary | `DMDBORN4` 1 → 1, 2 → 0; 77/99 → NA | 82.1% | 0 | 82.9% |
| `veteran` | ever served on active duty | binary | `DMQMILIZ` 1 → 1, 2 → 0 | 9.0% | 0 | 9.0% |
| `season` | six-month exam period | factor, 2 levels | `RIDEXMON` 1 Nov-Apr, 2 May-Oct | 2,350; 2,714 | 0 | 2,006; 2,301 |
| **Socioeconomic** | | | | | | |
| `income_poverty_ratio` | family income-to-poverty ratio | 0–5 (5 = 5+) | `INDFMPIR` | 3.04 [0–5] | **11.8** | 3.09 [0–5] |
| `insured` | any health insurance | binary | HIQ_L `HIQ011` 1 → 1, 2 → 0 | 92.6% | 0.1 | 93.2% |
| `food_insecure` | low / very low adult food security | binary | FSQ_L `FSDAD` 3–4 → 1, 1–2 (full / marginal) → 0 | 17.6% | **6.3** | 17.4% |
| `routine_care` | has a usual place for health care | binary | HUQ_L `HUQ030` 1 or 3 (one / more than one place) → 1, 2 → 0 | 88.9% | 0 | 89.4% |
| **Work schedule** | | | | | | |
| `work_status` | work last week, or main reason for not working | factor, 6 levels | OCQ_L `OCD150` 1–2 (working / job but not at work) → Working, 3 (looking) → Other/looking for work; if 4 (not working), `OCQ383` 3 Retired, 2 Student, 1 Homemaker, 4 Unable to work (health / disabled), 5–7 Other/looking for work | Working 2,822; Retired 1,298; Student 42; Homemaker 158; Unable 405; Other 337 | 0 | Working 2,429; Retired 1,088; Student 37; Homemaker 124; Unable 346; Other 283 |
| `hours_worked` | hours worked last week | 0–80 (80 = 80+) | `OCQ180` if `OCD150` = 1; 0 if `OCD150` 2–4 (did not work last week); 77777/99999 → NA | 12 [0–80] | 0.1 | 15 [0–80] |
| `full_time` | usually works ≥ 35 h/week | binary | 1 if `OCQ180` ≥ 35 or `OCQ210` = 1; 0 if `OCQ210` = 2 or not working (`OCD150` 3–4) | 45.2% | 0 | 45.9% |
| `days_worked_wk` | usual days worked per week | integer, 0–7 | `OCQ215` if `OCD150` 1–2; 0 if `OCD150` 3–4; 77/99 → NA | 4 [0–7] | 0.1 | 4 [0–7] |
| **Health behaviours** | | | | | | |
| `smoking_status` | cigarette smoking | factor, 3 levels | SMQ_L `SMQ020` = 2 (< 100 cigarettes) → Never; `SMQ040` = 3 → Former; `SMQ040` 1–2 → Current | 2,970; 1,353; 734 | 0.1 | 2,516; 1,152; 639 |
| `drinks_per_week` | alcoholic drinks per week | ≥ 0, right-skewed | ALQ_L: drinking days/yr (from `ALQ121` code: 1 → 365, 2 → 300, 3 → 182, 4 → 104, 5 → 52, 6 → 30, 7 → 12, 8 → 9, 9 → 4.5, 10 → 1.5) × `ALQ130` drinks/day / 52; 0 if `ALQ111` = 2 or `ALQ121` = 0. `ALQ121` 77/99, `ALQ130` 777/999 → NA (7 and 9 are valid `ALQ121` codes) | 0.46 [0–105] | 1.0 | 0.46 [0–105] |
| `mvpa_min_per_week` | leisure-time moderate + 2 × vigorous minutes per week | ≥ 0, right-skewed | PAQ_L: frequency `PAD790Q/U`, `PAD810Q/U` → times/week (D × 7, W, M / 4.345, Y / 52.18) × minutes `PAD800`, `PAD820`; frequency 0 → 0; 7777/9999 → NA | 180 [0–13,920] | 0.9 | 180 [0–8,640] |
| `sedentary_min` | minutes sitting on a typical day | 0–1,380 | `PAD680`; 7777/9999 → NA | 360 [0–1,380] | 0.5 | 360 [0–1,380] |
| **Chronic conditions** (ever told by a doctor; 1 → 1, 2 → 0; 7/9 → NA) | | | | | | |
| `cardiovascular_disease` | CHF, coronary heart disease, angina, heart attack or stroke | binary | MCQ_L: 1 if any of `MCQ160B`–`MCQ160F` = 1 | 12.1% | 0.3 | 11.7% |
| `hypertension` | diagnosed, on BP medication, or measured BP ≥ 130/80 | binary | BPQ_L `BPQ020`, `BPQ150`; BPXO_L mean of `BPXOSY1–3` / `BPXODI1–3`. 1 if any criterion is met; 0 if none is met and at least one was observed | 56.7% | 0 | 56.7% |
| `diabetes` | told diabetes (self-report only; no lab file) | binary | DIQ_L `DIQ010` 1 → 1, 2 or 3 (borderline) → 0 | 13.6% | 0 | 13.4% |
| `cancer` | ever told cancer or malignancy | binary | `MCQ220` | 15.3% | 0.1 | 15.6% |
| `copd` | COPD, emphysema or chronic bronchitis | binary | `MCQ160P` | 7.2% | 0.1 | 7.1% |
| `arthritis` | arthritis | binary | `MCQ160A` | 34.4% | 0.2 | 34.5% |
| `asthma` | ever told asthma | binary | `MCQ010` | 18.5% | 0.1 | 18.2% |
| `thyroid` | thyroid problem | binary | `MCQ160M` | 14.1% | 0.1 | 14.4% |
| `liver_condition` | any liver condition | binary | `MCQ160L` | 5.9% | 0.1 | 6.2% |
| **Not a covariate** | | | | | | |
| `sleep_hours_avg` | average nightly sleep, (5 × weekday + 2 × weekend) / 7 | hours, 3–14 | SLQ_L `SLD012`, `SLD013` | 8 [3–14] | 0 | 8 [3–14] |

The 30 candidate covariates are the columns from `age` to `liver_condition`. `sleep_hours_avg` is a
possible mediator and is not adjusted for; BMI and waist (mediators) are not in the file. 4,307 of the
5,064 rows (85%) have all 30 covariates. In the complete cases, unadjusted balance by treatment group is
in `results/eda/table1.csv` and `results/eda/balance_raw.csv` (14 of 46 covariate terms have ASMD ≥ 0.2,
led by retired, age and the work variables).

Caveats on the treatment: NHANES asks about weekdays vs weekends (not workdays vs free days) and "the
time you usually go to sleep" (not sleep onset); weekend catch-up sleep is not corrected for.

### 2. Source files

| File | Component | What we use it for |
|---|---|---|
| `DEMO_L` | Demographics | age, sex, race, education, marital status, household size, birthplace, veteran status, exam season, income-to-poverty ratio |
| `SLQ_L` | Questionnaire | usual bedtimes and sleep hours, weekdays vs weekends |
| `DPQ_L` | Questionnaire | PHQ-9 items |
| `OCQ_L` | Questionnaire | work last week (`OCD150`), hours (`OCQ180`, `OCQ210`), days per week (`OCQ215`), reason not working (`OCQ383`) |
| `HIQ_L` | Questionnaire | health insurance |
| `FSQ_L` | Questionnaire | adult food security (`FSDAD`) |
| `HUQ_L` | Questionnaire | usual place for health care (`HUQ030`) |
| `SMQ_L` | Questionnaire | smoking |
| `ALQ_L` | Questionnaire | alcohol |
| `PAQ_L` | Questionnaire | leisure-time activity, sitting time |
| `MCQ_L` | Questionnaire | medical history (CVD, cancer, COPD, arthritis, asthma, thyroid, liver) |
| `DIQ_L` | Questionnaire | diabetes diagnosis |
| `BPQ_L` | Questionnaire | hypertension diagnosis / medication |
| `BPXO_L` | Exam | measured blood pressure (3 oscillometric readings) |

### 3. Missing-value codes

Refused / don't know → `NA`, recoded per variable: 7/9 (yes/no items, PHQ items, education,
`DMQMILIZ`), 77/99 (`DMDMARTZ`, `DMDBORN4`, `ALQ121`, `OCQ215`), 777/999 (`ALQ130`), 7777/9999 (PAQ
minutes/frequencies, `PAD680`), 77777/99999 (`OCQ180`; SLQ clock times, stored as text).
**Exception:** 7 and 9 are valid categories of `ALQ121`.

## Citation

```
@misc{nhanes2021_23,
  author       = {{Centers for Disease Control and Prevention (CDC)} and
                  {National Center for Health Statistics (NCHS)}},
  title        = {National Health and Nutrition Examination Survey Data,
                  August 2021--August 2023},
  howpublished = {Hyattsville, MD: U.S. Department of Health and Human Services,
                  Centers for Disease Control and Prevention},
  year         = {2024},
  url          = {https://wwwn.cdc.gov/nchs/nhanes/continuousnhanes/default.aspx?Cycle=2021-2023},
  note         = {Accessed: 2026-11-27}
}

@article{ale2024nhanesA,
  author  = {Ale, Laha and Gentleman, Robert and Sonmez, Teresa Filshtein and
             Sarkar, Deepayan and Endres, Christopher},
  title   = {{nhanesA}: achieving transparency and reproducibility in {NHANES} research},
  journal = {Database},
  volume  = {2024},
  pages   = {baae028},
  year    = {2024},
  doi     = {10.1093/database/baae028}
}
```