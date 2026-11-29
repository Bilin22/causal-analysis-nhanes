# Literature: social jetlag → PHQ-9 depression

References for the STAT931 final project, grouped by how the report uses them. Each entry has a short
note on what we take from it. Check author lists, pages and article numbers against the full text before
adding them to the `.bib` file (entries marked *verify* were checked from abstracts or records only).

## Methods

- **VanderWeele TJ (2019).** Principles of confounder selection. *European Journal of Epidemiology*, 34(3), 211–219. https://doi.org/10.1007/s10654-019-00494-6
  - Modified disjunctive cause criterion: adjust for pre-treatment causes of the exposure, the outcome, or both; drop instruments; keep proxies of unmeasured confounders.
  - Statistical selection cannot settle temporal order, so a subject-matter screen (confounder vs mediator) must come before any data-driven selection. → our inclusion rule; why the candidate pool is fixed before OAL.
- **Shortreed SM, Ertefaie A (2017).** Outcome-adaptive lasso: variable selection for causal inference. *Biometrics*, 73(4), 1111–1122. https://doi.org/10.1111/biom.12679
  - Keeps confounders and outcome predictors, penalizes variables that predict only treatment. → PS variable selection.

## Social jetlag: definition and mechanism

- **Wittmann M, Dinich J, Merrow M, Roenneberg T (2006).** Social jetlag: misalignment of biological and social time. *Chronobiology International*, 23(1–2), 497–509. https://doi.org/10.1080/07420520500545979
  - Coins "social jetlag": the gap between sleep timing on work days and free days (social vs biological time).
  - Links to lower psychological wellbeing and more stimulant use appear to come from social jetlag itself rather than from chronotype. → treatment definition (mid-sleep difference) and causal rationale.
- **Roenneberg T, Allebrandt KV, Merrow M, Vetter C (2012).** Social jetlag and obesity. *Current Biology*, 22(10), 939–943. https://doi.org/10.1016/j.cub.2012.03.038
  - Social jetlag causes chronic sleep loss and is associated with higher BMI beyond sleep duration. → source of the ≥ 1 h cutoff; sleep duration and BMI treated as mediators (not adjusted).
- **Roenneberg T, Kuehnle T, Pramstaller PP, et al. (2004).** A marker for the end of adolescence. *Current Biology*, 14(24), R1038–R1039. https://doi.org/10.1016/j.cub.2004.11.039
  - Chronotype gets later through adolescence, peaks around age 20, then gets earlier. → age as a confounder.
- **Fischer D, Lombardi DA, Marucci-Wellman H, Roenneberg T (2017).** Chronotypes in the US – influence of age and sex. *PLoS ONE*, 12(6), e0178782. https://doi.org/10.1371/journal.pone.0178782
  - US population: chronotype varies systematically with age and by sex. → age and sex (US evidence).
- **Roenneberg T, Pilz LK, Zerbini G, Winnebeck EC (2019).** Chronotype and social jetlag: a (self-) critical review. *Biology*, 8(3), 54. https://doi.org/10.3390/biology8030054 *(verify authors)*
  - How to compute and interpret SJL; social jetlag falls sharply after retirement. → measurement caveats (NHANES asks weekdays vs weekends, not workdays vs free days); retirement in work status.
- **Jankowski KS (2017).** Social jet lag: sleep-corrected formula. *Chronobiology International*, 34(4), 531–535. https://doi.org/10.1080/07420528.2017.1299162
  - The standard formula mixes misalignment with workday sleep debt; proposes a sleep-corrected version (computable from sleep onset + duration). → optional sensitivity analysis.
- **Caliandro R, Streng AA, van Kerkhof LWM, van der Horst GTJ, Chaves I (2021).** Social jetlag and related risks for human health: a timely review. *Nutrients*, 13(12), 4543. https://doi.org/10.3390/nu13124543
  - General review: social jetlag is common in working/studying populations and linked to metabolic, cardiovascular and mental health risks. → background.

## Social jetlag and depression

- **Levandovski R, Dantas G, Fernandes LC, et al. (2011).** Depression scores associate with chronotype and social jetlag in a rural population. *Chronobiology International*, 28(9), 771–778. https://doi.org/10.3109/07420528.2011.602445
  - N = 4,051 (BDI, MCTQ). Higher depression scores with > 2 h social jetlag, independent of smoking; authors call for longitudinal work. → first key evidence; the gap our causal design addresses.
- **Islam Z, Hu H, Akter S, et al. (2020).** Social jetlag is associated with an increased likelihood of having depressive symptoms among the Japanese working population: the Furukawa Nutrition and Health Study. *SLEEP*, 43(1), zsz204. https://doi.org/10.1093/sleep/zsz204 *(verify authors)*
  - Non-shift workers, CES-D. Adjusted OR 1.30 (1 to < 2 h) and 2.14 (≥ 2 h) vs < 1 h; roughly linear dose–response. → dose–response extension; example adjustment set (they excluded shift workers, which we cannot).
- **Henderson SEM, Brady EM, Robertson N (2019).** Associations between social jetlag and mental health in young people: a systematic review. *Chronobiology International*, 36(10), 1316–1333. https://doi.org/10.1080/07420528.2019.1636813 *(verify)*
  - Mixed findings; associations with clinical and seasonal depression, in women and at high latitudes; inconsistency partly attributed to confounding. → motivates a confounding-focused design; supports season as a covariate.
