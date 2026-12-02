# NHANES (2021-2023 cycle)


## Description

The National Health and Nutrition Examination Survey (NHANES) is a nationally representative survey conducted by the CDC’s National Center for Health Statistics. It combines interviews, physical examinations, and laboratory tests to assess the health and nutritional status of adults and children in the United States. NHANES data are used extensively in epidemiological research, public health policy, and clinical practice
guidelines.

The processed dataset for our question (social jetlag → PHQ-9 score) merges 14 NHANES 2021–2023 files
(DEMO, SLQ, DPQ, OCQ, HIQ, FSQ, HUQ, SMQ, ALQ, PAQ, MCQ, DIQ, BPQ, BPXO) into a single table of 5,064
adults aged 20–80 (80 = 80+), with 35 columns: the participant id, the treatment (binary and in hours), the outcome,
30 candidate covariates (demographics, socioeconomic status, work schedule, health behaviours and
chronic conditions) and average sleep hours. The
dataset keeps the real CDC respondent identifiers (SEQN, saved as `id`).

Missing data: `income_poverty_ratio` 11.8%, `food_insecure` 6.3%, all other columns ≤ 1%
(`results/eda/missingness.csv`). The build keeps
incomplete cases; missing data are handled in the analysis (see `doc/method.md`). The analysis keeps the
4,307 complete cases (85%) and saves them as `data/sjl_dep_complete.csv`, written by `scripts/analysis.Rmd`,
not by the build.



## Variable Description

Variables are built in `scripts/data_cleaning.Rmd` (the only build file). §0 is the complete data
dictionary of the **SJL → depression dataset** (`data/sjl_dep.csv`). Sections 1–5 are reference notes
for variables we considered for other questions (diet, liver, labs) and that are **not** in
`sjl_dep.csv`; they are kept for porting into a new question section. All files are from the
Aug 2021–Aug 2023 cycle (suffix `_L`), pulled with `nhanesA::nhanes(<file>, translated = FALSE)` and
joined on `SEQN`.

### 0. SJL → depression dataset (`data/sjl_dep.csv`, 5,064 × 35)

Files (14): DEMO_L, SLQ_L, DPQ_L, OCQ_L, HIQ_L, FSQ_L, HUQ_L, SMQ_L, ALQ_L, PAQ_L, MCQ_L, DIQ_L,
BPQ_L, BPXO_L. The single output is `data/sjl_dep.csv`; the raw downloads are cached in
`data/raw_sjl.csv` (re-downloaded automatically when an item is added). Each variable is built under its
final name, and every raw NHANES item is listed in one place (`nhanes_items`). Exploratory outputs are in
`results/eda/` (`missingness.csv`, `table1.csv`, `cor_A_Y.csv`, histograms and a box plot).

**Sample** (one row per participant): DEMO_L 11,933 → MEC examined (`RIDSTATR == 2`) 8,860 → age ≥ 20
6,064 → not pregnant (`RIDEXPRG != 1`) 6,023 → social jetlag observed 5,885 → PHQ-9 complete 5,064.
Covariates are not used to filter: incomplete covariates are kept as `NA`.

**Survey design.** `SDMVPSU`, `SDMVSTRA` and `WTMEC2YR` are not in the file (group decision
2026-11-29): the estimand is the sample ATE, with no survey-weighted analysis.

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

**Data dictionary.** "Summary" is over the 5,064 rows: % with value 1 for binary columns, counts for
factors, median [min–max] for numeric columns. Codes were checked in the CDC 2021–23 codebooks.

