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

## Next
- Run the variable selection and fit the propensity-score model.
- Check that the two groups overlap and are balanced after adjustment.
- Estimate the effect with at least two propensity-score methods, with standard errors.
- Handle the missing income values (about 12%).
- Write the report.
