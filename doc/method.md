## Causal Question (decided 2026-11-28)

**Does social jetlag of at least 1 hour cause higher depressive symptoms (PHQ-9 score) in US adults?**

| Element | Definition |
|---|---|
| Population | US adults aged ≥ 20, NHANES Aug 2021–Aug 2023 (`_L` files), MEC-examined, not pregnant |
| Treatment A | `sjl_ge1h` = 1 if social jetlag (shift of mid-sleep between weekdays and weekends) ≥ 1 h, 0 otherwise |
| Outcome Y | `phq9_score`, PHQ-9 total (0–27) |
| Estimand | ACE = E[Y(1)] − E[Y(0)], in PHQ-9 points |
| Main method | Propensity-score methods (≥ 2 approaches) with PS variable selection |

**Why this question:** social jetlag is a modifiable mismatch between the biological and the social clock.
Prior NHANES work on sleep timing and depression is association-only (regression, mostly the 2017–2020
cycles). We use the newest cycle with a causal design.

**Main threats:** reverse causation (depression can disturb sleep timing) and unmeasured confounding
(chronotype, shift work, antidepressant use); see Assumptions.

## Analysis Plan

### data preprocessing

Code: `scripts/data_cleaning.Rmd` (Part 2). Output `data/sjl_dep.csv`: 5,064 rows × 26 columns.

**Treatment A = `sjl_ge1h`** (social jetlag ≥ 1 h), from `SLQ_L`.
- Mid-sleep = (sleep time + sleep hours / 2) mod 24, for workdays (SLQ300, SLD012) and weekends (SLQ320, SLD013).
- `sjl_hours` = |weekend mid-sleep − workday mid-sleep| on the 24-h clock (Wittmann et al. 2006). Example: 23:00 + 7 h vs 01:00 + 9 h → 02:30 vs 05:30 → 3 h.
- `sjl_ge1h` = 1 if `sjl_hours` ≥ 1 h (Roenneberg et al. 2012). 39.7% treated; mean SJL 1.0 h.
- Caveats: NHANES asks weekdays vs weekends (not workdays vs free days); "time you go to sleep" rather than sleep onset; weekend catch-up sleep is not corrected (Jankowski 2017 sleep-corrected SJL = possible sensitivity check).

**Outcome Y = `phq9_score`** (0–27), sum of DPQ010–DPQ090, NA if any item missing (Kroenke et al. 2001).

**Estimand:** ACE = E[Y(1)] − E[Y(0)].

**Sample:** DEMO_L 11,933 → MEC examined 8,860 → age ≥ 20 6,064 → not pregnant 6,023 → SJL observed 5,885 → PHQ-9 complete 5,064.

**Candidate PS covariates (18):**
- Core (always in): age, gender, race, education, married, income_poverty_ratio, employed.
- For selection: insured, food_insecure, household_size, smoking_status, drinks_per_week, mvpa_min_per_week, cardiovascular_disease, cancer, copd, diabetes, hypertension.
- Not adjusted: `sleep_hours_avg` (possible mediator; sensitivity only), bmi/waist (mediators), seeing a mental-health professional (consequence of Y). Antidepressant use is not available (no drug names in the public RXQ_RX_L) → limitation.

**Missing data:** income_poverty_ratio 11.8%, food_insecure 6.3%, others ≤ 1%. Handle income_poverty_ratio with IPW for missingness (template §12).

**Survey design:** `weight_mec`, `psu`, `strata` (WTMEC2YR, SDMVPSU, SDMVSTRA); use `data/sjl_dep_all.csv` + `subset(design, in_sample)`.

**EDA (unadjusted, `results/eda/`):** biggest imbalances are age (SMD 0.93; treated are 14 years younger), employed (0.76), cancer (0.38), race (0.37), cardiovascular_disease (0.32). Naive difference in PHQ-9: +0.65 (unweighted), +0.46 (survey-weighted, 95% CI 0.10–0.83). Age is negatively related to both A and Y, so the naive estimate is likely biased.

### causal inference method plan


