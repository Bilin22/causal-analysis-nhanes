# Work in progress

The question: does social jetlag of at least 1 hour make depression scores (PHQ-9, 0–27) higher in
US adults? Data: NHANES 2021–2023. The full plan is in `doc/method.md`.

## 1. Done

- **Question chosen.** Treatment: social jetlag ≥ 1 h (sleep timing differs between workdays and free
  days by an hour or more). Outcome: the full PHQ-9 score.
- **Dataset built** (`scripts/data_cleaning.Rmd`).
  - `data/sjl_dep.csv`: 5,064 adults, 35 columns, missing values kept.
  - `data/sjl_dep_complete.csv`: 4,307 adults with no missing covariates. The analysis uses this file.
  - 30 candidate covariates: demographics, income and insurance, work, health habits, chronic
    conditions.
- **Analysis plan written** (`doc/method.md`, "Causal analysis plan", steps 0–9).
  - The outcome-adaptive lasso chooses the covariates for the propensity score.
  - Four estimators use that score: weighting, doubly robust, matching, stratification.
  - TMLE with Super Learner is an extra check.
- **Exploratory analysis done** (section 9 of `scripts/data_cleaning.Rmd`). Tables and plots are in
  `results/eda/`.
- **Analysis script started** (`scripts/analysis.Rmd`). Setup (packages, seed, globals from plan
  step 0, the 30 covariates in `X_vars`), the `std.diff` helper, and loading
  `data/sjl_dep_complete.csv` with the factor levels restored (plan step 1).
  - Naive estimate (plan step 2).
  - OAL propensity score (plan step 3) with `oalasso::oal()`.
    Outputs: `results/analysis/oal_selected.csv`, `results/analysis/oal_coef_path.csv`,
    selection path plot `results/analysis/oal_path.png`.
  - PS overlap check (plan step 4): `results/analysis/ps_overlap.png`.
  - Stabilized IPW weights, boxplot, extreme weights, balance before/after and love plot (plan
    steps 5–6): `weights_box.png`, `balance_ipw.csv`, `love_plot.png` in `results/analysis/`.

## 2. TODOs

1. Finish `scripts/analysis.Rmd` (steps 0–6 are done; steps 7–9 remain).
2. Estimate the effect with weighting, doubly robust, matching and stratification. Get standard
   errors from 500 bootstrap samples.
3. Run TMLE and make a forest plot of all the estimates.
4. Write the report.

## 3. Findings

So far these are only unadjusted (raw) comparisons, so they are **not** causal answers yet.
All numbers are from the 4,307 complete cases.

**Who has social jetlag**
- 1,730 people (40%) have social jetlag ≥ 1 h; 2,577 (60%) do not.
- Social jetlag is skewed: most people have 0–1 h, a few have more than 3 h (`hist_sjl.png`).

**Depression scores**
- PHQ-9 is low for most people: median 2, mean 4.0. About 12% score 10 or more (`hist_phq9.png`).
- People with social jetlag score higher: mean 4.41 vs 3.71, a gap of **0.70 points**
  (95% CI 0.42 to 0.99, p < 0.001). Median 3 vs 2 (`box_phq9_sjl.png`).

**The two groups are very different**
- People with social jetlag are much younger: 45 vs 60 years on average.
- They work much more: 77% vs 42% are working; only 5% vs 39% are retired. They also work more hours
  and more days.
- They have fewer chronic conditions (cancer, arthritis, heart disease, high blood pressure,
  diabetes, COPD). This is mostly because they are younger.
- They are more often non-White, less often insured (90% vs 96%) and more often food insecure
  (22% vs 14%).
- 14 of 46 covariate terms are badly unbalanced (ASMD ≥ 0.2). The worst are being retired (1.56),
  age (0.96) and the work variables (0.76–0.83) (`balance_raw.csv`).

**What this means**
- Some confounders may make the raw gap too big. Being younger, not married, food insecure or a
  current smoker goes with both more social jetlag and higher PHQ-9 (`cor_A_Y.csv`).
- Others may make it too small. Working goes with more social jetlag but slightly lower PHQ-9.
  Being unable to work, arthritis and COPD go with higher PHQ-9 but less social jetlag.
- So the raw 0.70 gap could become larger or smaller after adjustment. The propensity-score
  analysis will tell us.

**Propensity score (OAL)** (`results/analysis/oal_selected.csv`)
- The 30 covariates give 40 model terms once factors become dummies.
- wAMD is smallest at the lightest penalty (δ = −10, wAMD 0.201), so OAL keeps 34 of 40 terms.
- Dropped (almost unrelated to PHQ-9): race Mexican American, education High school/GED, season,
  routine care, hours worked, cancer.
- Strongest PS terms (standardized): retired (−0.77), age (−0.56), full time (+0.40), unable to
  work (−0.30), days worked (−0.28).
- Selection path (`oal_path.png`): as the penalty grows, terms drop from 34 to 1. Age is the last one
  left; retired and unable to work last almost as long. Full time and days worked drop early.
- PS overlap (`ps_overlap.png`): both groups cover the same range (treated 0.04–0.91, controls
  0.03–0.91), so no one is outside common support. Medians: 0.58 treated, 0.26 controls.
- Many controls (about 700) have PS 0.05–0.10, where there are few treated. The few treated with
  low PS will get large weights, which the cap at 10 is there for.

**Stabilized IPW weights** (`weights_box.png`)
- Mean about 1 in both groups. Largest weight 9.85, so **no weight was capped** at 10.
- The 10 largest weights (6.9–9.9) are all treated, retired, aged 71–80, with PS 0.04–0.06: older
  retirees who still have social jetlag are rare.
- Largest weight among the untreated: 6.3.

**Balance after IPW** (`balance_ipw.csv`, `love_plot.png`)
- Before weighting: 26 of 46 terms have ASMD ≥ 0.1 and 14 have ≥ 0.2 (worst: retired 1.56).
- After weighting: **all 46 terms are below 0.1**; the largest is 0.084.
- The two least balanced after weighting are hours worked (0.084) and cancer (0.082), both dropped
  by OAL. They are still below 0.1, so the PS model does not need changing.

**Missing data**
- Only a few variables have missing values: income-to-poverty ratio (12%), food insecurity (6%), and
  1% or less for the rest (`missingness.csv`).
