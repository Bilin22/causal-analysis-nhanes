
## Motivation

- Depression is one of the most common health conditions in the United States. Identifying modifiable risk factors is therefore a public health priority. Sleep timing is an attractive candidate.


## Background

- Social jetlag is the misalignment between a person's internal body clock and socially imposed schedules: on workdays people sleep according to work or school times, whereas on free days they sleep closer to their biological preference.

- social jetlag: absolute difference between mid-sleep on weekends and on weekdays on 24-hour clock.


## Causal Question 

**What is the effect of having at least 1 hr of social jetlag on depression score among US adults aged above 20?**

- study cohort: US adults as sampled by NHANES August 2021–August 2023. The analytic sample is participants who: 1) are aged >= 20; 2) completed the mobile examination centre (MEC) visit; 3) were not pregnant; and 4) have complete sleep-timing and PHQ-9 data
- treatment: social jetlag of at least 1hr
- outcome: PHQ-9 total score (0-27), higher scores mean more depressive symptoms over the past two weeks. A secondary binary outcome is PHQ-9 ≥ 10 (clinically relevant depression).
- causal estimand: average causal effect (the difference in mean PHQ-9 score if everyone in the population had social jetlag ≥ 1 h versus if no one did)


## Identification Assumptions

1. consistency: the observed PHQ9 score equals the potential outcome given the social jetlag status the participant has.
2. no interference (SUTVA): participants are sampled from different household, so it is plausible that one participant's social jetlag status doesn't change another's PHQ-9 score.
3. positivity: there's no covariate pattern forces or prevents social jetlag (therefore 0 < P(A=1|X= x) < 1).
4. strongly ignorable treatment assignment (SITA): we picked the covariates for initial inclusion based on domain knowledge, therefore, we assume that there's no unmeasured confounders. (Among adults with the same covariates, their PHQ9 score is independent of their social jetlag status.)



## Analysis Plan

### initial inclusion of variables justification

The initial analysis dataset was built from 14 NHANES August 2021–August 2023 files and contains the treatment, the outcome and 30 candidate covariates. The treatment, social jetlag of at least one hour, was derived from usual sleep times and sleep durations on weekdays and weekends (Sleep Disorders questionnaire). The outcome, the PHQ-9 score, was the sum of the nine items of the Depression Screener. A variable was included as a candidate covariate if it was measured before social jetlag and plausibly affects social jetlag, depressive symptoms, or both. 

The candidate set is intentionally broad: it contains likely confounders, variables that may predict only depressive symptoms, and variables that may predict only social jetlag. 


**Treatment and outcome**
- `sjl_ge1h`: binary. 0 = social jetlag < 1 h (ref), 1 = ≥ 1 h
- `phq9_score`: discrete numeric, treated as continuous. 0–27 points

**Demographics**
- `age`: continuous. 20–80 years (80 = 80+)
- `gender`: binary. Male (ref), Female
- `race`: categorical, 6 levels. NH White (ref), Mexican American, Other Hispanic, NH Black, NH Asian, Other/multiracial
- `education`: categorical, 3 levels. Less than high school (ref), High school/GED, Some college or more
- `married`: binary. 0 = not married/partnered (ref), 1 = married or living with partner
- `household_size`: discrete numeric. 1–7 (7 = 7+)
- `born_us`: binary. 0 = born outside US (ref), 1 = born in US
- `veteran`: binary. 0 = no (ref), 1 = yes
- `season`: binary. Nov–Apr (ref), May–Oct

**Socioeconomic factors**
- `income_poverty_ratio`: continuous. 0–5 (5 = 5 or more)
- `insured`: binary. 0 = no (ref), 1 = yes
- `food_insecure`: binary. 0 = full/marginal food security (ref), 1 = low/very low
- `routine_care`: binary. 0 = no usual place (ref), 1 = has a usual place

