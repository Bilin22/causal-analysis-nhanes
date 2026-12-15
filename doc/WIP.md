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
- **`scripts/data_cleaning.Rmd` cleaned up** in the same style as `scripts/analysis.Rmd`: setup,
  packages and config chunks, one commented covariate list, base R plots, and a min/max table that
  checks the recodes instead of `stopifnot()`. Its CSVs are byte-identical to before. A fresh NHANES
  download with the new code gives the same raw data.
- **`scripts/data_cleaning.Rmd` knit shortened** from 15 to 8 pages. Changes: smaller margins and code
  font, shorter printouts (top 10 rows of the raw ASMD and correlation tables, factor levels on one
  line, Table 1 only in the CSV, naive difference as estimate and CI), the three EDA plots in one row,
  and fewer inline comments. All CSVs and PNGs are byte-identical to before.
- **Analysis script started** (`scripts/analysis.Rmd`). Setup (packages, seed, globals from plan
  step 0, the 30 covariates in `X_vars`), the `std.diff` helper, and loading
  `data/sjl_dep_complete.csv` with the factor levels restored (plan step 1).
  - Naive estimate (plan step 2).
  - OAL propensity score (plan step 3) with `oalasso::oal()`.
    Outputs: `results/analysis/oal_selected.csv`, `results/analysis/oal_coef_path.csv`,
    selection path plot `results/analysis/oal_path.png`.
  - PS overlap check (plan step 4): `results/analysis/ps_overlap.png`.
  - Stabilized IPW weights, boxplot, extreme weights, balance before/after and love plot (plan
    steps 5–6): `weights_box.png`, `balance_ipw.csv`, `love_plot_cobalt.png` (`cobalt::love.plot`, same ASMD as `std.diff`) in `results/analysis/`.
  - IPW estimate of the ACE (plan step 7): weighted MSM `phq9_score ~ sjl_ge1h` with
    `survey::svyglm` and the capped stabilized weights (chunk `ipw`).
  - Matching (plan step 7): 1:1 nearest neighbour on logit(PS), with replacement, caliper 0.2 SD,
    bias-adjusted, `Matching::Match()` with Abadie–Imbens SE.
  - Stratification (plan step 7): PS quintiles, size-weighted average of the within-stratum
    differences, boxplot of the PS by group within each stratum (chunks `strata`, `strata-box`,
    `strat-est`): `results/analysis/ps_strata_box.png`.
  - Doubly robust AIPW (plan step 7): linear outcome model in each arm on the 34 OAL-selected terms,
    combined with the OAL PS, with the influence-function SE as a check (chunks `dr-outcome`, `dr-est`).
  - Super Learner + TMLE (plan step 7 extension): cross-fitted initial fits (K = 5 folds, in each
    fold `SuperLearner()` with mean / glm / glmnet / ranger, V = 10, for Q and g on the other folds),
    then `tmle()` with those Q and g, g truncated to [0.01, 0.99], all 30 covariates (40 dummy
    columns). ranger runs multi-threaded (`SL.ranger.mt`). Chunks `sl-lib`, `tmle-crossfit`,
    `tmle`, `tmle-sl`, `tmle-ps`, `tmle-ace`.

  - Bootstrap (plan step 8): `est_fun()` reruns the whole pipeline (OAL, capped stabilized weights,
    IPW, stratification, AIPW) on each of B = 500 resamples. The indices are drawn upfront with the
    seed, then `parLapply()` runs them on a PSOCK cluster with `detectCores() - 2` workers. Saved to
    `results/analysis/boot_estimates.csv`. A later knit reads that file, and `boot_rerun <- TRUE`
    reruns it.
  - ACE table and forest plot (`ggplot2`, chunks `ace-table`, `forest`): `results/analysis/ace_estimates.csv`,
    `results/analysis/forest_ace.png`.
- **`scripts/analysis.Rmd` knit shortened** from 25 to 12 pages. Changes: the same compact layout as
  `data_cleaning.Rmd`, no printout of the OAL coefficient path (it is in `oal_coef_path.csv`), a
  short OAL grid table, top 10 rows of the balance table, coefficient tables instead of full model
  summaries, no `dev.copy` / `dev.off` output, and smaller figures on the page. All files in
  `results/analysis/` are byte-identical to before.
- **Explanatory text trimmed** from both scripts (the notes above the OAL, IPW, bootstrap and
  raw-balance chunks, and some inline comments). Both PDFs re-knit: still 12 and 8 pages, all
  estimates unchanged.
- **README rewritten as a showcase page** (`README.md`): the ACE table and key findings, two small
  figures (PS overlap, love plot), conclusion, limitations and future work from the report, an
  updated repository structure and a short Contributing section (small fixes to `main`, larger
  changes by branch + PR, fork + PR for outside contributors). The compiled report is
  `report/NHANES_causal_analysis_report.pdf`.
- **Report draft merged into `report/main.tex`.** The teammate's full draft (`report/final report.tex`,
  kept as is) now sits in our template: same preamble plus `placeins`, citations from
  `references.bib`, and the R knits attached by `\attachRmd`. Every number in its tables and text
  matches the result files (`results/`, plus a rerun of the strata and sample-flow code).
- **Final Overleaf edits synced** into `report/`: "control" became "untreated" throughout, the
  member contributions are filled in, and the attached knits match `scripts/*.pdf`. The main text
  now ends on page 11, within the 15-page limit. No reported number changed.

## 2. TODOs

1. Finish `scripts/analysis.Rmd`: the step 9 report tables (Table 1, matched and per-stratum
   balance) are not built yet.