| Column | Description | Type / values | NHANES source → derivation | Summary | % NA |
|---|---|---|---|---|---|
| **ID** | | | | | |
| `id` | respondent ID | integer | `SEQN` (real CDC identifier) | — | 0 |
| **Treatment** | | | | | |
| `sjl_ge1h` | social jetlag ≥ 1 h (**treatment A**) | binary | `sjl_hours` ≥ 1 (Roenneberg et al. 2012) | 39.7% | 0 |
| `sjl_hours` | social jetlag: \|weekend mid-sleep − weekday mid-sleep\| on the 24-h clock (Wittmann et al. 2006) | hours, 0–12 | SLQ_L: mid-sleep = (bedtime + sleep hours / 2) mod 24, weekdays `SLQ300` + `SLD012`, weekends `SLQ320` + `SLD013`; circular difference. Clock times "77777"/"99999"/blank → NA | 0.5 [0–12], mean 0.92 | 0 |
| **Outcome** | | | | | |
| `phq9_score` | PHQ-9 total (**main outcome Y**) | 0–27 | DPQ_L: sum of `DPQ010`–`DPQ090` (each 0–3; 7/9 → NA); NA if any item missing | 2 [0–26], mean 3.96 | 0 |
| **Demographics** | | | | | |
| `age` | age at screening | years, 20–80 (80 = 80+) | DEMO_L `RIDAGEYR` | 58 [20–80] | 0 |
| `gender` | sex | factor, 2 levels | `RIAGENDR` 1 Male, 2 Female | Male 2,308; Female 2,756 | 0 |
| `race` | race / Hispanic origin | factor, 6 levels | `RIDRETH3` 3 NH White, 1 Mexican American, 2 Other Hispanic, 4 NH Black, 6 NH Asian, 7 Other/multiracial | NH White 3,143; Mex. Am. 320; Oth. Hisp. 481; NH Black 565; NH Asian 227; Other 328 | 0 |
| `education` | highest education | factor, 3 levels | `DMDEDUC2` 1–2 Less than high school, 3 High school/GED, 4–5 Some college or more; 7/9 → NA | 518; 1,024; 3,520 | 0 |
| `married` | married or living with partner | binary | `DMDMARTZ` == 1 (2 widowed/divorced/separated, 3 never married → 0); 77/99 → NA | 54.5% | 0.1 |
| `household_size` | people in household | integer, 1–7 (7 = 7+) | `DMDHHSIZ` | 2 [1–7] | 0 |
| `born_us` | born in the 50 states or DC | binary | `DMDBORN4` 1 → 1, 2 → 0; 77/99 → NA | 82.1% | 0 |
| `veteran` | ever served on active duty | binary | `DMQMILIZ` 1 → 1, 2 → 0 | 9.0% | 0 |
| `season` | six-month exam period | factor, 2 levels | `RIDEXMON` 1 Nov-Apr, 2 May-Oct | 2,350; 2,714 | 0 |
| **Socioeconomic** | | | | | |
| `income_poverty_ratio` | family income-to-poverty ratio | 0–5 (5 = 5+) | `INDFMPIR` | 3.04 [0–5] | **11.8** |
| `insured` | any health insurance | binary | HIQ_L `HIQ011` 1 → 1, 2 → 0 | 92.6% | 0.1 |
| `food_insecure` | low / very low adult food security | binary | FSQ_L `FSDAD` 3–4 → 1, 1–2 (full / marginal) → 0 | 17.6% | **6.3** |
| `routine_care` | has a usual place for health care | binary | HUQ_L `HUQ030` 1 or 3 (one / more than one place) → 1, 2 → 0 | 88.9% | 0 |
| **Work schedule** | | | | | |
| `work_status` | work last week, or main reason for not working | factor, 6 levels | OCQ_L `OCD150` 1–2 (working / job but not at work) → Working, 3 (looking) → Other/looking for work; if 4 (not working), `OCQ383` 3 Retired, 2 Student, 1 Homemaker, 4 Unable to work (health / disabled), 5–7 Other/looking for work | Working 2,822; Retired 1,298; Student 42; Homemaker 158; Unable 405; Other 337 | 0 |
| `hours_worked` | hours worked last week | 0–80 (80 = 80+) | `OCQ180` if `OCD150` = 1; 0 if `OCD150` 2–4 (did not work last week); 77777/99999 → NA | 12 [0–80] | 0.1 |
| `full_time` | usually works ≥ 35 h/week | binary | 1 if `OCQ180` ≥ 35 or `OCQ210` = 1; 0 if `OCQ210` = 2 or not working (`OCD150` 3–4) | 45.2% | 0 |
| `days_worked_wk` | usual days worked per week | integer, 0–7 | `OCQ215` if `OCD150` 1–2; 0 if `OCD150` 3–4; 77/99 → NA | 4 [0–7] | 0.1 |
| **Health behaviours** | | | | | |
| `smoking_status` | cigarette smoking | factor, 3 levels | SMQ_L `SMQ020` = 2 (< 100 cigarettes) → Never; `SMQ040` = 3 → Former; `SMQ040` 1–2 → Current | 2,970; 1,353; 734 | 0.1 |
| `drinks_per_week` | alcoholic drinks per week | ≥ 0, right-skewed | ALQ_L: drinking days/yr (from `ALQ121` code: 1 → 365, 2 → 300, 3 → 182, 4 → 104, 5 → 52, 6 → 30, 7 → 12, 8 → 9, 9 → 4.5, 10 → 1.5) × `ALQ130` drinks/day / 52; 0 if `ALQ111` = 2 or `ALQ121` = 0. `ALQ121` 77/99, `ALQ130` 777/999 → NA (7 and 9 are valid `ALQ121` codes) | 0.46 [0–105] | 1.0 |
| `mvpa_min_per_week` | leisure-time moderate + 2 × vigorous minutes per week | ≥ 0, right-skewed | PAQ_L: frequency `PAD790Q/U`, `PAD810Q/U` → times/week (D × 7, W, M / 4.345, Y / 52.18) × minutes `PAD800`, `PAD820`; frequency 0 → 0; 7777/9999 → NA | 180 [0–13,920] | 0.9 |
| `sedentary_min` | minutes sitting on a typical day | 0–1,380 | `PAD680`; 7777/9999 → NA | 360 [0–1,380] | 0.5 |
| **Chronic conditions** (ever told by a doctor; 1 → 1, 2 → 0; 7/9 → NA) | | | | | |
| `cardiovascular_disease` | CHF, coronary heart disease, angina, heart attack or stroke | binary | MCQ_L: 1 if any of `MCQ160B`–`MCQ160F` = 1 | 12.1% | 0.3 |
| `hypertension` | diagnosed, on BP medication, or measured BP ≥ 130/80 | binary | BPQ_L `BPQ020`, `BPQ150`; BPXO_L mean of `BPXOSY1–3` / `BPXODI1–3`. 1 if any criterion is met; 0 if none is met and at least one was observed | 56.7% | 0 |
| `diabetes` | told diabetes (self-report only; no lab file) | binary | DIQ_L `DIQ010` 1 → 1, 2 or 3 (borderline) → 0 | 13.6% | 0 |
| `cancer` | ever told cancer or malignancy | binary | `MCQ220` | 15.3% | 0.1 |
| `copd` | COPD, emphysema or chronic bronchitis | binary | `MCQ160P` | 7.2% | 0.1 |
| `arthritis` | arthritis | binary | `MCQ160A` | 34.4% | 0.2 |
| `asthma` | ever told asthma | binary | `MCQ010` | 18.5% | 0.1 |
| `thyroid` | thyroid problem | binary | `MCQ160M` | 14.1% | 0.1 |
| `liver_condition` | any liver condition | binary | `MCQ160L` | 5.9% | 0.1 |
| **Not a covariate** | | | | | |
| `sleep_hours_avg` | average nightly sleep, (5 × weekday + 2 × weekend) / 7 | hours, 3–14 | SLQ_L `SLD012`, `SLD013` | 8 [3–14] | 0 |

