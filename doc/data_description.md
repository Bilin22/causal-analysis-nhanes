# NHANES (2021-2023 cycle)


## Description

The National Health and Nutrition Examination Survey (NHANES) is a nationally representative survey conducted by the CDC’s National Center for Health Statistics. It combines interviews, physical examinations, and laboratory tests to assess the health and nutritional status of adults and children in the United States. NHANES data are used extensively in epidemiological research, public health policy, and clinical practice
guidelines.

The processed dataset for our question (social jetlag → PHQ-9 score) merges 14 NHANES 2021–2023 files
(DEMO, SLQ, DPQ, OCQ, HIQ, FSQ, HUQ, SMQ, ALQ, PAQ, MCQ, DIQ, BPQ, BPXO) into a single table of 5,064
adults aged 20–80 (80 = 80+), with 36 columns: the participant id, the treatment, two outcomes and
30 candidate covariates (demographics, socioeconomic status, work schedule, health behaviours and
chronic conditions). The
dataset keeps the real CDC respondent identifiers (SEQN, saved as `id`).

Missing data: `income_poverty_ratio` 11.8%, `food_insecure` 6.3%, all other columns ≤ 1%
(`results/eda/missingness.csv`). The build keeps
incomplete cases; missing data are handled in the analysis (see `doc/method.md`).



## Variable Description

Variables are built in `scripts/data_cleaning.Rmd` (the only build file). The **SJL → depression
dataset** (`data/sjl_dep.csv`) is summarised in §0. Sections 1–5 document variable definitions for all
questions we considered; those not used by SJL → depression (diet, liver, labs) are kept as a reference for
porting into a new question section. All files are from the Aug 2021–Aug 2023 cycle (suffix `_L`),
pulled with `nhanesA::nhanes(<file>, translated = FALSE)` and joined on `SEQN`.

### 0. SJL → depression dataset (`data/sjl_dep.csv`, 5,064 × 36)

Files (14): DEMO_L, SLQ_L, DPQ_L, OCQ_L, HIQ_L, FSQ_L, HUQ_L, SMQ_L, ALQ_L, PAQ_L, MCQ_L, DIQ_L,
BPQ_L, BPXO_L. The single output is `data/sjl_dep.csv` (5,064 × 36); the raw downloads are cached in
`data/raw_sjl.csv`. Each variable is built under its final name in `scripts/data_cleaning.Rmd`, which
lists every raw NHANES item in one place (`nhanes_items`).

| Group | Columns |
|---|---|
| ID | `id` (SEQN). Survey design variables are not included: the analysis targets the sample ATE without weights |
| Treatment | `sjl_ge1h` (SJL ≥ 1 h), `sjl_hours` (h) |
| Outcomes | `phq9_score` (0–27, main), `phq9_ge10` (PHQ-9 ≥ 10, secondary) |
| Demographics | age, gender, race, education, married, household_size, born_us, veteran, season |
| Socioeconomic | income_poverty_ratio, insured, food_insecure, routine_care |
| Work schedule | work_status, hours_worked, full_time, days_worked_wk |
| Health behaviours | smoking_status, drinks_per_week, mvpa_min_per_week, sedentary_min |
| Chronic conditions | cardiovascular_disease, hypertension, diabetes, cancer, copd, arthritis, asthma, thyroid, liver_condition |
| Not a covariate | sleep_hours_avg (possible mediator) |

**Coding.** Binary variables are 0/1 (1 = yes). Multi-level categorical variables are factors written
as text labels (first level = reference); after `read.csv()`, re-create them with
`factor(x, levels = ...)`:
- gender: Male, Female
- race: NH White, Mexican American, Other Hispanic, NH Black, NH Asian, Other/multiracial
- education: Less than high school, High school/GED, Some college or more
- season: Nov-Apr, May-Oct
- work_status: Working, Retired, Student, Homemaker, Unable to work, Other/looking for work
- smoking_status: Never, Former, Current

