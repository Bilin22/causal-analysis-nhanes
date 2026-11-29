# Where we are

## Question
Does social jetlag of at least one hour (going to bed and waking up at different times on weekends than
on weekdays) raise depression scores (PHQ-9, 0–27) in US adults? We answer it with propensity-score
methods on NHANES 2021–2023. The full plan is in `doc/method.md`.

## Done
- Picked the question and the outcome (the full PHQ-9 score).
- Built the dataset: `scripts/data_cleaning.Rmd` downloads NHANES and writes `data/sjl_dep.csv`
  (5,064 adults, 36 columns). Categories have readable labels; yes/no variables are 0/1.
- Collected a broad set of 30 candidate covariates (demographics, income and insurance, work schedule,
  health behaviours, chronic conditions). A variable-selection method will pick the ones that go into
  the propensity-score model.
- First look at the data: people with social jetlag are much younger (about 14 years) and more often
  employed than those without it. Before any adjustment, their PHQ-9 is about 0.65 points higher.
  Because age and employment differ so much, this raw gap is not yet a causal answer.

- Wrote the step-by-step analysis plan (`doc/method.md`, "causal inference method plan"). Two
  propensity-score models pick the variables themselves: outcome-adaptive lasso (main) and boosted trees
  (GBM). Each is used with four methods: matching, stratification, inverse probability weighting and a
  doubly robust estimator.

## Next
1. Write `scripts/analysis.Rmd` following the plan, steps 1–10.
2. Weight the complete cases for the missing income values (about 12%).
3. Fit the propensity-score models (OAL, GBM, plain logistic) and check overlap and balance.
4. Estimate the effect with the four methods and bootstrap standard errors.
5. Run the secondary outcome (PHQ-9 ≥ 10) and the sensitivity analyses.
6. Write the report.