The 30 candidate covariates are the columns from `age` to `liver_condition`. `sleep_hours_avg` is a
possible mediator and is not adjusted for; BMI and waist (mediators) are not in the file. 4,307 of the
5,064 rows (85%) have all 30 covariates. Unadjusted balance by treatment group is in
`results/eda/table1.csv`.

Caveats on the treatment: NHANES asks about weekdays vs weekends (not workdays vs free days) and "the
time you usually go to sleep" (not sleep onset); weekend catch-up sleep is not corrected for.

### 1. Source files

Files marked ✓ are used in `sjl_dep.csv`; the others are reference only.

| File | SJL | Component | What we use it for | Sample / weight |
|---|---|---|---|---|
| `DEMO_L` | ✓ | Demographics | age, sex, race, education, marital status, household size, birthplace, veteran status, exam season, income; design variables and weights (not used in SJL) | everyone |
| `SLQ_L` | ✓ | Questionnaire | usual bedtimes and sleep hours, weekdays vs weekends | interview, age 16+ |
| `DPQ_L` | ✓ | Questionnaire | PHQ-9 depression items | interview, age 18+ in public file |
| `OCQ_L` | ✓ | Questionnaire | work last week (`OCD150`), hours (`OCQ180`, `OCQ210`), days per week (`OCQ215`), reason not working (`OCQ383`) | interview |
| `HIQ_L` | ✓ | Questionnaire | health insurance | interview |
| `FSQ_L` | ✓ | Questionnaire | adult food security (`FSDAD`) | interview (household-level) |
| `HUQ_L` | ✓ | Questionnaire | usual place for health care (`HUQ030`) | interview |
| `SMQ_L` | ✓ | Questionnaire | smoking | interview |
| `ALQ_L` | ✓ | Questionnaire | alcohol | interview |
| `PAQ_L` | ✓ | Questionnaire | leisure-time activity, sitting time | interview |
| `MCQ_L` | ✓ | Questionnaire | medical history (CVD, cancer, COPD, arthritis, asthma, thyroid, liver) | interview |
| `DIQ_L` | ✓ | Questionnaire | diabetes diagnosis | interview |
| `BPQ_L` | ✓ | Questionnaire | hypertension diagnosis / medication | interview |
| `BPXO_L` | ✓ | Exam | measured blood pressure (3 oscillometric readings) | MEC exam |
| `BMX_L` | | Exam | BMI, waist | MEC exam → `WTMEC2YR` |
| `LUX_L` | | Exam | liver elastography: CAP (fat), LSM (stiffness) | MEC exam, age 12+ |
| `GHB_L` | | Lab | HbA1c; carries `WTPH2YR` | blood → `WTPH2YR` |
| `HSCRP_L` | | Lab | hs-CRP | blood → `WTPH2YR` |
| `DR1TOT_L`, `DR2TOT_L` | | Diet | total caffeine & energy per day; recall status; diet weights | both recalls → `WTDR2D` |
| `DR1IFF_L`, `DR2IFF_L` | | Diet | one row per food item: food code, grams, caffeine, eating time | both recalls → `WTDR2D` |
| `DRXFCD_L` | | Diet | food code descriptions (to identify coffee / decaf / tea) | lookup table |