- **Sun S, Yang Y, Yu F, et al. (2025).** Social jetlag and depressive symptoms among young people: a systematic review and meta-analysis. *BMC Psychiatry*, 25. https://doi.org/10.1186/s12888-025-07066-x
  - Significant but weak association (pooled r ≈ 0.16). → expect a small effect; compare with our estimate.
- **Lu Y-A, Tsai P-S (2026).** Associations of social jetlag with depression and anxiety in adolescents and young people: a systematic review and meta-analysis. *Depression and Anxiety*. https://doi.org/10.1155/da/5542425
  - 14 studies, ~165,000 participants; most recent synthesis. → literature review.
- **NHANES 2017–2020 sleep health study (2022).** *JAMA Network Open.* PMC9644264. *(verify authors and title)*
  - Uses NHANES to compare sleep duration and timing on workdays vs free days in US adults; descriptive only. → precedent for NHANES sleep timing; supports originality of a causal analysis.

## Confounder evidence

- **Ujma PP, Horváth CG, Bódizs R (2023).** Daily rhythms, light exposure and social jetlag correlate with demographic characteristics and health in a nationally representative survey. *Scientific Reports*, 13. https://doi.org/10.1038/s41598-023-39011-x *(verify article number)*
  - 7,000 Hungarian adults: age, sex, education, income and living with small children relate to chronotype; demographic and health variables predict social jetlag. → education, income, marital status, household size, chronic conditions.
- **Kudrnáčová M, Hamplová D (2022).** Social jetlag in the context of work and family. *Sociológia*, 54(4). https://doi.org/10.31577/sociologia.2022.54.4.11
  - Social jetlag differs by employment type and occupational class; self-employment moderates it. → work status, hours worked, days worked per week.
- **Wittmann M, Paulus M, Roenneberg T (2010).** Decreased psychological well-being in late "chronotypes" is mediated by smoking and alcohol consumption. *Substance Use & Misuse*, 45(1–2), 15–30. https://doi.org/10.3109/10826080903498952
  - Late chronotypes with social jetlag smoke and drink more and report more distress. → smoking and alcohol as confounders; also flags them as possible mediators (sensitivity analysis).
- **Schuch FB, Vancampfort D, Firth J, et al. (2018).** Physical activity and incident depression: a meta-analysis of prospective cohort studies. *American Journal of Psychiatry*, 175(7), 631–648. https://doi.org/10.1176/appi.ajp.2018.17111194
  - 49 cohorts; high activity linked to lower odds of depression (adjusted OR 0.83). → physical activity.
- **Reeder N, Tolar-Peterson T, Bailey RH, Cheng W-H, Evans MW (2022).** Food insecurity and depression among US adults: NHANES 2005–2016. *Nutrients*, 14(15), 3081. https://doi.org/10.3390/nu14153081
  - PHQ-9 ≥ 10, adults 20+: very low food security vs food secure OR 3.50. → food insecurity (same survey and outcome as ours).
- **CDC / NCHS (2024).** Depression prevalence in adolescents and adults: United States, August 2021–August 2023. NCHS Data Brief No. 527. https://www.cdc.gov/nchs/products/databriefs/db527.htm
  - Our exact cycle: PHQ-9 depression prevalence falls with age and with family income, and differs by sex. → age, sex, income.
- **Chapman DP, Perry GS, Strine TW (2005).** The vital link between chronic disease and depressive disorders. *Preventing Chronic Disease*, 2(1), A14. https://www.cdc.gov/pcd/issues/2005/jan/04_0066.htm
  - Depression linked with asthma, arthritis, cardiovascular disease, cancer, diabetes; relationship runs both ways. → chronic conditions.
- **Nature Reviews Disease Primers (2020).** Comorbid depression in medical diseases. *Nature Reviews Disease Primers*, 6, 69 (2020). https://doi.org/10.1038/s41572-020-0200-2 *(verify authors)*
  - Depression is a common comorbidity of cancer, cardiovascular, metabolic, inflammatory and neurological disease. → chronic conditions; bidirectionality caveat.

## Which references support which covariate group

| Covariate group | Link to social jetlag | Link to depression |
|---|---|---|
| Age, sex | Roenneberg 2004; Fischer 2017 | CDC 2024 |
| Season | Henderson 2019 | Henderson 2019 |
| Education, income, marital status, household size | Ujma 2023 | CDC 2024 |
| Food insecurity | Ujma 2023 (SES) | Reeder 2022 |
| Work status, hours, days worked | Wittmann 2006; Kudrnáčová 2022; Roenneberg 2019 | CDC 2024 (income/SES) |
| Smoking, alcohol | Wittmann 2010 | Wittmann 2010 |
| Physical activity, sedentary time | — | Schuch 2018 |
| Chronic conditions | Ujma 2023 | Chapman 2005; Nat Rev Dis Primers 2020 |
| Excluded mediators (sleep duration, BMI) | Roenneberg 2012 | — |
| Selection rule | VanderWeele 2019 | VanderWeele 2019 |
