# Causal Inference with NHANES 2021–2023

Group project for STAT 931 that applies causal inference methods to NHANES 2021–2023.

**Causal question:** does social jetlag of at least 1 hour (a shift in sleep timing between weekdays
and weekends) cause higher depressive symptoms, measured by the PHQ-9 score, in US adults? We estimate
the average causal effect with propensity-score methods. See `doc/method.md` for the full plan.

## Getting started
```bash
git clone https://github.com/Bilin22/causal-analysis-nhanes.git
cd causal-analysis-nhanes
```

R packages:
```r
install.packages(c("nhanesA", "dplyr", "purrr", "tidyr", "here",
                   "Matching", "survey", "numDeriv"))
# optional (ML propensity scores in the reference template)
install.packages(c("lightgbm", "glmnet", "oalasso"))
```

## Data
The data are public NHANES files downloaded with `nhanesA`, and they are **not tracked in git**. Each collaborator rebuilds them locally by knitting `scripts/data_cleaning.Rmd`. The output goes to `data/`.

## Git workflow
1. Run `git pull` on `main` before starting work.
2. Create a short feature branch, e.g. `git checkout -b feat/ps-matching`.
3. Commit small, focused changes. Start each message with a type prefix:
   - `feat:` new analysis, script, or feature
   - `fix:` bug fix
   - `docs:` documentation or notes (README, `doc/`, report text)
   - `chore:` maintenance (dependencies, `.gitignore`, repo setup)
   - `refactor:` code restructuring without changing results

   Example: `feat: add IPW estimate of PA effect on log CRP`
4. Push the branch and open a pull request into `main`; merge after a teammate reviews it.
5. Never commit data (`*.rds`, `*.csv`, `*.xpt`) or knitted outputs from `scripts/` (`.html`, `.pdf`). `.gitignore` covers these, but check `git status` before committing.
6. Keep the code runnable top to bottom from a fresh clone.

```bash
git checkout main && git pull
git checkout -b feat/my-change
# ...edit, then:
git add <files> && git commit -m "feat: describe the change"
git push -u origin feat/my-change   # then open a PR on GitHub
```

## Structure
- `scripts/`: data build and analysis code
- `data/`: local data (git-ignored)
- `results/`: figures and tables
- `report/`: final report
- `doc/`: working notes (data description, method, current progress in WIP)
- `reference/`: course propensity-score guide and R template