**Derivations of the variables not in the tables below** (codes checked in the CDC 2021–23 codebooks):
- `born_us`: DEMO_L `DMDBORN4` 1 → 1, 2 → 0; 77/99 → NA. `veteran`: `DMQMILIZ` 1 → 1, 2 → 0; 7/9 → NA.
- `season`: `RIDEXMON` (six-month exam period).
- `household_size`: `DMDHHSIZ` (7 = 7+).
- `food_insecure`: FSQ_L `FSDAD` 3–4 (low / very low) vs 1–2 (full / marginal).
- `routine_care`: HUQ_L `HUQ030` 1 or 3 (one or more usual places) → 1, 2 → 0; 7/9 → NA.
- `work_status`: OCQ_L `OCD150` 1–2 → Working, 3 → Other/looking; if 4 (not working), the reason
  `OCQ383`: 3 Retired, 2 Student, 1 Homemaker, 4 Unable to work (health/disabled), 5–7 Other.
- `hours_worked`: `OCQ180` (80 = 80+) for those working last week; 0 if not working or with a job but
  not at work; 77777/99999 → NA.
- `full_time`: 1 if `OCQ180` ≥ 35 or `OCQ210` = 1 (usually ≥ 35 h/week); 0 otherwise or not working.
- `days_worked_wk`: `OCQ215` (1–7) for those with a job; 0 if not working; 77/99 → NA.
- `sedentary_min`: PAQ_L `PAD680` (minutes sitting per day); 7777/9999 → NA.
- `arthritis` `MCQ160A`, `asthma` `MCQ010`, `thyroid` `MCQ160M`, `liver_condition` `MCQ160L`: 1 → 1, 2 → 0; 7/9 → NA.
- `diabetes` is **self-report only** (`DIQ010 == 1`, borderline → 0), so no lab file is needed.
- `hypertension` = 1 if any of BPQ020/BPQ150/SBP ≥ 130/DBP ≥ 80; 0 if none is met and at least one was observed.

### 1. Source files

| File | Component | What we use it for | Sample / weight |
|---|---|---|---|
| `DEMO_L` | Demographics | age, sex, race, education, marital status, income; design variables; weights | everyone |
| `BMX_L` | Exam | BMI, waist | MEC exam → `WTMEC2YR` |
| `BPXO_L` | Exam | measured blood pressure (3 oscillometric readings) | MEC exam |
| `LUX_L` | Exam | liver elastography: CAP (fat), LSM (stiffness) | MEC exam, age 12+ |
| `SMQ_L` | Questionnaire | smoking | interview |
| `ALQ_L` | Questionnaire | alcohol | interview |
| `MCQ_L` | Questionnaire | medical history (CVD, cancer, COPD, liver) | interview |
| `DIQ_L` | Questionnaire | diabetes diagnosis | interview |
| `BPQ_L` | Questionnaire | hypertension diagnosis / medication | interview |
| `HIQ_L` | Questionnaire | health insurance | interview |
| `FSQ_L` | Questionnaire | adult food security (`FSDAD`) | interview (household-level) |
| `PAQ_L` | Questionnaire | leisure-time activity, sitting time | interview |
| `OCQ_L` | Questionnaire | employment last week (`OCD150`) | interview |
| `SLQ_L` | Questionnaire | usual sleep/wake times, workdays vs weekends | interview, age 16+ |
| `DPQ_L` | Questionnaire | PHQ-9 depression items | interview, age 18+ in public file |
| `GHB_L` | Lab | HbA1c; carries `WTPH2YR` | blood → `WTPH2YR` |
| `HSCRP_L` | Lab | hs-CRP | blood → `WTPH2YR` |
| `DR1TOT_L`, `DR2TOT_L` | Diet | total caffeine & energy per day; recall status; diet weights | both recalls → `WTDR2D` |
| `DR1IFF_L`, `DR2IFF_L` | Diet | one row per food item: food code, grams, caffeine, eating time | both recalls → `WTDR2D` |
| `DRXFCD_L` | Diet | food code descriptions (to identify coffee / decaf / tea) | lookup table |

