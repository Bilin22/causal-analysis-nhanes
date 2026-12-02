## Motivation

Depression is one of the most common health conditions in the United States, so finding modifiable risk
factors is a public health priority. Sleep timing is an attractive candidate.

## Background

Social jetlag (SJL) is the mismatch between a person's body clock and their social schedule. On workdays
people sleep according to work or school times; on free days they sleep closer to their biological
preference. We measure it as the absolute difference between mid-sleep on weekends and on weekdays
(24-hour clock).

## Causal question

**What is the effect of social jetlag of at least 1 hour on depression score among US adults aged 20 and
over?**

- **Population:** US adults sampled by NHANES, August 2021–August 2023. The analytic sample is participants
  who are aged ≥ 20, completed the mobile examination centre (MEC) visit, are not pregnant, and have complete
  sleep-timing and PHQ-9 data.
- **Treatment A:** social jetlag ≥ 1 h (`sjl_ge1h`).
- **Outcome Y:** PHQ-9 total score (0–27; higher = more depressive symptoms in the past two weeks).
- **Estimand:** average causal effect, ACE = E[Y(1)] − E[Y(0)]: the difference in mean PHQ-9 if everyone had
  SJL ≥ 1 h versus if no one did.

## Identification assumptions

1. **Consistency:** a participant's observed PHQ-9 equals their potential outcome under the SJL status they
   actually have.
2. **No interference (SUTVA):** participants come from different households, so one person's SJL is unlikely
   to change another person's PHQ-9.
3. **Positivity:** no covariate pattern forces or prevents SJL: 0 < P(A = 1 | X = x) < 1.
4. **No unmeasured confounding (SITA):** covariates were chosen from domain knowledge, and we assume that
   among adults with the same covariates, PHQ-9 is independent of SJL status.

## Data

### Candidate covariates

The dataset is built from 14 NHANES 2021–2023 files. A variable is a candidate covariate if it was measured
before SJL and plausibly affects SJL, depressive symptoms, or both.

**Treatment and outcome**
- `sjl_ge1h`: binary. 0 = SJL < 1 h (ref), 1 = ≥ 1 h
- `phq9_score`: 0–27, treated as continuous

**Demographics**
- `age`: 20–80 years (80 = 80+)
- `gender`: Male (ref), Female
- `race`: NH White (ref), Mexican American, Other Hispanic, NH Black, NH Asian, Other/multiracial
- `education`: Less than high school (ref), High school/GED, Some college or more
- `married`: 0 = not married/partnered (ref), 1 = married or living with partner
- `household_size`: 1–7 (7 = 7+)
- `born_us`: 0 = born outside US (ref), 1 = born in US
- `veteran`: 0 = no (ref), 1 = yes
- `season`: Nov–Apr (ref), May–Oct

**Socioeconomic factors**
- `income_poverty_ratio`: 0–5 (5 = 5 or more)
- `insured`: 0 = no (ref), 1 = yes
- `food_insecure`: 0 = full/marginal food security (ref), 1 = low/very low
- `routine_care`: 0 = no usual place of care (ref), 1 = has one

**Work schedule**
- `work_status`: Working (ref), Retired, Student, Homemaker, Unable to work, Other/looking for work
- `hours_worked`: 0–80+ hours last week (0 if not working)
- `full_time`: 0 = no or not working (ref), 1 = usually ≥ 35 h/week
- `days_worked_wk`: 0–7 days (0 if not working)

**Health behaviours**
- `smoking_status`: Never (ref), Former, Current
- `drinks_per_week`: 0 and up (right-skewed)
- `mvpa_min_per_week`: minutes of moderate-to-vigorous activity, 0 and up (right-skewed)
- `sedentary_min`: 0–1,380 minutes per day

**Chronic conditions** (0 = no (ref), 1 = yes): `cardiovascular_disease`, `hypertension`, `diabetes`,
`cancer`, `copd`, `arthritis`, `asthma`, `thyroid`, `liver_condition`