**Work schedule**
- `work_status`: categorical, 6 levels. Working (ref), Retired, Student, Homemaker, Unable to work, Other/looking for work
- `hours_worked`: continuous. 0–80+ hours last week (0 if not working)
- `full_time`: binary. 0 = no or not working (ref), 1 = usually ≥ 35 h/week
- `days_worked_wk`: discrete numeric. 0–7 days (0 if not working)

**Health behaviours**
- `smoking_status`: categorical, 3 levels. Never (ref), Former, Current
- `drinks_per_week`: continuous, right-skewed. 0 and up, drinks per week
- `mvpa_min_per_week`: continuous, right-skewed. 0 and up, minutes per week
- `sedentary_min`: continuous. 0–1,380 minutes per day

**Chronic conditions** (all binary: 0 = no (ref), 1 = yes)
- `cardiovascular_disease`
- `hypertension`
- `diabetes`
- `cancer`
- `copd`
- `arthritis`
- `asthma`
- `thyroid`
- `liver_condition`





### data preprocessing

Code: `scripts/data_cleaning.Rmd`. Output `data/sjl_dep.csv`: 5,064 rows × 36 columns (id,
treatment, two outcomes, the 30 candidate covariates listed above, and `sleep_hours_avg`).
Raw NHANES downloads are cached in `data/raw_sjl.csv`. Variable derivations and NHANES codes are in
`doc/data_description.md` §0.

**Coding.** Binary variables are 0/1 (1 = yes). Multi-level categorical variables (gender, race,
education, season, work_status, smoking_status) are factors written to the CSV as text labels, with the
reference level listed first above; re-create them with `factor(x, levels = ...)` after `read.csv()`.
NHANES refused / don't-know codes are set to NA.

**Treatment A = `sjl_ge1h`** (social jetlag ≥ 1 h), from `SLQ_L`.
- Mid-sleep = (sleep time + sleep hours / 2) mod 24, for weekdays (SLQ300, SLD012) and weekends (SLQ320, SLD013).
- `sjl_hours` = |weekend mid-sleep − weekday mid-sleep| on the 24-h clock (Wittmann et al. 2006). Example: 23:00 + 7 h vs 01:00 + 9 h → 02:30 vs 05:30 → 3 h.
- `sjl_ge1h` = 1 if `sjl_hours` ≥ 1 h (Roenneberg et al. 2012). 39.7% treated; mean SJL 0.92 h (median 0.5 h).
- Caveats: NHANES asks weekdays vs weekends (not workdays vs free days); "time you go to sleep" rather than sleep onset; weekend catch-up sleep is not corrected (Jankowski 2017 sleep-corrected SJL = possible sensitivity check).

**Outcome Y = `phq9_score`** (0–27), sum of DPQ010–DPQ090, NA if any item missing (Kroenke et al. 2001). Secondary: `phq9_ge10` = 1 if PHQ-9 ≥ 10 (12.2%).

**Estimand:** ACE = E[Y(1)] − E[Y(0)].

**Sample:** DEMO_L 11,933 → MEC examined 8,860 → age ≥ 20 6,064 → not pregnant 6,023 → SJL observed 5,885 → PHQ-9 complete 5,064.

**Work-schedule variables** (`OCQ_L`): `work_status` combines current work (`OCD150`) with the main reason for not working (`OCQ383`); `hours_worked` (`OCQ180`) and `days_worked_wk` (`OCQ215`) are 0 for people not working; `full_time` = usually ≥ 35 h/week (`OCQ180`, `OCQ210`).

**Not adjusted:** `sleep_hours_avg` (possible mediator), BMI/waist (mediators), seeing a mental-health professional (consequence of Y). Antidepressant use is not available (no drug names in the public RXQ_RX_L) → limitation.

**Missing data:** income_poverty_ratio 11.8%, food_insecure 6.3%, all others ≤ 1% (`results/eda/missingness.csv`). 4,307 of 5,064 participants (85%) have all 30 covariates. Handle income_poverty_ratio with IPW for missingness (template §12).

