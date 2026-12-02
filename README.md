# Causal Inference with NHANES 2021–2023

An interesting causal inference project with NHANES 2021–2023 cycle.

## Background and motivation
Depression is one of the most common health conditions in the US, so finding modifiable risk factors
matters for public health. Sleep timing is one candidate. **Social jetlag** is the mismatch between the
body clock and social schedules: on weekdays people sleep around work or school times, and on weekends
they sleep closer to their natural timing. We measure it as the absolute difference between weekend
and weekday mid-sleep on the 24-hour clock.

## Causal question
What is the effect of having at least 1 hour of social jetlag on depression score among US adults
aged 20 and over?
- **Treatment:** social jetlag ≥ 1 h (`sjl_ge1h`).
- **Outcome:** PHQ-9 total score (0–27, `phq9_score`).
- **Estimand:** average causal effect, ACE = E[Y(1)] − E[Y(0)], in the analytic sample (no survey
  weights).

## Study cohort
NHANES August 2021–August 2023. Participants aged ≥ 20 who completed the mobile examination centre
visit, were not pregnant, and have complete sleep-timing and PHQ-9 data: **n = 5,064**. The analysis
uses the **4,307** with all 30 covariates observed (complete cases).

## Variables included
30 candidate covariates; the outcome-adaptive lasso picks the ones that enter the propensity score.
- **Demographics:** age, gender, race, education, married, household size, born in US, veteran,
  season of exam.
- **Socioeconomic:** income-to-poverty ratio, insured, food insecure, routine place for care.
- **Work schedule:** work status, hours worked, full time, days worked per week.
- **Health behaviours:** smoking status, drinks per week, physical activity, sedentary minutes.
- **Chronic conditions:** cardiovascular disease, hypertension, diabetes, cancer, COPD, arthritis,
  asthma, thyroid, liver condition.

Sleep duration, BMI and waist are treated as possible mediators and are not adjusted for.

## Methods at a glance
```
naive estimate ─► OAL propensity score ─► overlap + stabilized weights ─► balance (ASMD)
                                    │
          ┌──────────────┬──────────┴───────┬────────────────┐
         IPW       AIPW (doubly robust)   matching    stratification
          └──────────────┴──────────┬───────┴────────────────┘
                                    │      + TMLE / Super Learner (extension)
                                    ▼
             bootstrap SEs (B = 500) ─► forest plot of all ACE estimates
```
1. **Propensity score with variable selection.** The outcome-adaptive lasso (OAL; Shortreed &
   Ertefaie 2017, `oalasso`) fits a lasso logistic model for treatment, with penalties that keep
   covariates related to the outcome (confounders and outcome predictors) and drop those that
   only predict treatment. The penalty is chosen by the smallest weighted absolute mean difference
   (wAMD). PS clipped to [0.01, 0.99].
2. **Checks.** PS overlap by group; stabilized IPW weights capped at 10; covariate balance before
   and after adjustment with absolute standardized mean differences (ASMD < 0.1 good, < 0.2
   acceptable) and a love plot.
3. **Four propensity-score estimators of the ACE.**
   - **IPW:** weighted difference in means with stabilized weights (`survey::svyglm`).
   - **AIPW (doubly robust):** linear outcome models per arm combined with the PS; consistent if
     either model is right.
   - **Matching:** 1:1 nearest neighbour on the logit PS, with replacement, caliper 0.2 SD,
     bias-adjusted, Abadie–Imbens SE (`Matching::Match`).
   - **Stratification:** PS quintiles, size-weighted average of within-stratum differences.
4. **Extension: TMLE + Super Learner.** A 10-fold ensemble (mean, GLM, lasso, random forest) fits
   both the outcome and the PS models on all 30 covariates, then a targeting step gives a doubly
   robust ACE with an influence-function SE (`tmle`).
5. **Inference.** Nonparametric bootstrap (B = 500) that refits the whole pipeline, OAL selection
   included, in every replicate. Results are compared in one forest plot.
6. **Assumptions.** Consistency, SUTVA, positivity and no unmeasured confounding (argued from
   subject-matter knowledge). Main limitations: cross-sectional data (reverse causation),
   possible unmeasured confounding (e.g. no antidepressant data), complete-case analysis.

Full plan in `doc/method.md`; variable definitions in `doc/data_description.md`; progress and
findings in `doc/WIP.md`.

## Progress so far
- **Unadjusted:** treated adults (40%) score 0.70 points higher on PHQ-9 (95% CI 0.42 to 0.99),
  but they are much younger and more often working, so this gap is not causal.
- **PS model:** OAL keeps 34 of 40 model terms; the two groups overlap over the whole PS range.
- **Balance:** after IPW, all 46 covariate terms have ASMD < 0.1 (before: 14 had ASMD ≥ 0.2). No
  weight needed capping.
- **Next:** ACE estimates from IPW, AIPW, matching, stratification and TMLE, with bootstrap SEs.

## Getting started
```bash
git clone https://github.com/Bilin22/causal-analysis-nhanes.git
cd causal-analysis-nhanes
```

R packages:
```r
install.packages(c("nhanesA", "dplyr", "purrr", "here", "tableone",
                   "oalasso", "survey", "Matching",
                   "glmnet", "SuperLearner", "tmle", "ranger", "ggplot2"))
```

## Data
The data are public NHANES files downloaded with `nhanesA`, and they are **not tracked in git**. Each collaborator rebuilds them locally:
1. Knit `scripts/data_cleaning.Rmd`. It writes `data/sjl_dep.csv` and `data/sjl_dep_complete.csv`,
   plus the unadjusted EDA in `results/eda/`.
2. Knit `scripts/analysis.Rmd`. It reads `data/sjl_dep_complete.csv` and writes to
   `results/analysis/`.

## Git workflow
1. Run `git pull` on `main` before starting work.
2. Work directly on `main`. Use a short feature branch and a pull request only when one is asked for (e.g. for a change that needs review first).
3. Commit small, focused changes. Start each message with a type prefix:
   - `feat:` new analysis, script, or feature
   - `fix:` bug fix
   - `docs:` documentation or notes (README, `doc/`, report text)
   - `chore:` maintenance (dependencies, `.gitignore`, repo setup)
   - `refactor:` code restructuring without changing results

   Example: `feat: add IPW estimate of PA effect on log CRP`
4. Push to `main` right after committing, so teammates pull the latest version.
5. Never commit data (`*.rds`, `*.csv`, `*.xpt`) or knitted outputs from `scripts/` (`.html`, `.pdf`). `.gitignore` covers these, but check `git status` before committing.
6. Keep the code runnable top to bottom from a fresh clone.

```bash
git checkout main && git pull
# ...edit, then:
git add <files> && git commit -m "feat: describe the change"
git push origin main
```

## Structure
- `scripts/`: `data_cleaning.Rmd` (data build + EDA) and `analysis.Rmd` (causal analysis)
- `data/`: local data (git-ignored)
- `results/`: figures and tables
- `report/`: final report
- `doc/`: working notes (data description, method, current progress in WIP)
- `reference/`: course propensity-score guide and R template
