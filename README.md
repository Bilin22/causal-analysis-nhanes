# STAT 931 Final Project — Causal Inference with NHANES 2021–2023

Group project for STAT 931 that applies causal inference methods (propensity-score analysis and related methods) to NHANES 2021–2023. The research question is still being decided; see `doc/method.md` and `doc/WIP.md`.

## Getting started
```bash
git clone https://github.com/Bilin22/stat931-causal-nhanes.git
cd stat931-causal-nhanes
```

R packages:
```r
install.packages(c("nhanesA", "dplyr", "purrr", "tidyr", "here",
                   "Matching", "survey", "numDeriv"))
# optional (ML propensity scores in the reference template)
install.packages(c("lightgbm", "glmnet", "oalasso"))
```

## Data
The data are public NHANES files downloaded with `nhanesA`, and they are **not tracked in git**. Each collaborator rebuilds them locally by knitting `scripts/data_cleaning.Rmd`, which is still being written; `scripts/build_analytic_dataset.R` is a temporary prototype. The output goes to `data/`.

## Structure
- `scripts/`: data build and analysis code
- `data/`: local data (git-ignored)
- `results/`: figures and tables
- `report/`: final report
- `doc/`: working notes (data description, method, WIP log)
- `reference/`: course propensity-score guide and R template

See `CLAUDE.md` for project conventions and the assignment requirements.