**Survey weights: not used (decided 2026-11-29).** The target is the sample ATE among the 5,064 analytic participants (internal validity), not a nationally representative effect. The survey design variables (`WTMEC2YR`, `SDMVPSU`, `SDMVSTRA`) are not included in the dataset, and no survey-weighted sensitivity analysis is run. Oversampled characteristics (age, race/ethnicity, income) are in the PS model. Limitations to state: results apply to the analytic sample, not the US adult population, and SEs ignore NHANES clustering.

**EDA (unadjusted, `results/eda/`):** biggest imbalances are work_status (SMD 0.97), age (0.93; treated are 14 years younger), hours_worked (0.76), full_time (0.76), days_worked_wk (0.74), arthritis (0.42), cancer (0.38), race (0.37), cardiovascular_disease (0.32). The three work-hours variables overlap heavily, which the variable selection should handle. Naive difference in PHQ-9: +0.65 (unweighted; this is the reference for the main analysis).

### causal inference method plan

Follows `reference/causal_analysis_guide.md` (guide) and `reference/causal_analysis_template.R` (template).
Code: `scripts/analysis.Rmd`, one section per step; outputs go to `results/analysis/`. `set.seed(931)`.

**Overview**
- **Two PS models**, both with built-in variable selection:
  - **OAL** (outcome-adaptive lasso; main): keeps confounders and outcome predictors, drops instruments.
  - **GBM** (boosted trees tuned for balance): picks variables, non-linear terms and interactions
    automatically.
  - A plain logistic model on all candidates is a benchmark only.
- **Four PS methods**, each applied with both PS models: (A) matching, (B) stratification, (C) IPW,
  (D) doubly robust. IPW and DR are primary; matching and stratification check that the answer does not
  depend on how the PS is used. G-computation is an outcome-model reference.
- Steps 1–5 build and check the PS without looking at the effect estimate. Steps 6–10 estimate the effect.

**Steps**

1. **Load and prepare the data**
   - `read.csv(here::here("data", "sjl_dep.csv"))`; re-create the factors with the levels in
     `doc/data_description.md` §0.
   - Add `age²`, `log1p(drinks_per_week)` and `log1p(mvpa_min_per_week)` to the 30 candidates.

2. **Weight for missing covariates** (guide §8.6, template §12)
   - R = 1 if all candidates are observed (expected 4,307 of 5,064).
   - Fit `glm(R ~ sjl_ge1h + phq9_score + fully observed covariates, binomial)`; report which predictors are
     significant (evidence against MCAR).
   - `w_obs = 1 / fitted(...)`. Keep the complete cases only. **`w_obs` multiplies every weight below.**
   - Check: `stopifnot(nrow(cc) == 4307, all(is.finite(w_obs)))`.

3. **Naive estimate** (guide §2)
   - `lm(phq9_score ~ sjl_ge1h)`, with and without `w_obs`. Benchmark only (EDA: +0.65).

4. **Fit the PS models** (the outcome is never a predictor)
   - **4a. OAL** (guide §3.5, template §3b, manual `glmnet` version):
     (i) `lm(Y ~ A + scaled X)` gives the coefficients β̃;
     (ii) penalty factor = |β̃|^(−γ);
     (iii) `glmnet(X, A, family = "binomial", penalty.factor, weights = w_obs)` over the Shortreed–Ertefaie
     grid;
     (iv) choose λ by the smallest wAMD.
     Output: the selected covariates and the coefficient path.
   - **4b. GBM** (guide §3.4, template §3b, `lightgbm`): `lgb.Dataset(X, label = A, weight = w_obs)`;
     learning rate 0.01, depth 2, up to 3,000 trees; compute the IPW weights every 25 trees and keep the
     number of trees with the smallest mean ASMD. Output: balance-path plot and variable importance.
     (`twang::ps(..., sampw = w_obs)` is a one-call alternative.)
   - **4c. Benchmark:** `glm(A ~ all candidates, binomial, weights = w_obs)`.
   - Clip every PS to [0.01, 0.99].

