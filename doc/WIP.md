# WIP

## Decided question (2026-11-28)
**Social jetlag ≥ 1 h (`sjl_ge1h`) → PHQ-9 score (`phq9_score`)**;
propensity-score methods with PS variable selection. The outcome is the continuous PHQ-9 total (0–27),
not a binary depression indicator. Full statement in `doc/method.md`. This is candidate #1 below.

## Candidate causal questions considered (2026-11-27; not pursued except #1)
Prior NHANES work on each is association-only (regression, mostly 2017–2020 cycles);
our angle = newest cycle (2021–23) + causal design (PS / MSM / OAL) + a specific twist.

| # | Treatment → outcome | Extra files beyond core | Twist / novelty | Main threat |
|---|---|---|---|---|
| 1 | Social jetlag (≥1 h) → depressive symptoms (PHQ-9 score, continuous) | SLQ, DPQ | Prior NHANES sleep–depression work is association-only; we use the 2021–23 cycle + causal design (PS) | Reverse causation |
| 2 | {meets PA guideline} × {sitting ≥ 8 h} (4 groups) → CAP / LSM | PAQ, LUX | Multi-valued GPS: does exercise offset sitting? | Self-reported PA; BMI is a mediator |
| 3 | Coffee (0 / <2 / ≥2 cups) → LSM / CAP | DR1/2IFF, DRXFCD, LUX | Replicates Niezen 2022 (2017–18) in 2021–23 with PS + decaf as negative-control exposure | Sick-quitter bias; smoking confounding |
| 4 | Late caffeine (≥100 mg after 2 pm) → sleep duration / social jetlag | DR1/2IFF, SLQ | Uses eating-occasion times; rarely studied | Chronotype confounds timing |
| 5 | Sleep / social jetlag → CAP | SLQ, LUX | 2021–23 + causal design | Already studied in 2017–2020 |

Core files for all: DEMO, BMX, SMQ, ALQ, MCQ, DIQ, BPQ, HIQ, PAQ (+FSQ, GHB, HSCRP, BPXO as needed).

## Progress
- 2026-11-27: the (now deleted) prototype `scripts/build_analytic_dataset.R` derived variables for all options above, incl. coffee/decaf/tea cups and caffeine after 2 pm (from per-food files). Output saved to `data/` via `here::here()`. Not yet run.
- 2026-11-27: Extended `reference/causal_analysis_guide.md` (§0.1 strategy map, §4.5 g-computation / PS regression, §4.6 matching variants, §6.3 DR influence-function SE, §8 extensions) and `reference/causal_analysis_template.R` (4e–4f, Sections 9–14: stabilized/truncated weights, binary-outcome RD/RR/OR, continuous-treatment GPS MSM, IPW for missing covariates, NHANES survey weights, E-value). Relevant to the candidate questions: #1 continuous social jetlag → §8.3 / template §11; #2 and #3 multi-level exposure → §8.4; binary outcomes (e.g. steatosis) → §8.2 / template §10; `pir` missingness → §8.6 / template §12. Template tested end to end on A4 `nhefs2.csv` with all extensions on.
- 2026-11-28: **Question chosen: social jetlag ≥ 1 h → PHQ-9 score** (main analysis: PS methods with PS variable selection). Settled age ≥ 20. `scripts/data_cleaning.Rmd` now does the whole build (shared part + SJL section + EDA); prototype R script deleted. Output `data/sjl_dep.rds` (5,064 × 28), EDA in `results/eda/`. Fixed a bug carried from the prototype: `hypertension` was NA whenever no diagnosis and BP missing. Key EDA: age SMD 0.93 and employed SMD 0.76 unadjusted; naive PHQ-9 difference +0.46 (weighted). Next: PS model + variable selection (template §3, guide §3.1).

- 2026-11-28: CSV copies (`data/sjl_dep*.csv`) now store `race`/`educ`/`smoke` as integer codes 1..k (1 = reference level), with labels in `data/sjl_dep_codebook.csv`. The `.rds` files keep the factors. `race` is nominal: use dummies, not the code as a number.
- 2026-11-28: Saved SJL datasets now use readable column names (one new = old map at the save step: `id`, `psu`, `strata`, `weight_mec`, `sjl_ge1h`, `sjl_hours`, `phq9_score`, `education`, `income_poverty_ratio`, `household_size`, `us_born`, `smoking_status`, `drinks_per_week`, `mvpa_min_per_week`, `cardiovascular_disease`, `sleep_hours_avg`). `female` (0/1) replaced by factor `gender` (ref Male). CSVs: `gender`/`race` as text labels, `education`/`smoking_status` as codes 1..k (codebook). EDA results unchanged.
- 2026-11-28: Build outputs are CSV only (`data/sjl_dep.csv`, `data/sjl_dep_all.csv`, `data/sjl_dep_codebook.csv`); the `.rds` outputs are gone (the raw download cache `data/raw_sjl.rds` stays). Dropped `us_born` from the PS candidates (judged not relevant): 27 columns. EDA unchanged.
- 2026-11-28: Docs updated for the decided question (SJL ≥ 1 h → PHQ-9 score): question statement in `doc/method.md`, README summary, WIP/CLAUDE.md mark the other candidates as not pursued, `doc/data_description.md` intro filled in.
- 2026-11-28: Removed `phq8_nosleep` (PHQ-9 minus the sleep item) from the build and docs; it is not used as a sensitivity analysis. Dataset now 26 columns.