### 2. Survey design and which weight to use

| Variable | Source | Use when the analysis involves… |
|---|---|---|
| `SDMVPSU`, `SDMVSTRA` | `DEMO_L` | always (variance estimation) |
| `WTMEC2YR` | `DEMO_L` | exam/questionnaire variables only (e.g. PA → CAP, social jetlag → PHQ-8) |
| `WTPH2YR` | lab files (from `GHB_L`) | **any blood analyte** (HbA1c, hs-CRP, CBC, biochemistry, hormones, cotinine) — CDC: "The phlebotomy weight should be used for analyses that use variables derived from blood analytes." |
| `WTSAF2YR` | `GLU_L` / `INS_L` / `TRIGLY_L` | fasting-subsample analytes (glucose, insulin, triglycerides, HOMA-IR, TyG); not yet pulled |
| `WTDR2D` | `DR1TOT_L` | any dietary exposure using both 24-h recalls (caffeine, coffee) |

Rule: use the weight of the **smallest subsample** among the variables in the analysis.

### 3. Missing-value codes and sample restrictions

- Refused / don't know → `NA`, recoded per variable: 7/9 (yes/no items, PHQ items, education),
  77/99 (`DMDMARTZ`, `ALQ121`), 777/999 (`ALQ130`), 7777/9999 (PAQ minutes/frequencies),
  "77777"/"99999" (SLQ clock times). **Exception:** 7 and 9 are valid categories of `ALQ121`.
- Sample: age ≥ 20 (`DMDEDUC2`, `MCQ160L` asked of 20+), MEC-examined (`RIDSTATR == 2`),
  not pregnant (`RIDEXPRG != 1`). No complete-case filtering in the build.

### 4. Variables

Role key: **C** = confounder candidate, **M** = possible mediator, **E** = exposure, **O** = outcome,
**S** = sample/sensitivity, **D** = design.

#### Identifiers and design
| Variable | Description | Type / units | Raw source | Role |
|---|---|---|---|---|
| `SEQN` | respondent ID (join key; `id` in the analysis file) | integer | all files | — |
| `SDMVPSU`, `SDMVSTRA` | masked PSU / stratum (not in the SJL analysis file) | integer | `DEMO_L` | D |
| `WTMEC2YR`, `WTPH2YR`, `WTDR2D` | sample weights (see §2) | numeric | `DEMO_L`, `GHB_L`, `DR1TOT_L` | D |

#### Demographics and socioeconomic
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `age` | age at screening (80 = 80+) | years | `DEMO_L: RIDAGEYR` | C |
| `gender` | Male / Female (ref: Male) | factor | `RIAGENDR` (1, 2) | C |
| `race` | race/Hispanic origin (ref: NH White) | factor, 6 levels | `RIDRETH3` | C |
| `education` | Less than high school / High school/GED / Some college or more | factor | `DMDEDUC2` (1–2, 3, 4–5) | C |
| `married` | married / living with partner | binary | `DMDMARTZ == 1` | C |
| `income_poverty_ratio` | family income-to-poverty ratio (5 = ≥5) | 0–5 | `INDFMPIR`; ~10–15% missing | C |
| `insured` | has health insurance | binary | `HIQ_L: HIQ011` | C |
| `food_insecure` | low / very low adult food security | binary | `FSQ_L: FSDAD` 3–4 vs 1–2 | C or E |

