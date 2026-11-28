# WIP

## Candidate causal questions (all kept open — 2026-11-27)
Prior NHANES work on each is association-only (regression, mostly 2017–2020 cycles);
our angle = newest cycle (2021–23) + causal design (PS / MSM / OAL) + a specific twist.

| # | Treatment → outcome | Extra files beyond core | Twist / novelty | Main threat |
|---|---|---|---|---|
| 1 | Social jetlag (≥1 h; continuous for MSM) → depression (PHQ-8 ≥ 10) | SLQ, DPQ | Prior 2021–23 sleep–depression paper used PHQ-9, which contains a sleep item; we use PHQ-8 + causal design; negative-control outcome | Reverse causation |
| 2 | {meets PA guideline} × {sitting ≥ 8 h} (4 groups) → CAP / LSM | PAQ, LUX | Multi-valued GPS: does exercise offset sitting? | Self-reported PA; BMI is a mediator |
| 3 | Coffee (0 / <2 / ≥2 cups) → LSM / CAP | DR1/2IFF, DRXFCD, LUX | Replicates Niezen 2022 (2017–18) in 2021–23 with PS + decaf as negative-control exposure | Sick-quitter bias; smoking confounding |
| 4 | Late caffeine (≥100 mg after 2 pm) → sleep duration / social jetlag | DR1/2IFF, SLQ | Uses eating-occasion times; rarely studied | Chronotype confounds timing |
| 5 | Sleep / social jetlag → CAP | SLQ, LUX | 2021–23 + causal design | Already studied in 2017–2020 |

Core files for all: DEMO, BMX, SMQ, ALQ, MCQ, DIQ, BPQ, HIQ, PAQ (+FSQ, GHB, HSCRP, BPXO as needed).

## Progress
- 2026-11-27: `scripts/build_analytic_dataset.R` derives variables for all options above, incl. coffee/decaf/tea cups and caffeine after 2 pm (from per-food files). Output saved to `data/` via `here::here()`. Not yet run.
