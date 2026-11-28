# CLAUDE.md — STAT 931 Final Project (NHANES 2021–2023 causal analysis)

## Project
- Group of 2. Causal inference analysis of NHANES 2021–2023 (Aug 2021–Aug 2023 cycle, files with suffix `_L`).
- **Due 2026-12-16 23:59** (PDF on LEARN). Peer review due 2026-12-18.
- Spec: `931final project_2026.pdf`.
- Method requirement: **≥2 propensity-score approaches** (e.g. matching, IPW, stratification, doubly robust), or an MSM if the treatment isn't binary, or another method such as IV.
- Report: ≤15 pages, 12pt. Required sections: Introduction & problem, Assumptions, Method(s) & main results, Conclusion & discussion, Contribution of each member, References and an R code appendix (neither counts toward the page limit).
- Grading: originality of the question 4, appropriateness and sophistication of methods 10, writing 6.

## Status
- **Causal question: not decided yet.** The prototype build already derives these candidate exposures and outcomes: physical activity (`mvpa_min`, `meets_pa`), sleep (`sleep_avg`, `short_sleep`, `social_jetlag`), caffeine (`caff_mg`), depression (`phq8`/`phq9`, `depressed`), liver (`cap`/`steatosis`, `lsm`/`fibrosis`), food insecurity, and `log_crp`.
- Record decisions and progress in `doc/WIP.md`. Write the question and analysis plan in `doc/method.md` and the data and variable notes in `doc/data_description.md`.

## Layout
```
scripts/    R / Rmd code
  data_cleaning.Rmd          canonical data build (in progress)
  build_analytic_dataset.R   TEMPORARY prototype; port its logic into the Rmd
data/       git-ignored; rebuilt locally (never commit data)
results/    figures / tables produced by analysis
report/     final report source + PDF
doc/        working notes (WIP, method, data description)
reference/  course PS guide + R template (links to notes/ inside point to files not in this repo)
```

## Data pipeline (in progress)
- Data come from the `nhanesA` R package (`nhanes("DEMO_L", translated = FALSE)` and so on). `translated = FALSE` keeps the numeric codes, so the missing codes (7/9, 77/99, 777/999, 7777/9999) can be recoded explicitly. **The codes differ by variable.** For example, 7 and 9 are valid values of `ALQ121`.
- `scripts/data_cleaning.Rmd` will become the canonical build. `build_analytic_dataset.R` is a temporary prototype to port from: the missing-code recoding, the sample restrictions, and the derived variables.
- Knitting sets the working directory to `scripts/`, so read and write data with `here::here("data", ...)`.
- **Open discrepancy:** the Rmd filters age ≥ 18, but the prototype uses age ≥ 20 because `DMDEDUC2` and `MCQ160L` are only asked of people aged 20+. Settle this.
- The prototype sample is MEC-examined (`RIDSTATR == 2`) and excludes pregnant participants.
- Don't drop incomplete cases in the build. Subset and handle missing data per question; for example, `pir` is about 10–15% missing.

## NHANES conventions
- Survey design: `SDMVPSU`, `SDMVSTRA`, and `WTMEC2YR` (exam weight). For analyses that use dietary or caffeine data (both 24-h recalls), use `WTDR2D`.
- Treat `bmi` and `waist` as possible **mediators**. Don't add them as confounders by default; justify the choice with a DAG.
- Use `phq8` (which drops the sleep item) instead of `phq9` when the exposure or outcome involves sleep.
- `SEQN` is the respondent ID used for joins.

## Analysis conventions
- Follow `reference/causal_analysis_guide.md` and `reference/causal_analysis_template.R`: naive estimate → PS model → overlap check → adjustment → balance (`std.diff`, ASMD < 0.1) → ACE with bootstrap or sandwich SEs.
- `set.seed(931)` for reproducibility.
- State the identification assumptions explicitly (SITA, positivity, consistency, SUTVA) and argue SITA from subject-matter knowledge. Consider a sensitivity analysis.

## Collaboration
- `git pull` before starting work. Use short feature branches and open PRs into `main`.
- Never commit data (`*.rds`, `*.csv`, `*.xpt`) or knitted outputs from `scripts/`.
- Keep code runnable top to bottom from a fresh clone.
