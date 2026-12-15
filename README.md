# Causal Inference with NHANES 2021–2023

An interesting causal inference project with NHANES 2021–2023 cycle.

**Final report:** [`report/NHANES_causal_analysis_report.pdf`](report/NHANES_causal_analysis_report.pdf)
(R code appendix included). Knitted scripts: [`scripts/data_cleaning.pdf`](scripts/data_cleaning.pdf),
[`scripts/analysis.pdf`](scripts/analysis.pdf).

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
30 candidate covariates. The outcome-adaptive lasso picks the ones that enter the propensity score.
- **Demographics:** age, gender, race, education, married, household size, born in US, veteran,
  season of exam.
- **Socioeconomic:** income-to-poverty ratio, insured, food insecure, routine place for care.
- **Work schedule:** work status, hours worked, full time, days worked per week.
- **Health behaviours:** smoking status, drinks per week, physical activity, sedentary minutes.
- **Chronic conditions:** cardiovascular disease, hypertension, diabetes, cancer, COPD, arthritis,
  asthma, thyroid, liver condition.

Sleep duration, BMI and waist are possible mediators, so they are not adjusted for.

## Methods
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
1. **Propensity score with variable selection.** The outcome-adaptive lasso (OAL) keeps the
   covariates that predict depression and drops those that only predict social jetlag.
2. **Four propensity-score estimators:** inverse probability weighting (IPW), doubly robust AIPW,
   matching and stratification. Balance is checked with standardized mean differences.
3. **Extension:** TMLE with Super Learner, a machine-learning doubly robust estimator.
4. **Inference:** 500 bootstrap samples that refit the whole pipeline, with all estimates compared
   in one forest plot.

Full plan in `doc/method.md`, variable definitions in `doc/data_description.md`.

## Summary of findings
**Main result: after adjustment, social jetlag ≥ 1 h has a small effect on PHQ-9 that is not
statistically significant.** Every method puts the ACE at 0.1–0.3 points, and every 95% CI includes 0.
| Method | ACE | SE | 95% CI | p | SE type |
|---|---|---|---|---|---|
| Naive (unadjusted) | 0.70 | 0.14 | 0.42 to 0.98 | < 0.001 | OLS |
| IPW | 0.18 | 0.17 | −0.15 to 0.51 | 0.29 | bootstrap |
| Matching | 0.19 | 0.22 | −0.25 to 0.62 | 0.40 | Abadie–Imbens |
| Stratification | 0.30 | 0.17 | −0.03 to 0.62 | 0.07 | bootstrap |
| AIPW | 0.15 | 0.17 | −0.19 to 0.49 | 0.39 | bootstrap |
| TMLE + Super Learner | 0.10 | 0.15 | −0.19 to 0.40 | 0.49 | influence function |

Source: `results/analysis/ace_estimates.csv`.

- **The raw gap is mostly confounding.** People with social jetlag score 0.70 points higher before
  adjustment, but they are also much younger (45 vs 60 years) and far more often working (77% vs 42%).
  Once the groups are balanced, the gap shrinks to about 0.1–0.3.
- **The effect is small even at its upper limit.** The largest upper CI limit is 0.62 points on a 0–27
  scale, well below a clinically meaningful change.
- **The methods agree.** IPW, matching and AIPW give 0.15–0.19. Stratification is a bit higher (0.30),
  likely because some confounding remains within each of the five strata. TMLE is a bit lower (0.10).
- **The propensity score works well.** OAL keeps 34 of 40 covariate terms. Both groups cover the same
  PS range (0.03–0.91), so positivity holds. No stabilized weight reaches the cap of 10 (largest
  9.85). After weighting, all 46 terms have ASMD < 0.1 (largest 0.084, down from 1.56 before).
- **Inference.** The bootstrap (B = 500, refitting the whole pipeline) agrees with the influence-function
  SE for AIPW (both 0.17). TMLE uses 5-fold cross-fitting to avoid overfitting by the random forest.

These estimates are causal only under the assumptions in `doc/method.md` (no unmeasured confounding,
positivity, consistency, SUTVA). Running details and diagnostics are in `doc/WIP.md`.

## Getting started
```bash
git clone https://github.com/Bilin22/causal-analysis-nhanes.git
cd causal-analysis-nhanes
```

R packages:
```r
install.packages(c("nhanesA", "dplyr", "here", "tableone",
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
5. Never commit data (`*.rds`, `*.csv`, `*.xpt`) or knitted HTML from `scripts/`. The knitted PDFs in `scripts/` are tracked: commit them after re-knitting. `.gitignore` covers the rest, but check `git status` before committing.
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
