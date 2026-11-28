## Causal Questions

- **Main (chosen 2026-11-28):** social jetlag (the shift of sleep schedule between weekdays and weekend) -> depression (PHQ-9 score)
- coffee consumption -> liver stiffness
- sitting time -> liver fat
- 



## Analysis Plan

### data preprocessing

Code: `scripts/data_cleaning.Rmd` (Part 2). Output `data/sjl_dep.rds`: 5,064 rows × 28 columns.

**Treatment A = `sjl_1h`** (social jetlag ≥ 1 h), from `SLQ_L`.
- Mid-sleep = (sleep time + sleep hours / 2) mod 24, for workdays (SLQ300, SLD012) and weekends (SLQ320, SLD013).
- `social_jetlag` = |weekend mid-sleep − workday mid-sleep| on the 24-h clock (Wittmann et al. 2006). Example: 23:00 + 7 h vs 01:00 + 9 h → 02:30 vs 05:30 → 3 h.
- `sjl_1h` = 1 if `social_jetlag` ≥ 1 h (Roenneberg et al. 2012). 39.7% treated; mean SJL 1.0 h.
- Caveats: NHANES asks weekdays vs weekends (not workdays vs free days); "time you go to sleep" rather than sleep onset; weekend catch-up sleep is not corrected (Jankowski 2017 sleep-corrected SJL = possible sensitivity check).

**Outcome Y = `phq9`** (0–27), sum of DPQ010–DPQ090, NA if any item missing (Kroenke et al. 2001).
- Sensitivity: `phq_nosleep` = `phq9 − DPQ030` (drops the sleep item, which overlaps the exposure).

**Estimand:** ACE = E[Y(1)] − E[Y(0)].

**Sample:** DEMO_L 11,933 → MEC examined 8,860 → age ≥ 20 6,064 → not pregnant 6,023 → SJL observed 5,885 → PHQ-9 complete 5,064.

**Candidate PS covariates (19):**
- Core (always in): age, female, race, educ, married, pir, employed.
- For selection: insured, food_insecure, hh_size, born_us, smoke, drinks_wk, mvpa_min, cvd, cancer, copd, diabetes, hypertension.
- Not adjusted: `sleep_avg` (possible mediator; sensitivity only), bmi/waist (mediators), seeing a mental-health professional (consequence of Y). Antidepressant use is not available (no drug names in the public RXQ_RX_L) → limitation.

**Missing data:** pir 11.8%, food_insecure 6.3%, others ≤ 1%. Handle pir with IPW for missingness (template §12).

**Survey design:** WTMEC2YR, SDMVPSU, SDMVSTRA; use `data/sjl_dep_all.rds` + `subset(design, in_sample)`.

**EDA (unadjusted, `results/eda/`):** biggest imbalances are age (SMD 0.93; treated are 14 years younger), employed (0.76), cancer (0.38), race (0.37), cvd (0.32). Naive difference in PHQ-9: +0.65 (unweighted), +0.46 (survey-weighted, 95% CI 0.10–0.83). Age is negatively related to both A and Y, so the naive estimate is likely biased.

### causal inference method plan


