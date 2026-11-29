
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
- `sedentary_min`: continuous. 0–1,440 minutes per day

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
- `sjl_ge1h` = 1 if `sjl_hours` ≥ 1 h (Roenneberg et al. 2012). 39.7% treated; mean SJL 1.0 h.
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