### 2. Survey design and which weight to use

Not used in the SJL → depression analysis (sample ATE, see §0). For other questions:

| Variable | Source | Use when the analysis involves… |
|---|---|---|
| `SDMVPSU`, `SDMVSTRA` | `DEMO_L` | always (variance estimation) |
| `WTMEC2YR` | `DEMO_L` | exam/questionnaire variables only (e.g. PA → CAP) |
| `WTPH2YR` | lab files (from `GHB_L`) | **any blood analyte** (HbA1c, hs-CRP, CBC, biochemistry, hormones, cotinine) — CDC: "The phlebotomy weight should be used for analyses that use variables derived from blood analytes." |
| `WTSAF2YR` | `GLU_L` / `INS_L` / `TRIGLY_L` | fasting-subsample analytes (glucose, insulin, triglycerides, HOMA-IR, TyG); not yet pulled |
| `WTDR2D` | `DR1TOT_L` | any dietary exposure using both 24-h recalls (caffeine, coffee) |

Rule: use the weight of the **smallest subsample** among the variables in the analysis.

### 3. Missing-value codes and sample restrictions

- Refused / don't know → `NA`, recoded per variable: 7/9 (yes/no items, PHQ items, education,
  `DMQMILIZ`), 77/99 (`DMDMARTZ`, `DMDBORN4`, `ALQ121`, `OCQ215`), 777/999 (`ALQ130`),
  7777/9999 (PAQ minutes/frequencies, `PAD680`), 77777/99999 (`OCQ180`; SLQ clock times, stored as
  text). **Exception:** 7 and 9 are valid categories of `ALQ121`.
- Shared sample: age ≥ 20 (`DMDEDUC2`, `MCQ160L` asked of 20+), MEC-examined (`RIDSTATR == 2`),
  not pregnant (`RIDEXPRG != 1`). Each question then requires its own treatment and outcome to be
  observed (SJL: `sjl_hours` and `phq9_score`). No complete-case filtering on covariates.

### 4. Other variables considered (not in `sjl_dep.csv`)

Role key: **C** = confounder candidate, **M** = possible mediator, **E** = exposure, **O** = outcome,
**S** = sample/sensitivity. Variables already in `sjl_dep.csv` are documented in §0 only.

#### Lifestyle
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `heavy_drink` | > 7/wk (women), > 14/wk (men) | binary | from `drinks_per_week` | C / S |
| `kcal` | mean energy intake, 2 recalls | kcal/day | `DR1TKCAL`, `DR2TKCAL` | C (diet questions) |
| `meets_pa` | `mvpa_min_per_week` ≥ 150 | binary | — | E |
| `pa_cat` | inactive (0) / insufficient (1–149) / meets (≥150) | factor | from `mvpa_min_per_week` | E |
| `sedentary_hr` | typical daily sitting | h/day | `sedentary_min` / 60 | E |
| `short_sleep` | `sleep_hours_avg` < 7 h | binary | — | E |

