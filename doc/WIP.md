# Where we are

## Question
Does social jetlag of at least one hour (going to bed and waking up at different times on weekends than
on weekdays) raise depression scores (PHQ-9, 0–27) in US adults? We answer it with propensity-score
methods on NHANES 2021–2023. The full plan is in `doc/method.md`.

## Done
- Picked the question and a single outcome (the full PHQ-9 score; the PHQ-9 ≥ 10 version was dropped).
- Built the dataset: `scripts/data_cleaning.Rmd` downloads NHANES and writes `data/sjl_dep.csv`
  (5,064 adults, 35 columns). Categories have readable labels; yes/no variables are 0/1.
- Collected a broad set of 30 candidate covariates (demographics, income and insurance, work schedule,
  health behaviours, chronic conditions). A variable-selection method will pick the ones that go into
  the propensity-score model.
- First look at the data: people with social jetlag are much younger (about 14 years) and more often
  employed than those without it. Before any adjustment, their PHQ-9 is about 0.65 points higher.
  Because age and employment differ so much, this raw gap is not yet a causal answer.
- Wrote the analysis plan (`doc/method.md`, "Causal analysis plan": an overview plus implementation
  steps 0–9). We use the 4,307 people with no missing covariates. The outcome-adaptive lasso picks the
  variables for the propensity score. That score feeds four estimators: weighting (stabilized weights,
  capped at 10), a doubly robust estimator, matching and stratification. TMLE with Super Learner (a
  machine-learning ensemble) is an extra check.
- Exploratory analysis in `scripts/data_cleaning.Rmd`, which also saves the 4,307 complete cases to
  `data/sjl_dep_complete.csv`. In the complete cases, PHQ-9 is 0.70 points higher with social jetlag
  (4.41 vs 3.71). Before weighting, 14 of 46 covariate terms have ASMD ≥ 0.2; the largest are being
  retired, age and the work variables (`results/eda/balance_raw.csv`).

## Next
1. Install `SuperLearner`, `tmle` and `ranger`.
2. Write `scripts/analysis.Rmd` following implementation steps 0–9.
3. Fit the propensity score with the outcome-adaptive lasso; check overlap, the weights, and balance.
4. Estimate the effect with weighting, the doubly robust estimator, matching and stratification;
   bootstrap the standard errors (500 resamples).
5. Run TMLE and draw the forest plot of all the estimates.
6. Write the report.