**Not adjusted for:** `sleep_hours_avg` (possible mediator), BMI and waist (mediators), seeing a
mental-health professional (a consequence of Y). Antidepressant use is not available in the public data
(limitation).


### Preprocessing

- **Code and output:** `scripts/data_cleaning.Rmd` writes `data/sjl_dep.csv` (5,064 rows × 35 columns: id,
  `sjl_ge1h`, `sjl_hours`, `phq9_score`, 30 candidates, `sleep_hours_avg`) and `data/sjl_dep_complete.csv`
  (the 4,307 complete cases). Raw downloads are cached in
  `data/raw_sjl.csv`. NHANES codes and derivations are in `doc/data_description.md` §1.
- **Coding:** binary variables are 0/1 (1 = yes). Multi-level factors are saved as text labels; re-create
  them with `factor(x, levels = ...)` after `read.csv()`. Refused / don't-know answers are NA.
- **Sample flow:** 11,933 in DEMO_L → 8,860 MEC-examined → 6,064 aged ≥ 20 → 6,023 not pregnant → 5,885
  with SJL → 5,064 with complete PHQ-9.
- **Treatment:** mid-sleep = (sleep time + sleep hours / 2) mod 24, for weekdays (SLQ300, SLD012) and
  weekends (SLQ320, SLD013). `sjl_hours` = |weekend − weekday mid-sleep| on the 24-h clock (Wittmann et al.
  2006); for example, 23:00 + 7 h vs 01:00 + 9 h gives 02:30 vs 05:30, so 3 h. `sjl_ge1h` = 1 if
  `sjl_hours` ≥ 1 (Roenneberg et al. 2012). 39.7% are treated; mean SJL 0.92 h, median 0.5 h.
- **Treatment caveats:** NHANES asks about weekdays vs weekends, not workdays vs free days; it asks when
  people go to sleep, not when they fall asleep; weekend catch-up sleep is not corrected for.
- **Outcome:** `phq9_score` = sum of DPQ010–DPQ090, NA if any item is missing (Kroenke et al. 2001).
- **Work variables** (OCQ_L): `work_status` combines current work (OCD150) with the main reason for not
  working (OCQ383); `full_time` uses OCQ180 and OCQ210.
- **Missing data:** `income_poverty_ratio` 11.8%, `food_insecure` 6.3%, all others ≤ 1%. 4,307 of 5,064
  participants (85%) have all 30 covariates. The analysis uses these complete cases only.
- The target is the ACE in the analytic sample, therefore survey weights are omitted.
- keep the complete cases (4,307) and save as csv (`sjl_dep_complete.csv`) for the analysis (we assume missingness is non-informative, could be a limitation). Done in `scripts/data_cleaning.Rmd`.

### Exploratory analysis (unadjusted)

Done in `scripts/data_cleaning.Rmd` §9; outputs in `results/eda/`.

- report missingness
- build table 1. with complete data, then check balance (ASMD with `std.diff`) for all covariates before any weighting (w = 1).
- Compute naive difference in mean PHQ-9 in trt and ctrl grps.

## Causal analysis plan

Code: `scripts/analysis.Rmd`, one section per step. Outputs: `results/analysis/`. `set.seed(931)`

---

### Overview

#### 1. Naive estimate
- fit an unadjusted linear model, `lm(Y ~ A)`.

#### 2. Propensity score (PS) model
- fit the PS model with outcome-adaptive lasso (OAL) for variable selection; clip PS to [0.01, 0.99].
- check PS overlap in trt vs. ctrl group (histogram, PS range).
- compute stabilized IPW weights: $sw = A \cdot \frac{P(A=1)}{PS} + (1-A) \cdot \frac{P(A=0)}{1-PS}$
- plot boxplot of stabilized weights by trt vs. ctrl grp, truncate extreme weights at 10 (if any).
- check covariate balance before and after weighting, visualize with love plot (ASMD < 0.2 is considered balanced).