#### Clinical history and body measures
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `bmi`, `waist` | BMI; waist circumference | kg/m²; cm | `BMX_L: BMXBMI, BMXWAIST` | **M** (by default) |
| `sbp`, `dbp` | mean of 3 readings (built only as inputs to `hypertension` in the SJL build) | mmHg | `BPXO_L: BPXOSY1–3, BPXODI1–3` | C / O |
| `hba1c` | glycohemoglobin | % | `GHB_L: LBXGH` | O / C |
| `diabetes_lab` | told diabetes, or HbA1c ≥ 6.5% (lab-augmented alternative to the self-report `diabetes`) | binary | `DIQ010 == 1`, `LBXGH` | C |
| `viral_hep` | viral hepatitis ticked as liver condition | binary | `MCQ510D` | S (exclude for liver outcomes) |

#### Dietary exposures
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `caff_mg`, `caff_cat` | mean total caffeine; none / ≤200 / >200 mg | mg/day | `DR1TCAFF`, `DR2TCAFF`; only if both recalls reliable (`DR1DRSTZ`, `DR2DRSTZ` = 1) | E |
| `coffee_cups`, `coffee_cat` | caffeinated coffee; none / <2 / ≥2 cups | cups/day (240 g) | `DR1IFF/DR2IFF: DRxIGRMS` for food codes whose `DRXFCD_L` description starts with "coffee" (not decaf) | E |
| `decaf_cups`, `tea_cups` | decaf coffee; tea | cups/day | as above, "decaf" / "tea" descriptions | negative-control exposures |
| `caff_pm_mg`, `late_caff` | caffeine eaten at/after 14:00; ≥ 100 mg | mg/day; binary | `DRxICAFF` where eating time `DRx_020` ≥ 14:00 | E |

#### Outcomes
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `cap` | median controlled attenuation parameter (liver fat) | dB/m | `LUX_L: LUXCAPM`, only if `LUAXSTAT` = 1 (≥3 h fast, ≥10 valid reads, IQR/median < 30%) | O |
| `lsm` | median liver stiffness | kPa | `LUX_L: LUXSMED`, same validity rule | O |
| `steatosis` | `cap` ≥ 274 dB/m (Eddowes 2019) | binary | — | O |
| `fibrosis` | `lsm` ≥ 8 kPa (≈ ≥F2) | binary | — | O |
| `log_crp` | log(hs-CRP + 0.01) | log mg/L | `HSCRP_L: LBXHSCRP` | O |

### 5. Candidate biomarker outcomes (not yet derived — raw names verified in CDC codebooks)

| Outcome | Formula / definition | File: raw variables | Weight |
|---|---|---|---|
| SII | platelets × neutrophils / lymphocytes | `CBC_L: LBXPLTSI, LBDNENO, LBDLYMNO` (1000 cells/µL) | `WTPH2YR` |
| NLR | neutrophils / lymphocytes | `CBC_L: LBDNENO, LBDLYMNO` | `WTPH2YR` |
| FIB-4 | age × AST / (platelets × √ALT) | `BIOPRO_L: LBXSASSI, LBXSATSI` + `CBC_L: LBXPLTSI` | `WTPH2YR` |
| ALT, AST, GGT | liver enzymes | `BIOPRO_L: LBXSATSI, LBXSASSI, LBXSGTSI` (IU/L) | `WTPH2YR` |
| eGFR | CKD-EPI 2021 from creatinine, age, sex | `BIOPRO_L: LBXSCR` (mg/dL) | `WTPH2YR` |
| Uric acid | serum uric acid; hyperuricemia | `BIOPRO_L: LBXSUA` (mg/dL) | `WTPH2YR` |
| Albuminuria | ACR ≥ 30 mg/g | `ALB_CR_L: URDACT` (mg/g) | `WTMEC2YR` (no specific weight named; check) |
| HOMA-IR | glucose (mg/dL) × insulin (µU/mL) / 405 | `GLU_L: LBXGLU`; `INS_L: LBXIN` | `WTSAF2YR` |
| TyG index | ln(TG × glucose / 2) | `TRIGLY_L: LBXTLG`; `GLU_L: LBXGLU` | `WTSAF2YR` |
| Testosterone, estradiol, SHBG | sex hormones | `TST_L: LBXTST` (ng/dL), `LBXEST` (pg/mL), `LBXSHBG` (nmol/L) | `WTPH2YR` |
| Vitamin D | total 25-OH-D | `VID_L: LBXVIDMS` (nmol/L) | `WTPH2YR` |
| Serum cotinine | objective smoking exposure (confounder) | `COT_L: LBXCOT` (ng/mL) | `WTPH2YR` |

Notes: log-transform skewed analytes (hs-CRP, SII, insulin, HOMA-IR, ACR); consider excluding
hs-CRP > 10 mg/L (acute infection). No audiometry or DXA exam was released in this cycle.





## Data Source

Accessed from R library `nhanesA`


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