5. **Check overlap and balance** (guide §3.2, §5). Do this before reading any effect estimate.
   - Overlap: PS histograms by group for OAL and GBM; weight summary (max, number > 10).
   - Balance: `std.diff` ASMD on all 30 covariates (each factor level separately), raw vs weighted
     (weights = `w_obs × IPTW`). Love plot with raw, OAL and GBM.
   - Pass: ASMD < 0.1 on every covariate the model uses. Covariates OAL drops as instruments may stay
     imbalanced; say so.
   - Fail: go back to step 4 (add interactions or splines to the OAL candidates; change the GBM depth).
     Choose by balance only.

6. **Estimate the ACE with the four PS methods** (with the OAL PS, then the GBM PS)
   - **(A) Matching** (guide §4.1): 1:1 nearest-neighbour PS matching with replacement, ATE:
     `Matching::Match(Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATE", weights = w_obs)`.
     Check balance in the matched sample (`std.diff` with the match weights).
   - **(B) Stratification** (guide §4.2): cut the PS into quintiles; difference in mean Y within each
     stratum; ACE = average over strata. Check balance within strata.
   - **(C) IPW (Hájek)**, primary (guide §4.3): w = `w_obs` × [A/PS + (1 − A)/(1 − PS)];
     ACE = weighted mean of Y among the treated − weighted mean among the controls.
     No separate MSM is needed: A is binary, so IPW already equals the saturated MSM E[Yᵃ] = ψ₀ + ψ₁a.
   - **(D) Doubly robust (AIPW)**, primary (guide §4.4): fit `lm(Y ~ X)` separately in each arm (weighted by
     `w_obs`) to get m₁(X), m₀(X); ACE = mean[(AY − (A − PS)m₁)/PS] − mean[((1 − A)Y + (A − PS)m₀)/(1 − PS)],
     averaged with `w_obs`.
   - Reference: g-computation `lm(Y ~ A * X)`, averaging the predicted Y(1) − Y(0) (guide §4.5).

7. **Standard errors and CIs** (guide §6)
   - Write `run_pipeline(d)` = steps 2, 4 and 6 on a data set; it returns every estimate.
   - OAL: bootstrap B = 1,000, calling `run_pipeline()` on each resample (re-selecting the variables each
     time); percentile 95% CI.
   - GBM: bootstrap B = 200, re-tuning the number of trees each time (slow).
   - Matching: also the Abadie–Imbens SE from `Match()`. DR: also the influence-function SE.

8. **Secondary outcome `phq9_ge10`** (guide §8.2)
   - Same PS and weights. Marginal risks p̂₁, p̂₀ from IPW and DR (logistic outcome models) → RD = p̂₁ − p̂₀,
     RR = p̂₁/p̂₀. Bootstrap CIs as in step 7.

9. **Sensitivity analyses** (guide §8.1, §8.11)
   - Weights truncated at the 1st/99th percentiles (also inside the bootstrap).
   - PS trimmed to [0.1, 0.9]. The estimand becomes the overlap population; label it.
   - Complete cases without `w_obs`.
   - E-value for the estimate and the CI limit: RR ≈ exp(0.91 × ACE / SD(Y)) for PHQ-9; the RR directly for
     `phq9_ge10`.

10. **Report tables and figures** (`results/analysis/`)
    - Tables: covariates selected by OAL (and GBM importance); balance (raw / OAL / GBM / matched);
      effect estimates (rows = naive + four methods + g-computation; columns = OAL, GBM; each ACE with SE
      and 95% CI); secondary RD/RR; sensitivity analyses.
    - Figures: PS overlap, love plot, GBM balance path, forest plot of all estimates.
    - Limitations: cross-sectional data (depression may itself shift sleep timing); behaviours and chronic
      conditions in the pool may be mediators; no antidepressant data; weekdays vs weekends rather than
      workdays vs free days; sample ATE only (no survey design).

**Packages to install:** `lightgbm` (GBM); optionally `oalasso`, to check that the manual OAL matches the
package when all weights equal 1.