#### 3. Estimate ACE (OAL PS)
- **IPW** with stabilized weights (using `survey`).
- **Doubly robust estimation (AIPW):** linear outcome models $m_1(X)$, $m_0(X)$ per group,
  $ACE = \text{mean}\left[ m_1 - m_0 + \frac{A(Y - m_1)}{PS} - \frac{(1-A)(Y - m_0)}{1-PS} \right]$
- **Matching** (`Matching::Match`): 1:1 nearest neighbour matching on the logit PS, with replacement,
  caliper = 0.2 SD of the logit PS, bias-adjusted. check balance in the matched sample, report Abadie–Imbens SE.
- **Stratification** (PS quintiles): ACE = average of the within-quintile mean differences, weighted by stratum size.
- **(extension) causal ML: Super Learner (SL) + TMLE**, using the complete data and all 30 covariates (no variable selection).
  - Super Learner: 10-fold cross-validated ensemble of `SL.mean`, `SL.glm`, `SL.glmnet` (lasso), `SL.ranger` (random forest),
    fitted for the outcome model $E[Y \mid A, X]$ and the PS model $g(X) = P(A = 1 \mid X)$.
  - cross-fitting (K = 5 folds): each person's initial Q and g come from SL fits that did not use that
    person. In-sample SL predictions overfit (ranger nearly memorizes the data), which separates the PS
    of the two groups and makes the influence-function SE too small.
  - TMLE (g-computation with correction):
    1. initial outcome predictions from SL under A = 1 and A = 0
    2. clever covariate from the SL PS: $H = \frac{A}{g(X)} - \frac{1-A}{1-g(X)}$
    3. targeting step: one-parameter fluctuation of the initial predictions along H to remove leftover confounding bias
    4. ACE = mean of the updated predictions under A = 1 minus A = 0
  - doubly robust, SE from the influence function.

#### 4. Inference
- bootstrap SE (B = 500), refitting the full pipeline (OAL, weights, IPW, AIPW, stratification) in each replicate.
- matching: Abadie–Imbens SE; TMLE: influence-function SE.
- plot the ACE estimates (forest plot).

#### 5. Limitations
- cross-sectional design (reverse causation possible).
- some behaviours and chronic conditions may be mediators.
- unmeasured confounding possible (e.g., no antidepressant data).
- complete case analysis assumes missingness is unrelated to PHQ-9 given covariates (MAR).
- NHANES survey weights not applied, so the estimate is the in-sample ACE only.


### Implementation Steps

References: **guide** = `reference/causal_analysis_guide.md` (built from the PS case study) and
`reference/causal_analysis_template.R`; **A4Q3** = the NHEFS assignment code (IPW, matching, DR, bootstrap).

0. **Configuration.** Load the packages (`oalasso`, `survey`, `Matching`, `SuperLearner`, `tmle`, `ranger`,
   `ggplot2`, `here`). Define the globals at the top: `set.seed(931)`, `out_dir = here("results",
   "analysis")`, `B = 500`, `ps_clip = c(0.01, 0.99)`, `w_cap = 10`, `asmd_ok = 0.1`, `asmd_max = 0.2`,
   and `X_vars` (the 30 candidate covariates).

1. **Load data.** Read `data/sjl_dep_complete.csv` (4,307 × 35) with `here::here()`. Re-create the
   factors with the levels in `doc/data_description.md` §1. The EDA (missingness, Table 1, raw ASMD with
   `std.diff(u, A, w = 1)`, naive difference) is already in `scripts/data_cleaning.Rmd` §9 and
   `results/eda/`; reuse its `std.diff` (A4Q3; guide §5.2).

2. **Naive estimate.** `lm(phq9_score ~ sjl_ge1h)`. Benchmark only (guide §2).

3. **PS model (OAL).** `oalasso::oal(A ~ 30 covariates, data, outcome = ~ phq9_score, clip = c(0.01, 0.99))`
   (guide §3.5.1). The package standardizes the covariates, gets β̃ from `lm(Y ~ A + Xs)`, uses the penalty
   factor |β̃|^(−γ) over the Shortreed–Ertefaie grid (λₙ = n^δ, γ = 2(3 − δ)), fits the lasso logistic
   model of A, chooses the fit with the smallest wAMD and clips the PS. The outcome is never a predictor
   of A. Save the selected covariates (`$selected`) and the coefficient path (`$coef.path`). The manual
   `glmnet` version (guide §3.5) gave the same choice (max PS difference 0.0007).

