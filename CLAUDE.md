# CLAUDE.md — NHANES 2021–2023 causal analysis

## Project
- Causal inference analysis of NHANES 2021–2023 (Aug 2021–Aug 2023 cycle, files with suffix `_L`).
- Spec: `931final project_2026.pdf`.
- Method requirement: **≥2 propensity-score approaches** (e.g. matching, IPW, stratification, doubly robust), or an MSM if the treatment isn't binary, or another method such as IV.
- Report: ≤15 pages, 12pt. Required sections: Introduction & problem, Assumptions, Method(s) & main results, Conclusion & discussion, Contribution of each member, References and an R code appendix (neither counts toward the page limit).
- Grading: originality of the question 4, appropriateness and sophistication of methods 10, writing 6.

## Status
- **Causal question (2026-11-28): social jetlag ≥ 1 h (`sjl_ge1h`) → PHQ-9 depression score (`phq9_score`)**, main analysis = propensity-score methods with PS variable selection. The question is decided; the other candidates (coffee → liver fat, etc.) are not pursued (see git history of `doc/WIP.md`). Full statement in `doc/method.md`.
- **Analysis plan (2026-12-01):** `doc/method.md` "Causal analysis plan" (Overview + Implementation Steps 0–9). OAL propensity score → IPW (stabilized weights), AIPW, matching and stratification; TMLE + Super Learner as an extension. No benchmark logistic PS, g-computation, trimming or E-value.
- **`doc/WIP.md` is the progress summary. Read it at the start of every session.** Update it yourself, without being asked, whenever a script is added or changed, new results show up in `results/`, or any doc (`doc/method.md`, `doc/data_description.md`, this file) changes. It has three sections:
  1. **Done**: what is finished, with the file that holds it.
  2. **TODOs**: numbered next steps. Remove items when they are finished.
  3. **Findings**: what the results show so far (EDA, PS diagnostics, estimates), with key numbers and the `results/` file each comes from. Say clearly when a result is unadjusted and not causal.

  Write it in plain, simple language, using short lists. Rewrite sections as things change; it is not a dated log.
- Write the question and analysis plan in `doc/method.md` and the data and variable notes in `doc/data_description.md`.
- Capture changes in scripts and doc, and update the corresponding parts based on the changes.

## Layout
```
scripts/    R / Rmd code
  data_cleaning.Rmd          the only data build: shared preprocessing + one section per question
data/       git-ignored; rebuilt locally (never commit data)
results/    figures / tables produced by analysis
report/     final report source + PDF
doc/        working notes (WIP, method, data description)
reference/  course PS guide + R template (links to notes/ inside point to files not in this repo)
```

## Data pipeline (in progress)
- Data come from the `nhanesA` R package (`nhanes("DEMO_L", translated = FALSE)` and so on). `translated = FALSE` keeps the numeric codes, so the missing codes (7/9, 77/99, 777/999, 7777/9999) can be recoded explicitly. **The codes differ by variable.** For example, 7 and 9 are valid values of `ALQ121`.
- `scripts/data_cleaning.Rmd` is the only build. It lists every raw NHANES item in `nhanes_items`, builds each variable under its final name (sections follow `doc/method.md`), and writes **CSV only**: `data/sjl_dep.csv` (5,064 × 35), `data/sjl_dep_complete.csv` (4,307 complete cases), plus the unadjusted EDA in `results/eda/` (missingness, Table 1, raw ASMD, naive difference). Raw downloads are cached in `data/raw_sjl.csv`; the cache is re-downloaded automatically when an item is added.
- Coding: binary variables are 0/1 (1 = yes); multi-level categorical variables are `factor()`s with readable labels (first level = reference), written as text. After `read.csv()`, re-create them with `factor(x, levels = ...)` (levels in `doc/data_description.md` §1). No `.rds` files.
- Knitting sets the working directory to `scripts/`, so read and write data with `here::here("data", ...)`.
- Sample: age ≥ 20 (settled: `DMDEDUC2` is asked of 20+ only), MEC-examined (`RIDSTATR == 2`), not pregnant.
- Don't drop incomplete cases from `sjl_dep.csv`; the complete cases go in a separate file. Subset and handle missing data per question; for example, `income_poverty_ratio` (`pir`) is about 10–15% missing.
- The SJL analysis (`scripts/analysis.Rmd`) reads `data/sjl_dep_complete.csv`. Outputs go to `results/analysis/`.