2. Small report fixes (`report/main.tex`, on Overleaf):
   - One overfull line (21 pt) at the AIPW estimator equation.
   - Typos: "untreated" should be capitalized in the Table 1 header, and "helped proofreading and
     editting" in the contributions should read "helped proofread and edit".

## 3. Findings

The EDA parts below are unadjusted (raw) comparisons, **not** causal answers. The IPW, matching,
stratification, AIPW and TMLE estimates are adjusted, so they are causal under the plan's
assumptions. All numbers are from the 4,307 complete cases.

**Main result** (`ace_estimates.csv`, `forest_ace.png`)

| method | ACE | SE | 95% CI | SE type |
|---|---|---|---|---|
| Naive | 0.70 | 0.14 | 0.42 to 0.98 | OLS |
| IPW | 0.18 | 0.17 | −0.15 to 0.51 | bootstrap |
| Matching | 0.19 | 0.22 | −0.25 to 0.62 | Abadie–Imbens |
| Stratification | 0.30 | 0.17 | −0.03 to 0.62 | bootstrap |
| AIPW | 0.15 | 0.17 | −0.19 to 0.49 | bootstrap |
| TMLE | 0.10 | 0.15 | −0.19 to 0.40 | influence function |

- After adjustment, social jetlag ≥ 1 h raises PHQ-9 by about 0.1–0.3 points, and no 95% CI
  excludes 0. Most of the raw 0.70 gap comes from confounding, mainly age and work.
- Even the upper CI limits (0.4–0.6 points) are small on a 0–27 scale.
- Bootstrap percentile CIs agree with estimate ± 1.96 SE: IPW −0.12 to 0.54, stratification
  −0.06 to 0.57, AIPW −0.14 to 0.53.
- Bootstrap run time: 67 s for B = 500 on 8 workers (10 cores), down from 187 s serially. The
  parallel run gives exactly the same estimates as the serial one. Each replicate is about 0.4 s,
  85% of it OAL's glmnet grid, and the speed-up levels off past 4 workers.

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

**Balance after IPW** (`balance_ipw.csv`, `love_plot_cobalt.png`)
- Before weighting: 26 of 46 terms have ASMD ≥ 0.1 and 14 have ≥ 0.2 (worst: retired 1.56).
- After weighting: **all 46 terms are below 0.1**; the largest is 0.084.
- The two least balanced after weighting are hours worked (0.084) and cancer (0.082), both dropped
  by OAL. They are still below 0.1, so the PS model does not need changing.

**IPW estimate of the ACE** (`scripts/analysis.Rmd`, chunk `ipw`, printed in the knit only)
- ACE = **0.18 PHQ-9 points** (svyglm SE 0.19, p = 0.33). Adjusted, so causal under the plan's
  assumptions.
- Much smaller than the raw gap of 0.70: once the groups are balanced (mostly age and work), most of
  the gap goes away.
- The svyglm SE treats the weights as fixed. The bootstrap SE (0.17, see below) is the one to report.

**Matching estimate** (`scripts/analysis.Rmd`, printed in the knit only)
- ACE = **0.19** (Abadie–Imbens SE 0.22). Close to IPW.

**Stratification estimate** (chunks `strata-box`, `strat-est`; `ps_strata_box.png`)
- Quintiles have 862 people each. Every stratum has both groups, but the lowest one is lopsided:
  Q1 has 52 treated vs 810 controls, Q5 has 605 vs 257.
- Within-stratum effects: Q1 0.68, Q2 −0.19, Q3 0.67, Q4 −0.07, Q5 0.40.
- ACE = **0.30** (bootstrap SE 0.17). A bit larger than IPW and matching.
- PS within strata (`ps_strata_box.png`): treated and untreated boxes sit at nearly the same height
  in every stratum, but the treated are a little higher in each, most in Q2 (widest stratum,
  PS 0.10–0.34). With only 5 strata some confounding stays inside each stratum, which may explain
  the larger estimate.

**Doubly robust (AIPW) estimate** (chunk `dr-est`, printed in the knit only)
- ACE = **0.15** (influence-function SE 0.17, bootstrap SE 0.17, so the two agree).
- In line with IPW (0.18) and matching (0.19). The outcome models alone give a similar 0.16
  (mean of m₁ − m₀), so the PS and outcome models agree.

**SL + TMLE estimate** (chunks `tmle-crossfit` to `tmle-ace`, printed in the knit only)
- ACE = **0.10** (influence-function SE 0.15, 95% CI −0.19 to 0.40, p = 0.49). Slightly below
  AIPW (0.15), IPW (0.18) and matching (0.19), with a similar SE.
- SL weights (mean over folds): outcome glm 0.53, ranger 0.39, glmnet 0.08. PS glm 0.52, ranger
  0.38, glmnet 0.11. CV MSE for Y is about the same for glm, glmnet and ranger (17.7–17.9, vs 21.6
  for the mean), so there is little nonlinearity for ranger to add.
- Cross-fitted PS overlaps well: controls 0.02–0.86, treated 0.03–0.86, none truncated.
- Why cross-fit: the first version used in-sample SL predictions. ranger nearly memorized the data
  (in-sample PS: controls 0.00–0.38, treated 0.48–0.95, Y residual SD 2.2 in-sample vs 4.2
  out-of-bag), which gave a too-small SE (0.10) and broke overlap.
- Run time: 92 s elapsed for the 5-fold cross-fitting, serial loop, ranger on 9 threads (10 cores).
  The old single fit took 339 s with 1 thread.

**Missing data**
- Only a few variables have missing values: income-to-poverty ratio (12%), food insecurity (6%), and
  1% or less for the rest (`missingness.csv`).