4. **Overlap.** PS histograms by group and the PS range in each group (A4Q3 (1); guide §3.2).

5. **Stabilized weights.** $sw = A \cdot P(A=1)/PS + (1-A) \cdot P(A=0)/(1-PS)$. Plot the histogram, cap at
   10 with `pmin(sw, 10)`, and report how many were capped (A4Q3 (2); guide §8.1).

6. **Balance.** ASMD for all 30 covariates before (w = 1) and after weighting (capped sw) with `std.diff`;
   love plot. ASMD < 0.1 is good, < 0.2 is acceptable. If a covariate OAL keeps has ASMD ≥ 0.2, go back
   to step 3 and add interactions, splines or transformations. Report OAL-dropped covariates that stay
   imbalanced.

7. **Estimate the ACE** with the OAL PS.
   - **IPW:** `svyglm(phq9_score ~ sjl_ge1h, design = svydesign(ids = ~1, weights = ~sw))`; the
     coefficient of `sjl_ge1h` is the ACE (guide §4.3).
   - **AIPW:** fit `lm(Y ~ X)` in each arm on the OAL-selected covariates, predict m₁ and m₀ for everyone,
     and plug into the AIPW formula in the overview (same form as `dr.est()` in A4Q3; guide §4.4).
   - **Matching:** `Match(Y, Tr = A, X = qlogis(PS), M = 1, replace = TRUE, estimand = "ATE",
     caliper = 0.2, BiasAdjust = TRUE, Z = covariate matrix)`. `Z` makes the bias adjustment use the
     covariates, not only the PS (A4Q3 (3); guide §4.6). Report `ndrops`: the caliper drops unmatched
     units, which shifts the estimand slightly. Check balance in the matched sample with
     `index.treated`, `index.control` and `weights`. Report the Abadie–Imbens SE.
   - **Stratification:** cut the PS at its quintiles and check that each stratum has both groups.
     ACE = Σₖ (nₖ/n)(Ȳ₁ₖ − Ȳ₀ₖ). Check balance within each stratum (guide §4.2, §5.3).
   - **TMLE + Super Learner (extension):** split the data into K = 5 folds. In each fold, fit
     `SuperLearner()` (V = 10, `lib = c("SL.mean", "SL.glm", "SL.glmnet", "SL.ranger")`, ranger with
     `num.threads`) on the other folds for Q(A, X) and g(X), and predict Q(1, X), Q(0, X) and g(X) for the
     held-out fold. Then `tmle(Y, A, W = all 30 covariates, Q = cbind(Q0, Q1), g1W = g, gbound = 0.01)`
     does the targeting step. Report the ACE with its influence-function SE and 95% CI, the SL weights
     and CV risks, and check the overlap of the cross-fitted PS.

8. **Inference.**
   - Bootstrap with B = 500, refitting the whole pipeline in every replicate: OAL selection, clipping,
     stabilized weights with the cap at 10, then IPW, AIPW and stratification. SE = SD of the replicates;
     95% CI = estimate ± 1.96 SE, with the percentile CI as a check (A4Q3; guide §6.1). The resample
     indices are drawn upfront with the seed, and the replicates run in parallel with `parLapply()`,
     so the results match a serial run.
   - Matching: Abadie–Imbens SE. TMLE: influence-function SE.
   - Forest plot of naive, IPW, AIPW, matching, stratification and TMLE, each with its 95% CI.

9. **Report** (save to `results/analysis/`).
   - Tables: Table 1; missingness; OAL-selected covariates; balance (raw, IPW, matched, by stratum); ACE
     estimates with SE and 95% CI.
   - Figures: PS overlap, weight histogram, love plot, forest plot.
   - Limitations: see Overview §5.

**Packages to install:** `oalasso`, `SuperLearner`, `tmle`, `ranger`.
