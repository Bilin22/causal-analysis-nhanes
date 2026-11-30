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
before SJL and plausibly affects SJL, depressive symptoms, or both. The set is deliberately broad: it
contains likely confounders, variables that may predict only depression, and variables that may predict
only SJL. Variable selection in the PS step sorts them out. The reference level is listed first.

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
  `sjl_ge1h`, `sjl_hours`, `phq9_score`, 30 candidates, `sleep_hours_avg`). Raw downloads are cached in
  `data/raw_sjl.csv`. NHANES codes and derivations are in `doc/data_description.md` §0.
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
- **Survey weights:** not used (decided 2026-11-29). The target is the ACE in the analytic sample.

### Exploratory findings (unadjusted)

- Largest imbalances (SMD): `work_status` 0.97, `age` 0.93 (treated are 14 years younger), `hours_worked`
  0.76, `full_time` 0.76, `days_worked_wk` 0.74, `arthritis` 0.42, `cancer` 0.38, `race` 0.37,
  `cardiovascular_disease` 0.32.
- The three work-hours variables overlap heavily; variable selection should handle this.
- Naive difference in mean PHQ-9: +0.65.

## Analysis plan

Code: `scripts/analysis.Rmd`, one section per step. Outputs: `results/analysis/`. `set.seed(931)`.

**Overview**
- **Sample:** complete cases (4,307 of 5,064). This assumes missingness is unrelated to PHQ-9 once the
  covariates are accounted for; state it as a limitation.
- **PS model:** outcome-adaptive lasso (OAL), which keeps confounders and outcome predictors and drops
  variables that predict only treatment. A plain logistic model on all candidates is a benchmark.
- **Three PS methods:** matching, IPW and doubly robust (AIPW). IPW and AIPW are primary; matching checks
  that the answer does not depend on the method. G-computation comes free from the AIPW outcome models.
- **Causal ML check:** TMLE with Super Learner, which replaces the linear models with a small ensemble.
- Steps 1–4 build and check the PS without looking at any effect estimate.

**Steps**

1. **Load data.** Read `sjl_dep.csv`, re-create the factors, and keep the complete cases. Use the 30
   candidates as they are (no squared or log terms).

2. **Naive estimate.** `lm(phq9_score ~ sjl_ge1h)`. Benchmark only.

3. **Fit the PS models.** The outcome is never a predictor. Clip every PS to [0.01, 0.99].
   - **OAL** (`glmnet`): fit `lm(Y ~ A + scaled X)` to get coefficients β̃; set penalty factors to
     |β̃|^(−γ); fit a lasso logistic model of A on X over the Shortreed–Ertefaie grid; choose λ by the
     smallest weighted absolute mean difference (wAMD).
   - **Benchmark:** logistic regression of A on all candidates.

4. **Check overlap and balance.**
   - Overlap: PS histograms by group; weight summary (maximum, number above 10).
   - Balance: ASMD on all 30 covariates (each factor level separately), before and after weighting; love
     plot with raw, OAL and benchmark.
   - Pass: ASMD < 0.1 on every covariate OAL keeps. Covariates OAL drops may stay imbalanced; report them.
   - Fail: return to step 3 and add interactions, splines or transformations to the OAL candidates.

5. **Estimate the ACE** with the OAL PS.
   - **Matching:** 1:1 nearest-neighbour on the PS, with replacement, ATE (`Matching::Match`). Check balance
     in the matched sample.
   - **IPW (Hájek), primary:** weight = A/PS + (1 − A)/(1 − PS); ACE = weighted mean Y in treated − weighted
     mean Y in controls.
   - **AIPW, primary:** fit a linear outcome model in each arm to get m₁(X) and m₀(X); combine them with the
     PS in the AIPW formula.
   - **G-computation (reference):** ACE = mean of m₁(X) − m₀(X).
   - Also IPW with the benchmark PS, to show what variable selection changes.

6. **Standard errors and 95% CIs.** Bootstrap the whole pipeline (steps 3 and 5, redoing OAL selection) with
   B = 500; percentile CIs. Also report the Abadie–Imbens SE for matching and the influence-function SE
   for AIPW.

7. **TMLE with Super Learner.**
   - `tmle(Y, A, W = X, Q.SL.library = lib, g.SL.library = lib)` with
     `lib = c("SL.mean", "SL.glm", "SL.glmnet", "SL.ranger")`.
   - Report the ACE with its built-in 95% CI and check the overlap of its PS.

8. **Sensitivity analyses.**
   - Trim the PS to [0.1, 0.9]. The estimand becomes the overlap population; label it.
   - E-value for the estimate and its CI limit, with RR ≈ exp(0.91 × ACE / SD(Y)).

9. **Report.**
    - Tables: OAL-selected covariates; balance (raw, OAL, benchmark, matched); ACE estimates (naive,
      matching, IPW, AIPW, g-computation, TMLE, benchmark IPW; each with SE and 95% CI); sensitivity
      analyses.
    - Figures: PS overlap, love plot, forest plot of all estimates.
    - Limitations: cross-sectional data (depression may shift sleep timing); some behaviours and chronic
      conditions may be mediators; no antidepressant data; weekdays vs weekends instead of workdays vs free
      days; complete cases only; sample ACE only (no survey design).

**Packages to install:** `SuperLearner`, `tmle`, `ranger`; optionally `oalasso`, to check the manual OAL
against the package.