## NHANES conventions
- Survey design: `SDMVPSU`, `SDMVSTRA`, and `WTMEC2YR` (exam weight); **Not used in the SJL → PHQ-9 analysis and not in `sjl_dep.csv`** (group decision 2026-11-29): the estimand is the sample ATE, with no survey-weighted sensitivity check. For analyses that use dietary or caffeine data (both 24-h recalls), use `WTDR2D`.
- Treat `bmi` and `waist` as possible **mediators**. Don't add them as confounders by default; justify the choice with a DAG.
- The outcome is the full PHQ-9 score (`phq9_score`). No PHQ-8 / no-sleep-item variant is built or used as a sensitivity analysis (group decision 2026-11-28).
- `SEQN` is the respondent ID used for joins (`id` in the saved SJL datasets).

## Analysis conventions
- Follow `reference/causal_analysis_guide.md` and `reference/causal_analysis_template.R`: naive estimate → PS model → overlap check → adjustment → balance (`std.diff`; ASMD < 0.1 good, < 0.2 acceptable) → ACE with bootstrap or sandwich SEs.
- PS clipped to [0.01, 0.99]; stabilized IPW weights capped at 10 (report how many).
- Bootstrap B = 500, refitting the whole pipeline (OAL selection, weights, estimators) in every replicate. Matching uses the Abadie–Imbens SE; TMLE uses the influence-function SE.
- `set.seed(931)` for reproducibility.
- State the identification assumptions explicitly (SITA, positivity, consistency, SUTVA) and argue SITA from subject-matter knowledge. Consider a sensitivity analysis.

## Coding rules
- **Read `reference/` first.** Before writing a step, check `reference/causal_analysis_guide.md` and
  `reference/causal_analysis_template.R`. If they have sample code for that step, use the same method
  and a similar code style (variable names, functions, packages) rather than inventing a new approach.
- Write clean, simple, readable code: short chunks, one task per chunk, plain base R / the packages
  already in use, brief comments that say *why*. Prefer a few clear lines over clever or generic code.
- No defensive checks that add noise: no `stopifnot()`, row-count assertions or input validation
  unless they guard a real, likely error. Print a short summary (e.g. `table()`, `dim()`) instead.
- Don't add helpers, options or abstractions that the current step doesn't need.
- **Respect the user's edits.** The user often edits the scripts between requests. Read the current
  file first and build on it: never revert or rewrite their changes (names, removed arguments, added
  chunks) unless asked. If an edit of theirs breaks something, fix only what is broken and say so.
- **Base R first.** If base R does the job cleanly (`hist()`, `plot()`, `boxplot()`, `matplot()`,
  `table()`, ...), use it. Use `ggplot2` only when base R would be clumsy.

## Computation (Super Learner, TMLE, bootstrap)
- Fit cross-fitted (K = 5) Super Learner + TMLE once, in a serial loop over the folds. `SL.ranger` may use
  `num.threads` (a wrapper such as `SL.ranger.mt`). Don't bootstrap TMLE; use its influence-function SE.
- Keep the SL library small, with default tuning (e.g. `SL.mean`, `SL.glm`, `SL.glmnet`, `SL.ranger`).
  No tuning grids, BART or extra learners unless asked.
- Bootstrap: draw all B index vectors upfront with `set.seed(931)`, then run the replicates with
  `parallel::parLapply()` on a PSOCK cluster (`makeCluster(detectCores() - 2)`), and call
  `stopCluster()` afterwards. Results are then identical to a serial run. Don't use forking
  (`mclapply()`, `mcSuperLearner()`, `parallel = "multicore"`), which doesn't work on Windows.
- Save the bootstrap estimates to `results/analysis/boot_estimates.csv`. A later knit reads that file
  instead of re-running, unless `boot_rerun <- TRUE` (set it when I ask for a rerun or the pipeline
  has changed).
- Note the run time and core count in `doc/WIP.md` under Findings.


## Correctness
Before finalizing any table in a report, check every number against the corresponding result file and flag any mismatch.


## Collaboration
- `git pull` before starting work. Small fixes (docs, typos, re-knits, syncs) are committed and pushed straight to `main`. Larger changes (new analysis, code that changes results) go on a feature branch with a pull request.
- Never commit data (`*.rds`, `*.csv`, `*.xpt`) or knitted HTML from `scripts/`. Do commit the knitted PDFs in `scripts/` (`analysis.pdf`, `data_cleaning.pdf`) after re-knitting.
- Keep code runnable top to bottom from a fresh clone.