#### Lifestyle
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `smoking_status` | never / former / current | factor | `SMQ020` = 2 → never; `SMQ040` = 3 → former; 1–2 → current | C |
| `drinks_per_week` | alcoholic drinks per week | drinks/wk | `ALQ121` (drinking days/yr) × `ALQ130` (drinks/day) / 52; 0 if `ALQ111` = 2 or `ALQ121` = 0 | C |
| `heavy_drink` | > 7/wk (women), > 14/wk (men) | binary | from `drinks_wk` | C / S |
| `kcal` | mean energy intake, 2 recalls | kcal/day | `DR1TKCAL`, `DR2TKCAL` | C (diet questions) |

#### Clinical history and body measures
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `bmi`, `waist` | BMI; waist circumference | kg/m²; cm | `BMX_L: BMXBMI, BMXWAIST` | **M** (by default) |
| `sbp`, `dbp` | mean of 3 readings | mmHg | `BPXO_L: BPXOSY1–3, BPXODI1–3` | C / O |
| `hypertension` | told high BP, or on BP meds, or measured ≥ 130/80 | binary | `BPQ020`, `BPQ150`, `sbp`, `dbp` | C |
| `hba1c` | glycohemoglobin | % | `GHB_L: LBXGH` | O / C |
| `diabetes` | told diabetes, or HbA1c ≥ 6.5% | binary | `DIQ010 == 1`, `LBXGH` | C |
| `cardiovascular_disease` | CHF, CHD, angina, heart attack, or stroke | binary | `MCQ160B–F` | C |
| `cancer` | ever told cancer | binary | `MCQ220` | C |
| `copd` | COPD / emphysema / chronic bronchitis | binary | `MCQ160P` | C |
| `viral_hep` | viral hepatitis ticked as liver condition | binary | `MCQ510D` | S (exclude for liver outcomes) |

#### Exposures
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `mvpa_min_per_week` | leisure-time moderate + 2 × vigorous minutes | min/wk | `PAQ_L`: frequency `PAD790Q/U`, `PAD810Q/U` → per week (D×7, W, M/4.345, Y/52.18) × minutes `PAD800`, `PAD820` | E / C |
| `meets_pa` | `mvpa_min` ≥ 150 | binary | — | E |
| `pa_cat` | inactive (0) / insufficient (1–149) / meets (≥150) | factor | — | E |
| `sedentary_hr` | typical daily sitting | h/day | `PAD680` / 60 | E |
| `sleep_hours_avg` | (5 × workday + 2 × weekend) / 7 | hours | `SLQ_L: SLD012, SLD013` | E / C |
| `short_sleep` | `sleep_avg` < 7 h | binary | — | E |
| `sjl_hours` | \|mid-sleep weekend − mid-sleep workday\| | hours | mid-sleep = onset (`SLQ300`/`SLQ320`) + duration/2, mod 24; circular difference | E |
| `sjl_ge1h` | social jetlag ≥ 1 h | binary | — | E |
| `caff_mg`, `caff_cat` | mean total caffeine; none / ≤200 / >200 mg | mg/day | `DR1TCAFF`, `DR2TCAFF`; only if both recalls reliable (`DR1DRSTZ`, `DR2DRSTZ` = 1) | E |
| `coffee_cups`, `coffee_cat` | caffeinated coffee; none / <2 / ≥2 cups | cups/day (240 g) | `DR1IFF/DR2IFF: DRxIGRMS` for food codes whose `DRXFCD_L` description starts with "coffee" (not decaf) | E |
| `decaf_cups`, `tea_cups` | decaf coffee; tea | cups/day | as above, "decaf" / "tea" descriptions | negative-control exposures |
| `caff_pm_mg`, `late_caff` | caffeine eaten at/after 14:00; ≥ 100 mg | mg/day; binary | `DRxICAFF` where eating time `DRx_020` ≥ 14:00 | E |

#### Outcomes
| Variable | Description | Type / units | Raw source → derivation | Role |
|---|---|---|---|---|
| `phq9_score` | PHQ-9 total (NA if any item missing) | 0–27 | `DPQ_L: DPQ010–DPQ090` | O |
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