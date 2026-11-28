# Causal Analysis Guide: Propensity Score Workflow in R

> STAT 931, built from *Case Study: Propensity Score Analysis* (Y. Zhu) and `stddiff.R`.
> Theory lives in [notes/Ch6](notes/Ch6_Potential_Outcomes_and_Propensity_Score.md) and [notes/Ch7](notes/Ch7_Propensity_Score_Methods.md). This guide covers **how to run the analysis**.
> Runnable code: [`causal_analysis_template.R`](causal_analysis_template.R). Edit the CONFIG block and run it top to bottom.
> Extensions (§4.5–4.6, §6.3, §8) draw on Ch4 (conditional logistic regression), Ch5 (survival), Ch7 Parts I–III, Ch8 (MSMs Parts I–II), A2 (RR/OR/ER), A3 (IPW for missing data), A4 (PS variable-selection simulation; NHEFS IPW / matching / DR) and A1/A2 (RDD). Items marked *supplementary* are standard methods not on the slides.

---

## 0. The workflow at a glance

```
           ┌──────────────────────────────────────────────┐
           │ 0. Define question: A (trt), Y (outcome), X  │
           └──────────────────────┬───────────────────────┘
                                  ▼
           ┌──────────────────────────────────────────────┐
           │ 1. Naive estimate  lm(Y ~ A)  (benchmark)    │
           └──────────────────────┬───────────────────────┘
                                  ▼
           ┌──────────────────────────────────────────────┐
     ┌────►│ 2. Estimate PS  glm(A ~ X, binomial)         │
     │     │    + check overlap (positivity)              │
     │     └──────────────────────┬───────────────────────┘
     │                            ▼
     │     ┌──────────────────────────────────────────────┐
     │     │ 3. Adjust: matching / stratification /       │
     │     │    IPW / doubly robust / g-computation       │
     │     └──────────────────────┬───────────────────────┘
     │                            ▼
     │     ┌──────────────────────────────────────────────┐
     └─ no─┤ 4. Balanced? ASMD < 0.1 (or 0.2)  std.diff() │
           └──────────────────────┬───────────────────────┘
                                  ▼ yes
           ┌──────────────────────────────────────────────┐
           │ 5. Estimate ACE + valid SE (bootstrap or     │
           │    stacked sandwich), compare methods        │
           └──────────────────────────────────────────────┘
```

**Target:** $ACE = E(Y^1) - E(Y^0)$.
**Identification assumptions** (Ch6): SITA / no unmeasured confounding, $\{Y^0,Y^1\}\perp A\mid \mathbf X$; positivity, $0<ps(\mathbf X)<1$; consistency; SUTVA. **No diagnostic can verify SITA.** It has to be argued from subject-matter knowledge.

### 0.1 Which strategy fits the question?

| Treatment $A$ | Outcome $Y$ | Primary strategy | Guide | Template |
|---|---|---|---|---|
| binary | continuous | IPW₂ + DR, with matching / g-computation as sensitivity analyses | §4 | §4–7 |
| binary | binary | weighted MSM → causal RD / RR / OR; g-computation; DR | §8.2 | §10 |
| binary | count | weighted Poisson MSM → causal log rate ratio | §8.2 | – |
| binary | time to event | IPW Kaplan–Meier + weighted Cox, robust SE | §8.8 | – |
| continuous (dose) | any | GPS-weighted MSM, $sw=f(A)/f(A\mid\mathbf X)$ | §8.3 | §11 |
| multi-level (3+ categories) | any | multinomial PS, weighted MSM with `factor(A)` | §8.4 | – |
| time-varying | end of study | product of per-time stabilized weights, MSM | §8.5 | – |
| binary, unmeasured confounding likely | any | instrumental variable / (fuzzy) RDD | §8.10 | – |

Cross-cutting issues: extreme weights (§8.1), missing covariates (§8.6), NHANES survey design (§8.7), matched case–control data (§8.9), sensitivity to unmeasured confounding (§8.11).

---

## 1. Running example: HELP study

| Role | Variable | Description |
|---|---|---|
| Outcome $Y$ | `pcs` | physical health score (mean 48.1) |
| Treatment $A$ | `homeless` | 1 = homeless (46%) |
| Confounders $\mathbf X$ | `age`, `female`, `i1`, `mcs` | age, sex, alcohol per day, mental health score |

$n=453$, 209 treated. Question: *does homelessness lower physical health?*

```r
ds <- read.csv("help.csv")
A <- ds$homeless; Y <- ds$pcs
```

---

## 2. Step 1: Naive (unadjusted) estimate

```r
summary(lm(pcs ~ homeless, data = ds))
#           Estimate Std. Error t value Pr(>|t|)
# homeless    -2.064      1.013  -2.038   0.0422 *
```

This is a **crude contrast** $E(Y\mid A=1)-E(Y\mid A=0)$, not the ACE. Keep it only as a benchmark to show how much adjustment changes the answer.

---

## 3. Step 2: Estimate the propensity score

$ps(\mathbf X)=P(A=1\mid\mathbf X)$, modelled with logistic regression. **Do not use $Y$ in this step.**

```r
glm1 <- glm(homeless ~ age + factor(female) + i1 + mcs,
            data = ds, family = binomial)
PS <- fitted(glm1)
```

### 3.1 Which covariates go in?
Include **true confounders** (they affect both $A$ and $Y$) and **outcome predictors**, even weak predictors of $A$. Avoid **instruments**: variables that affect only $A$ inflate the variance. A quick screen for outcome predictors:

```r
for (v in c("age","female","i1","mcs"))
  print(summary(lm(reformulate(v, "pcs"), data = ds))$coef[-1, ])
# all four predict pcs (p < 0.02), so keep all four
```

**Simulation evidence (A4 Q2, after Brookhart et al. 2006).** With $X_1$ a confounder, $X_2$ an outcome predictor and $X_3$ an instrument, $n=2500$, 1000 replicates, Poisson outcome:
- every PS model that contained the confounder $X_1$ gave nearly unbiased matching and IPW estimates;
- **adding $X_2$ lowered the SD** for every method; **adding $X_3$ raised it**;
- the lowest MSE came from **confounders + outcome predictors** ($X_1+X_2$). The "true" treatment model ($X_1+X_3$) had the highest MSE. A good PS model is not the one that best predicts treatment.
- Five-stratum stratification kept some residual bias from $X_1$, whose effect on $Y$ was steep and non-linear.

### 3.2 Check overlap (positivity)
```r
tapply(PS, A, summary)
par(mfrow = c(2,1))
hist(PS[A==0], breaks = seq(0,1,.1)); hist(PS[A==1], breaks = seq(0,1,.1))
```
HELP: the controls range from 0.21 to 0.79 and the treated from 0.26 to 0.96. Overlap is good. A few treated have PS > 0.8 with no comparable controls.

> **What to look for.** If the two histograms barely overlap, matching and IPW both break down: there are no comparable controls, and the weights explode. Remedies: trim to the region of common support, or truncate the weights.

### 3.3 Fancier PS models (final-project ideas)
| Method | Idea | R |
|---|---|---|
| GBM / LightGBM | boosted trees capture non-linearities and interactions (§3.4) | `twang`, `gbm`, `lightgbm` |
| Outcome-adaptive lasso | penalized logistic regression that keeps confounders and outcome predictors and drops instruments (§3.5) | `glmnet` |
| CBPS | fits the PS so that covariate balance holds directly | `CBPS` |

All of these replace **only Step 2**. Once you have a `PS` vector, Steps 3–5 (matching, IPW, DR, `std.diff`, bootstrap) don't change.

### 3.4 LightGBM propensity score

**What it is.** LightGBM is a fast implementation of gradient boosted decision trees. It builds the model $\text{logit}\,ps(\mathbf X)=\sum_{m=1}^{M}\nu\, f_m(\mathbf X)$ one small tree $f_m$ at a time. Each new tree is fit to the gradient of the logistic loss, i.e. to what the current model gets wrong, and $\nu$ is the learning rate. Compared with logistic regression:

- **No need to specify the functional form.** Non-linear effects (e.g. a U-shaped age effect) and interactions (e.g. alcohol × sex) are found automatically. With `max_depth = 2`, each tree can capture 2-way interactions.
- **It handles many covariates, mixed types and outliers** without transformations.
- **It is the same idea as the GBM approach of McCaffrey et al. (2004)** (`twang`). LightGBM differs in how it grows trees (leaf-wise growth and histogram binning), which makes it faster on large data.

**The key point for causal work: tune for balance, not prediction.** Boosting run long enough fits the treatment almost perfectly. That pushes PS toward 0 and 1, which gives extreme IPW weights. The best number of trees for prediction (by cross-validated log-loss or AUC) is **not** the best for causal estimation. Follow `twang`'s rule instead: compute IPW weights after every $k$ trees and pick the $k$ that **minimizes the mean (or max) ASMD**.

| Parameter | Suggested start | Role |
|---|---|---|
| `learning_rate` | 0.01 | small steps give a smoother balance path |
| `nrounds` | 1000–5000 | upper bound; the actual number is chosen by balance |
| `max_depth` / `num_leaves` | 2–3 / 4–8 | shallow trees = low-order interactions, less overfitting |
| `min_data_in_leaf` | 20 | stops leaves from isolating a few subjects (which gives extreme PS) |
| `bagging_fraction`, `bagging_freq` | 0.8, 1 | stochastic boosting adds stability |
| `lambda_l2` | 1 | shrinks leaf values |

```r
library(lightgbm)    # install.packages("lightgbm")

covars <- c("age", "female", "i1", "mcs")
Xmat   <- as.matrix(ds[, covars])                  # lightgbm needs a numeric matrix
x_bal  <- data.frame(age = ds$age, female = factor(ds$female),
                     i1 = ds$i1, mcs = ds$mcs)     # for std.diff (factor -> per-level ASMD)

# 1. Fit a long boosting path (outcome NOT used)
dtrain <- lgb.Dataset(data = Xmat, label = A, categorical_feature = "female")
params <- list(objective = "binary", learning_rate = 0.01,
               num_leaves = 4, max_depth = 2, min_data_in_leaf = 20,
               bagging_fraction = 0.8, bagging_freq = 1, lambda_l2 = 1,
               verbose = -1, seed = 931)
fit_lgb <- lgb.train(params = params, data = dtrain, nrounds = 2000)

# 2. Pick the number of trees that minimizes mean ASMD of the IPW weights
iters <- seq(25, 2000, by = 25)
bal_path <- sapply(iters, function(k) {
  ps <- predict(fit_lgb, Xmat, num_iteration = k)  # PS using the first k trees
  w  <- ifelse(A == 1, 1/ps, 1/(1 - ps))
  asmd <- unlist(lapply(x_bal, std.diff, A, w))
  c(mean = mean(asmd), max = max(asmd))
})
best_k <- iters[which.min(bal_path["mean", ])]
plot(iters, bal_path["mean", ], type = "l",
     xlab = "number of trees", ylab = "mean ASMD"); abline(v = best_k, lty = 2)

# 3. Final PS (truncate to avoid extreme weights), then reuse Steps 3-5
PS_lgb   <- predict(fit_lgb, Xmat, num_iteration = best_k)
PS_lgb   <- pmin(pmax(PS_lgb, 0.01), 0.99)
IPTW_lgb <- ifelse(A == 1, 1/PS_lgb, 1/(1 - PS_lgb))
summary(IPTW_lgb)                                  # check for extreme weights
sapply(x_bal, std.diff, A, IPTW_lgb)               # balance table
lgb.importance(fit_lgb)                            # which covariates drive treatment

ACE_lgb <- sum(A*Y/PS_lgb)/sum(A/PS_lgb) -
           sum((1-A)*Y/(1-PS_lgb))/sum((1-A)/(1-PS_lgb))
```

**Notes.**
- Plot `bal_path`. Mean ASMD usually drops quickly and then flattens or rises again as the model starts to overfit. If the minimum is at the last iteration, increase `nrounds`.
- **SEs:** there is no closed-form sandwich for boosting. Bootstrap, and **redo the whole tuning step** (refit and pick `best_k`) inside each resample. Use a smaller grid or fewer resamples to keep the run time manageable.
- *Supplementary:* for DR estimation with flexible ML models, **cross-fitting** is recommended: predict each fold's PS from a model trained on the other folds. This is the double/debiased ML approach. It limits overfitting bias.
- With only 4 covariates (as in HELP), logistic regression already balances well. LightGBM pays off when there are many covariates or real non-linear effects.

### 3.5 Outcome-adaptive lasso (OAL)

**Why it exists.** In Step 2 the variables fall into four types:

| Type | Affects $A$? | Affects $Y$? | Include in PS? |
|---|---|---|---|
| Confounder $\mathbf X_c$ | yes | yes | **must** (removes bias) |
| Outcome predictor $\mathbf X_p$ | no | yes | **should** (reduces variance) |
| Instrument $\mathbf X_I$ | yes | no | **should not** (inflates variance, can amplify bias) |
| Noise $\mathbf X_S$ | no | no | no |

An ordinary lasso on $A\sim\mathbf X$ keeps whatever **predicts treatment**. It therefore tends to keep instruments and drop pure outcome predictors, which is the opposite of what we want. **OAL (Shortreed & Ertefaie, 2017) uses outcome information to decide the penalties.** It still never uses $Y$ to estimate the PS itself.

**The method.**
1. **Outcome model.** Regress $Y$ on $A$ and standardized $\mathbf X$ (OLS, or a GLM for binary $Y$) to get $\tilde\beta_j$ for each covariate.
2. **Adaptive weights.** $\hat w_j=|\tilde\beta_j|^{-\gamma}$, with $\gamma>1$. A variable unrelated to $Y$ has $\tilde\beta_j\approx0$, so it gets a huge penalty and is dropped.
3. **Weighted-lasso PS model:**
$$
\hat\alpha=\arg\min_{\alpha}\Big[-\ell(\alpha;A,\mathbf X)+\lambda_n\sum_{j}\hat w_j|\alpha_j|\Big]
$$
In `glmnet` this is just `penalty.factor = w`.
4. **Tuning by balance.** For each $(\lambda_n,\gamma)$ pair, compute IPW weights and the **weighted absolute mean difference**
$$
wAMD(\lambda_n)=\sum_j|\tilde\beta_j|\ \Big|\frac{\sum \tau_iX_{ij}A_i}{\sum\tau_iA_i}-\frac{\sum\tau_iX_{ij}(1-A_i)}{\sum\tau_i(1-A_i)}\Big|,\qquad \tau_i=\text{IPW weight}.
$$
Then pick the $\lambda_n$ with the smallest wAMD. Imbalance on strong outcome predictors counts most.

The paper's grid is $\lambda_n=n^{e}$ for $e\in\{-10,-5,-2,-1,-0.75,-0.5,-0.25,0.25,0.49\}$, with $\gamma$ tied to $\lambda_n$ through $\lambda_n n^{\gamma/2-1}=n^2$, i.e. $\gamma=2(3-e)$. This choice gives the oracle property.

```r
library(glmnet)

# Candidate covariates: put everything plausible here (OAL does the selection)
cand <- c("age", "female", "i1", "mcs")            # add more candidates if available
Xs   <- scale(as.matrix(ds[, cand]))               # standardize so the penalties are comparable
n    <- nrow(Xs)

# 1. Outcome model -> beta_tilde (coefficients of X, adjusting for A)
beta_ols <- coef(lm(Y ~ A + Xs))[-(1:2)]
names(beta_ols) <- cand

# wAMD balance criterion
wAMD <- function(ps, Xs, A, beta) {
  w <- ifelse(A == 1, 1/ps, 1/(1 - ps))
  d <- apply(Xs, 2, function(x)
         abs(weighted.mean(x[A == 1], w[A == 1]) - weighted.mean(x[A == 0], w[A == 0])))
  sum(abs(beta) * d)
}

# 2-4. Grid over (lambda_n, gamma), fit the weighted lasso, choose by wAMD
lambda_exp <- c(-10, -5, -2, -1, -0.75, -0.5, -0.25, 0.25, 0.49)
gamma_vals <- 2 * (3 - lambda_exp)

fits <- lapply(seq_along(lambda_exp), function(k) {
  pf  <- abs(beta_ols)^(-gamma_vals[k])            # adaptive weights w_j
  # glmnet minimizes -loglik/n + lambda * sum(pf_j' |a_j|), rescaling pf to sum to p;
  # this lambda reproduces the paper's penalty lambda_n * sum(w_j |a_j|)
  lam <- (n^lambda_exp[k] / n) * sum(pf) / ncol(Xs)
  fit <- glmnet(Xs, A, family = "binomial", alpha = 1,
                penalty.factor = pf, lambda = lam, standardize = FALSE)
  ps  <- as.vector(predict(fit, Xs, type = "response"))
  ps  <- pmin(pmax(ps, 0.01), 0.99)                # clip, as oalasso does by default
  list(ps = ps, coef = as.vector(coef(fit))[-1],
       wamd = wAMD(ps, Xs, A, beta_ols))
})

path <- data.frame(lambda_exp, gamma = gamma_vals,
                   wAMD  = sapply(fits, `[[`, "wamd"),
                   n_sel = sapply(fits, function(f) sum(f$coef != 0)))
path                                                # see how selection changes along the grid
coef_path <- sapply(fits, `[[`, "coef"); rownames(coef_path) <- cand
round(coef_path, 3)                                 # which variables survive at each lambda

best   <- which.min(path$wAMD)
PS_oal <- fits[[best]]$ps
setNames(round(fits[[best]]$coef, 3), cand)         # selected PS model
# -> now use PS_oal in matching / IPW / DR and check balance with std.diff
```

**How to read the output (checked on simulated data with one instrument and three noise variables).**
- At small $\lambda_n$ (top rows) nearly every variable is kept, so OAL ≈ an ordinary logistic model.
- As $\lambda_n$ grows, the **noise variables and the instrument drop out first**, because their $\tilde\beta_j\approx0$ gives them huge weights. Confounders survive the longest. Very large $\lambda_n$ (last rows) starts dropping real confounders, and wAMD rises sharply.
- wAMD is a balance criterion, so in finite samples it can still choose a lightly penalized fit that keeps a weak instrument. That happens when the instrument's $\tilde\beta_j$ is not exactly 0 by chance. Inspect `coef_path`, not just the selected row.

**Notes.**
- OAL matters when there are **many candidate covariates** and some may be instruments. With HELP's 4 covariates, all of which predict `pcs`, it will keep all four and agree with `glm1`.
- For a binary outcome, use `glm(Y ~ A + Xs, family = binomial)` in step 1.
- If $p$ is close to $n$, the OLS $\tilde\beta$ is unstable. The authors suggest ridge estimates for $\tilde\beta$ in that case.
- **SEs:** bootstrap, and redo the whole procedure (outcome model, weights, grid, wAMD choice) in each resample.
- **Isn't using $Y$ cheating?** The outcome only decides **which covariates are penalized**. It never chooses the effect estimate. The rule against "looking at $Y$" (pitfall 1) is about tuning the PS model to get a desired ACE.

#### 3.5.1 The same thing with the `oalasso` package

The CRAN package **`oalasso`** wraps steps 1–4 in one call, `oal()`. Internally it does what the manual code above does:

- standardizes the model matrix once;
- gets $\tilde\beta_j$ from `lm(y ~ A + Xs)` on the full sample;
- uses the paper's grid ($\lambda_n=n^{\delta}$, $\gamma=2(3-\delta)$);
- rescales the `glmnet` penalty to match $\lambda_n\sum\hat w_j|\alpha_j|$;
- selects by wAMD;
- clips PS to $[0.01, 0.99]$.

On simulated data the package and the manual code above gave PS that agree to within $10^{-8}$, with identical wAMD at every grid point. Use the manual version to learn the method and the package for real work.

```r
library(oalasso)     # install.packages("oalasso")  (needs glmnet and cobalt)

fit_oal <- oal(homeless ~ age + factor(female) + i1 + mcs,   # treatment ~ candidate covariates
               data    = ds,
               outcome = ~ pcs)          # one-sided formula naming Y (never put Y on the RHS)

fit_oal                                  # provenance, selected (delta, gamma), retained/excluded covariates
fit_oal$selected                         # per covariate: outcome coef b_j, penalty factor, PS coef, retained?
fit_oal$path                             # wAMD and number selected at every grid point
round(fit_oal$coef.path, 3)              # PS coefficients across the grid (original scale)
fit_oal$lambda                           # chosen delta, lambda_n, gamma
coef(fit_oal)                            # final PS model coefficients (original scale)
fit_oal$balance                          # SMD and KS, unweighted vs IPW-weighted (computed by cobalt)

PS_oal   <- fit_oal$ps                   # the propensity score (clipped to [0.01, 0.99])
IPTW_oal <- fit_oal$weights              # ATE IPW weights = ifelse(A==1, 1/PS, 1/(1-PS))

# Plug into the usual Steps 3-5
ACE_oal <- sum(A*Y/PS_oal)/sum(A/PS_oal) - sum((1-A)*Y/(1-PS_oal))/sum((1-A)/(1-PS_oal))
rr_oal  <- Matching::Match(Y = Y, Tr = A, X = PS_oal, M = 1, replace = TRUE, estimand = "ATE")
sapply(x, std.diff, homeless, IPTW_oal)  # course balance check
```

**Useful arguments of `oal()`**

| Argument | Default | When to change it |
|---|---|---|
| `estimand` | `"ATE"` | `"ATT"` changes the weights used inside wAMD and in `$weights` |
| `family` | `gaussian()` | `binomial()` for a binary outcome (the package warns that this case was not covered by the paper's simulations) |
| `lambda` | paper grid of **exponents** δ | a custom grid; enter exponents, not raw λ values |
| `gamma` | `NULL` (paired with δ) | a single number, e.g. `2.5`, fixes γ and crosses it with the whole δ grid |
| `method` | `"oal"` | `"goal"` = generalized OAL (Balde et al. 2023). It adds a ridge term, which helps with correlated covariates or near-positivity violations |
| `refit` | `FALSE` | `TRUE` refits an unpenalized logistic model on the selected covariates |
| `clip` | `c(0.01, 0.99)` | PS truncation; `c(1e-12, 1-1e-12)` effectively turns it off |

**Package helpers** (optional; they need `MatchIt` / `WeightIt`, which the course code doesn't use):
- `oal_match(fit_oal, method = "nearest", caliper = 0.2)` is the same as `MatchIt::matchit(..., distance = fit_oal$ps)`.
- `oal_weight(fit_oal)` is the same as `WeightIt::weightit(..., ps = fit_oal$ps)`.
- `cobalt::bal.tab(fit_oal, un = TRUE)` gives a balance table. Its SMD uses `cobalt`'s denominator, so the numbers differ slightly from `std.diff` (pitfall 6).
- `oal_wamd(ps, treat, covs, coef)` scores **any** PS, e.g. your logistic or LightGBM PS, on the same wAMD scale. That lets you compare PS models.

**Bootstrap SE.** `oal()` is deterministic and fast, so refit it in every resample:
```r
est <- replicate(500, {
  d  <- ds[sample(nrow(ds), replace = TRUE), ]
  ps <- oal(homeless ~ age + factor(female) + i1 + mcs, data = d, outcome = ~ pcs)$ps
  a <- d$homeless; y <- d$pcs
  sum(a*y/ps)/sum(a/ps) - sum((1-a)*y/(1-ps))/sum((1-a)/(1-ps))
})
sd(est)
```

#### 3.5.2 In the template
[`causal_analysis_template.R`](causal_analysis_template.R) has a **Section 3b** that runs LightGBM, OAL through `oalasso` and OAL through manual `glmnet`. It prints the package-vs-manual PS difference as a check. **Section 8** then compares every PS model on the IPW₂ ACE, mean/max ASMD and the largest weight. Settings in the CONFIG block:
- `run_lightgbm`, `run_oal`: turn each method on or off;
- `oal_candidates`: the candidate covariate list for OAL, which can be longer than `covars`;
- `boot_ml`, `B_ml`: bootstrap SEs for the ML methods, redoing the full tuning in each resample. This is slow, so it's off by default.

---

## 4. Step 3: Adjust using the PS (four core methods + regression adjustment)

### 4.1 Matching
Pair each subject with the subject in the other group whose PS is closest. With `estimand = "ATE"`, both groups are matched.

```r
library(Matching)
rr <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATE")
summary(rr)                         # Estimate -1.28, AI SE 1.23, p = 0.30
p <- 2 * pnorm(-abs(rr$est / rr$se))  # safe two-sided p-value
```
| Argument | Meaning |
|---|---|
| `M = 1` | number of matches per unit |
| `replace = TRUE` | a control can be reused (lower bias, higher variance) |
| `estimand` | `"ATE"` (whole population), `"ATT"` (treated), `"ATC"` (controls) |
| `caliper` | maximum allowed PS distance, in SDs (optional) |

> The slides compute `pnorm(rr$est/rr$se)*2`. That is correct here only because the estimate is negative. Use `-abs(.)`.

### 4.2 Stratification (subclassification)
Cut the PS into $K$ strata, usually quintiles or quartiles. Within each stratum the subjects have similar PS, so $A$ is roughly randomized there.

```r
strata <- cut(PS, breaks = fivenum(PS),            # quartiles, K = 4
              labels = c("bot","2nd","3rd","top"), include.lowest = TRUE)
table(strata, A)                                   # need both groups in every stratum

by(data.frame(Y, A), strata,                       # test within each stratum
   function(d) t.test(d$Y[d$A==0], d$Y[d$A==1]))

est_k <- sapply(levels(strata), function(s)
  coef(lm(pcs ~ homeless, data = ds[strata == s, ]))["homeless"])
# -1.79  0.20  -1.67  -1.99   (none significant)
ACE_strat <- sum(est_k * table(strata)) / length(PS)   # ≈ -1.31
```
$$\hat\tau_{strat}=\sum_{k=1}^K \frac{n_k}{n}\,(\bar Y_{1k}-\bar Y_{0k})$$
Five strata typically remove about 90% of the bias from a single confounder. Some residual confounding remains inside each stratum.

### 4.3 Inverse probability weighting (IPW)
Weighting by $1/P(\text{observed treatment}\mid \mathbf X)$ creates a pseudo-population in which $A\perp\mathbf X$.

$$
\hat\tau_{IPW_1}=\frac1n\sum\frac{A_iY_i}{\hat{ps}_i}-\frac1n\sum\frac{(1-A_i)Y_i}{1-\hat{ps}_i}
\qquad
\hat\tau_{IPW_2}=\frac{\sum A_iY_i/\hat{ps}_i}{\sum A_i/\hat{ps}_i}-\frac{\sum (1-A_i)Y_i/(1-\hat{ps}_i)}{\sum (1-A_i)/(1-\hat{ps}_i)}
$$

$\hat\tau_{IPW_2}$ (normalized, or Hájek) has weights that sum to 1 in each arm. It is more stable and more efficient, so **prefer it**.

```r
ACE.1 <- mean(A*Y/PS) - mean((1-A)*Y/(1-PS))                        # -1.65
ACE.2 <- sum(A*Y/PS)/sum(A/PS) - sum((1-A)*Y/(1-PS))/sum((1-A)/(1-PS))  # -1.30

# Same thing as a weighted regression (a marginal structural model)
IPTW <- ifelse(A == 1, 1/PS, 1/(1-PS))
boxplot(IPTW ~ A)                    # check for extreme weights
library(survey)
design.ps <- svydesign(ids = ~1, weights = ~IPTW, data = ds)
summary(svyglm(pcs ~ homeless, design = design.ps))   # coef -1.3028 = ACE.2
```

> **Extreme weights.** A subject with PS near 0 or 1 gets a huge weight and dominates the estimate. Inspect `summary(IPTW)`. If needed, truncate the weights (e.g. cap at 20 or at the 99th percentile) or trim the sample.

### 4.4 Doubly robust (AIPW)
Combines a PS model with outcome models. The estimator is **consistent if either model is correct**.

1. PS model: $\hat{ps}_i=\text{expit}(\mathbf x_i^\top\hat\alpha)$
2. Outcome model fit on the **treated only**, then predicted for **everyone**: $\hat m_1(\mathbf x_i)$
3. Outcome model fit on the **controls only**, then predicted for **everyone**: $\hat m_0(\mathbf x_i)$
4. Plug into

$$
\hat\tau_{DR}=\frac1n\sum\frac{A_iY_i-(A_i-\hat{ps}_i)\hat m_1(\mathbf X_i)}{\hat{ps}_i}
-\frac1n\sum\frac{(1-A_i)Y_i+(A_i-\hat{ps}_i)\hat m_0(\mathbf X_i)}{1-\hat{ps}_i}
$$

```r
out1 <- lm(pcs ~ age + factor(female) + i1 + mcs, data = ds, subset = homeless == 1)
out0 <- lm(pcs ~ age + factor(female) + i1 + mcs, data = ds, subset = homeless == 0)
m1 <- predict(out1, ds)          # predict for ALL subjects
m0 <- predict(out0, ds)
DR.est <- mean((A*Y - (A-PS)*m1)/PS) - mean(((1-A)*Y + (A-PS)*m0)/(1-PS))   # -1.21
```

### 4.5 Regression adjustment and g-computation (Ch7 Part I)
The g-formula $ACE=E_{\mathbf X}\{m(1,\mathbf X)-m(0,\mathbf X)\}$, with $m(a,\mathbf X)=E(Y\mid A=a,\mathbf X)$, says: **predict every subject's outcome under $A=1$ and under $A=0$, then average the difference over the whole sample.**

- No interaction: $E(Y\mid A,\mathbf X)=\beta_0+\beta_AA+\boldsymbol\beta^\top\mathbf X$ gives $ACE=\beta_A$.
- With effect modifiers: $ACE=\beta_A+\boldsymbol\gamma^\top E(\mathbf X^*)$. **$\beta_A$ alone is the effect at $\mathbf X^*=0$, not the ACE** (pitfall 5). Average the predictions.
- **PS regression adjustment.** Replace $\mathbf X$ by the scalar $ps(\mathbf X)$, which is valid because of the balancing property. Model it flexibly, e.g. $Y\sim A\times \text{ns}(ps,3)$, then average the predicted contrasts. This needs **both** the PS model and the outcome model to be correct, so it is *not* doubly robust.
- Non-identity links (logistic, Poisson): $\beta_A$ is a *conditional* effect even without interactions. Always use the averaged predictions to get a marginal effect (§8.2).

```r
# (i) outcome regression on X with A x X interactions
f  <- lm(pcs ~ homeless * (age + factor(female) + i1 + mcs), data = ds)
d1 <- transform(ds, homeless = 1); d0 <- transform(ds, homeless = 0)
ACE_gcomp <- mean(predict(f, d1) - predict(f, d0))

# (ii) PS regression adjustment
library(splines)
ds$ps <- PS
coef(lm(pcs ~ homeless + ps, data = ds))["homeless"]          # linear in ps: gamma_A
f_ps <- lm(pcs ~ homeless * ns(ps, 3), data = ds)             # flexible, with interaction
ACE_psreg <- mean(predict(f_ps, transform(ds, homeless = 1)) -
                  predict(f_ps, transform(ds, homeless = 0)))
# SE: bootstrap, refitting the PS AND the outcome model in every resample (template 4e)
```

### 4.6 Matching variants (Ch7 Part II, A4 Q3)

**ATT, ATC and ATE.** Nearest-neighbour matching of each treated subject to a control estimates the effect among the treated, $ACET=E(Y^1-Y^0\mid A=1)$. Matching the controls estimates $ACEC$. The two combine to $ACE=\frac{n_1}{n}ACET+\frac{n_0}{n}ACEC$, which is what `estimand = "ATE"` does.

| Option | Effect |
|---|---|
| `M = 3` (1:M) | more matches per unit: lower variance, a little more bias |
| `replace = FALSE` | each control used once; only sensible for the ATT with many controls |
| `caliper = 0.2` | only match within 0.2 SD of the PS; units without a match are **dropped** (check `rr$ndrops`) and the estimand changes |
| `X = covariate matrix`, `Weight = 2` | Mahalanobis matching on the covariates themselves: no PS model needed |
| `BiasAdjust = TRUE` | Abadie–Imbens regression correction for leftover covariate differences inside pairs; recommended for covariate matching |

```r
rr_att <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATT")
rr_atc <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATC")
mean(A) * rr_att$est + (1 - mean(A)) * rr_atc$est       # = ACE

rr_cal <- Match(Y = Y, Tr = A, X = PS, estimand = "ATE", caliper = 0.2); rr_cal$ndrops

Xcov   <- model.matrix(~ age + factor(female) + i1 + mcs, data = ds)[, -1]
rr_mah <- Match(Y = Y, Tr = A, X = Xcov, M = 1, replace = TRUE, estimand = "ATE",
                Weight = 2, BiasAdjust = TRUE)
c(est = rr_mah$est, se = rr_mah$se)                     # Abadie-Imbens SE
```
NHEFS (A4 Q3): IPW₂ 3.45 kg, bias-adjusted Mahalanobis matching 3.80 kg (wider CI), DR 3.37 kg. All three CIs overlap. Matching balanced the categorical covariates well; close matches on continuous ones (`smokeintensity`) were harder to find.

> **Non-continuous outcome after matching** (A4 Q2): `Match()` without `Y` just returns the pairs. Refit the outcome model on the matched sample with the match weights, e.g. `glm(Y[idx] ~ A[idx], family = quasipoisson, weights = c(rr$weights, rr$weights))`.

### 4.7 Choosing a method
| Method | Strength | Weakness |
|---|---|---|
| Regression / g-computation | efficient; easy to use with any outcome type | relies entirely on the outcome model; extrapolates where overlap is poor |
| Matching | intuitive; balance is easy to show | discards or reuses data; results depend on options (M, caliper, replacement) |
| Stratification | simple; shows effect heterogeneity across PS | residual confounding inside strata; a coarse summary |
| IPW | uses all data; gives a marginal effect directly | unstable when weights are extreme |
| Doubly robust | two chances to get a model right; often the smallest SE | both models still have to be specified; extreme weights still hurt |

---

## 5. Step 4: Check covariate balance (`std.diff`)

**Why:** the balancing property says $\mathbf X\perp A\mid ps(\mathbf X)$. If the PS model is right, the adjusted groups should look alike on every covariate. If they don't, **go back to Step 2** and refine the PS model: add interactions, squared terms or splines, or try GBM or CBPS.

### 5.1 The metric: absolute standardized mean difference
$$
ASMD^{(j)}=\frac{|\bar X^w_{j,1}-\bar X^w_{j,0}|}{sd(X_{j,1})},\qquad
\bar X^w_{j,1}=\frac{\sum w_iA_iX_{ij}}{\sum w_iA_i},\quad
\bar X^w_{j,0}=\frac{\sum w_i(1-A_i)X_{ij}}{\sum w_i(1-A_i)}
$$
The denominator is the **unweighted SD in the treated group**. Summarize across covariates with the mean, max or median ASMD. **Rule of thumb: ASMD < 0.1 is good and < 0.2 is acceptable.** Another metric is the weighted Kolmogorov–Smirnov (KS) statistic, which compares whole distributions, not just means.

### 5.2 The function (from `stddiff.R`)
```r
std.diff <- function(u, z, w) {
  if (!is.factor(u)) {                       # numeric covariate
    sd1 <- sd(u[z == 1], na.rm = TRUE)       # treated-group SD (unweighted)
    if (sd1 > 0) {
      result <- abs(weighted.mean(u[z == 1], w[z == 1], na.rm = TRUE) -
                    weighted.mean(u[z == 0], w[z == 0], na.rm = TRUE)) / sd1
    } else { result <- 0; warning("Covariate with standard deviation 0.") }
  } else {                                   # factor: one ASMD per level
    result <- NULL
    for (u.level in levels(u))
      result <- c(result, std.diff(as.numeric(u == u.level), z, w))
  }
  return(result)
}
```
- `u`: covariate. `z`: 0/1 treatment. `w`: weights.
- A factor with $K$ levels returns $K$ values, one per level indicator. A binary factor returns two **identical** values, because the two indicators mirror each other.

### 5.3 Which weights to pass for each method
| Method | Call |
|---|---|
| Before adjustment | `std.diff(u, A, rep(1, n))` |
| IPW | `std.diff(u, A, IPTW)` |
| Matching | stack the matched indices and use the match weights `rr$weights` (below) |
| Stratification | unit weights **within each stratum** |

```r
x <- data.frame(age, factor(female), i1, mcs)

sapply(x, std.diff, homeless, rep(1, length(PS)))     # raw
sapply(x, std.diff, homeless, IPTW)                   # after IPW

idx <- c(rr$index.treated, rr$index.control)          # after matching
wm  <- c(rr$weights, rr$weights)                      # < 1 for ties / M > 1; = 1 otherwise
sapply(x[idx, ], std.diff, homeless[idx], wm)

for (s in levels(strata)) { k <- strata == s          # within strata
  print(sapply(x[k, ], std.diff, homeless[k], rep(1, sum(k)))) }
```

### 5.4 HELP results
| Covariate | Raw | After IPW | After matching |
|---|---|---|---|
| age | 0.161 | 0.014 | 0.032 |
| female | 0.211 | 0.008 | 0.121 |
| i1 (alcohol) | **0.406** | 0.031 | 0.059 |
| mcs | 0.145 | 0.007 | 0.050 |

IPW brings every ASMD below 0.05, so the PS model is adequate. Before adjustment, alcohol intake (`i1`) was the main source of confounding.

---

## 6. Step 5: Standard errors

The PS is **estimated**, and that uncertainty should flow into the SE of the ACE.

| Approach | Accounts for PS estimation? | HELP SE (IPW₂) |
|---|---|---|
| `svyglm` robust sandwich | **no** (treats the weights as fixed, usually conservative) | 1.075 |
| Bootstrap, **refitting the PS in each resample** | yes | 1.022 |
| Stacked estimating-equation sandwich | yes | 1.022 |

### 6.1 Bootstrap (works for IPW, DR, anything)
```r
B <- 1000; est <- numeric(B)
for (b in 1:B) {
  d  <- ds[sample(nrow(ds), replace = TRUE), ]
  ps <- fitted(glm(homeless ~ age + factor(female) + i1 + mcs, data = d, family = binomial))
  est[b] <- sum(d$homeless*d$pcs/ps)/sum(d$homeless/ps) -
            sum((1-d$homeless)*d$pcs/(1-ps))/sum((1-d$homeless)/(1-ps))
}
sd(est)                                  # bootstrap SE
quantile(est, c(.025, .975))             # percentile CI
```
**The PS model must be refit inside the loop.** Reusing the original `PS` ignores the estimation uncertainty.

### 6.2 Stacked estimating equations (M-estimation)
Stack the PS score equations with the IPW₂ equations for $\mu_1$ and $\mu_0$, and solve them jointly for $\theta=(\beta,\mu_1,\mu_0)$:
$$
U_i(\theta)=\Big(\ \mathbf X_i(A_i-ps_i),\ \ \tfrac{A_i(Y_i-\mu_1)}{ps_i},\ \ \tfrac{(1-A_i)(Y_i-\mu_0)}{1-ps_i}\ \Big),\qquad
\hat V=\tfrac1n H^{-1}JH^{-T}
$$
with $H=-\partial \bar U/\partial\theta$ and $J=\frac1n\sum U_iU_i^\top$. Then $Var(\hat\mu_1-\hat\mu_0)=V_{11}+V_{00}-2V_{10}$.

```r
library(numDeriv)
X <- model.matrix(glm1); n <- nrow(X); p <- ncol(X)
theta.hat <- c(coef(glm1), mu1, mu0)
U <- function(theta) {
  beta <- theta[1:p]; mu1 <- theta[p+1]; mu0 <- theta[p+2]
  ps <- as.vector(plogis(X %*% beta))
  cbind(X * (A - ps), A*(Y - mu1)/ps, (1-A)*(Y - mu0)/(1-ps))
}
H <- -jacobian(function(th) colMeans(U(th)), theta.hat)
J <- crossprod(U(theta.hat)) / n
V <- solve(H) %*% J %*% t(solve(H)) / n
SE.ACE <- sqrt(V[p+1,p+1] + V[p+2,p+2] - 2*V[p+1,p+2])   # 1.022
```
For **IPW₁** the slides stack a single equation, $A_iY_i/ps_i-(1-A_i)Y_i/(1-ps_i)-\tau$, after the PS scores. $\tau$ is then the last element of $\theta$.

### 6.3 Doubly robust: influence-function SE (Ch7 Part III)
$$
\widehat{Var}(\hat\tau_{DR})=\frac1{n^2}\sum_i\hat I_i^2,\qquad
\hat I_i=\frac{A_iY_i-(A_i-\hat{ps}_i)\hat m_1(\mathbf X_i)}{\hat{ps}_i}-\frac{(1-A_i)Y_i+(A_i-\hat{ps}_i)\hat m_0(\mathbf X_i)}{1-\hat{ps}_i}-\hat\tau_{DR}
$$
```r
I_i <- (A*Y - (A-PS)*m1)/PS - ((1-A)*Y + (A-PS)*m0)/(1-PS) - DR.est
SE.DR <- sqrt(sum(I_i^2)) / length(Y)
```
This formula is only reliable when **both** models are correct. Report the bootstrap SE (§6.1) as the primary one. On NHEFS (template run) the two were 0.50 (IF) and 0.52 (bootstrap).

---

## 7. Comparing and reporting

| Method | ACE | SE |
|---|---|---|
| Naive | −2.06 | 1.01 |
| Matching | −1.28 | 1.23 |
| Stratification | −1.79, 0.20, −1.67, −1.99 (avg −1.31) | – |
| IPW₂ | −1.30 | 1.02–1.08 |
| Doubly robust | −1.21 | 1.02 |

The template's summary table (§7) also reports g-computation, PS regression adjustment and bias-adjusted Mahalanobis matching, with bootstrap or Abadie–Imbens SEs. §4f compares the matching variants.

**Interpretation.** After adjusting for age, sex, alcohol intake and mental health, the estimated effect of homelessness on PCS is about −1.2 to −1.3 points, and no method finds it significant. About 40% of the naive association (−2.06) came from confounding. When different methods agree like this, the conclusion is more credible.

### Reporting checklist
- [ ] Causal question and estimand (ATE or ATT) stated
- [ ] Confounders listed and justified; SITA argued
- [ ] PS model specified; overlap plot shown; trimming or truncation reported
- [ ] Balance table (ASMD before and after) with a threshold stated
- [ ] ACE from at least one primary method plus sensitivity methods
- [ ] SE method stated, and it accounts for PS estimation
- [ ] Weight distribution shown; truncation / stabilization reported, with a sensitivity analysis (§8.1)
- [ ] Missing data handled and the mechanism discussed (§8.6); survey design accounted for if generalizing to the US population (§8.7)
- [ ] Sensitivity to unmeasured confounding, e.g. the E-value (§8.11)
- [ ] Limitations: unmeasured confounding, model dependence

---

## 8. Extensions: other treatment and outcome types, design issues

### 8.1 Stabilized, truncated and trimmed weights (Ch8 Part I, A4 Q3)
| Weight | Formula | Note |
|---|---|---|
| unstabilized IPTW | $1/P(A=A_i\mid\mathbf X_i)$ | pseudo-population of size about $2n$ |
| stabilized | $sw_i=P(A=A_i)/P(A=A_i\mid\mathbf X_i)$ | mean about 1. The same estimate for a binary $A$ (saturated MSM), more efficient for unsaturated MSMs (continuous, multi-level, time-varying $A$). **Does not fix positivity violations.** |
| truncated | `pmin(w, 10)` or cap at the 1st/99th percentile | a little bias in exchange for less variance; report how many weights were capped |
| trimmed sample | keep $0.1\le \hat{ps}\le0.9$ | removes subjects outside common support. **The estimand changes** to the ACE in the overlap population. |

Why stabilized weights work: $f_w(a,\mathbf x)=sw\cdot f(a,\mathbf x)=P(A=a)f(\mathbf x)$, so $A\perp\mathbf X$ in the pseudo-population.

```r
SW  <- ifelse(A == 1, mean(A)/PS, (1 - mean(A))/(1 - PS))
w10 <- pmin(IPTW, 10); sum(IPTW > 10)                  # cap at 10 (A4 Q3: 5 weights capped)
q   <- quantile(IPTW, c(.01, .99)); w_pct <- pmin(pmax(IPTW, q[1]), q[2])
# truncate INSIDE the bootstrap loop too, so the SE matches the estimator
```
Template §9 tabulates the IPW₂ ACE, the largest weight and the mean ASMD under each scheme.

### 8.2 Binary and count outcomes: causal RD, RR, OR (Ch8 Part I, A2, A4 Q2)
| MSM | Causal parameter | Weighted fit |
|---|---|---|
| $P(Y^a=1)=\psi_0+\psi_1a$ | $RD=\psi_1$ | `svyglm(Y ~ A, design)` |
| $\log P(Y^a=1)=\theta_0+\theta_1a$ | $RR=e^{\theta_1}$ | `svyglm(..., family = quasipoisson)` |
| $\text{logit}\,P(Y^a=1)=\beta_0+\beta_1a$ | $OR=e^{\beta_1}$ | `svyglm(..., family = quasibinomial)` |
| $\log E(Y^a)=\alpha_0+\gamma a$, count $Y$ | rate ratio $e^{\gamma}$ | `glm(Y ~ A, family = quasipoisson, weights = w)` |

Use the quasi families: they accept non-integer weights without warnings and give robust SEs.

All three measures follow from the two marginal risks $\hat p_1=\hat P(Y^1=1)$ and $\hat p_0=\hat P(Y^0=1)$, which any method can supply:
```r
eff <- function(p1, p0) c(RD = p1 - p0, RR = p1/p0, OR = (p1/(1-p1)) / (p0/(1-p0)))
# IPW (Hajek)
eff(weighted.mean(Yb[A==1], IPTW[A==1]), weighted.mean(Yb[A==0], IPTW[A==0]))
# g-computation: logistic outcome model, average the predicted risks
fo <- glm(Yb ~ A * (age + factor(female) + i1 + mcs), family = binomial)
eff(mean(predict(fo, transform(ds, A = 1), type = "response")),
    mean(predict(fo, transform(ds, A = 0), type = "response")))
# DR: same AIPW formula as §4.4, with m1/m0 = predicted probabilities from arm-specific logistic fits
```
- **Bootstrap** the whole pipeline. Build CIs for RR and OR on the log scale and exponentiate (template §10).
- The exponentiated coefficient of $A$ from `glm(Y ~ A + X, binomial)` is a **conditional** OR. It is not the marginal causal OR, because the OR is non-collapsible.
- OR ≈ RR only for a rare outcome (A2: OR 2.36 vs RR 2.24 with risks of 4–9%). The gap grows as the outcome becomes common, e.g. steatosis or short sleep in NHANES. Report RD and RR for interpretation.
- Robins et al.'s worked table (Ch8, Example 1): crude RR 0.44, causal RR 0.50. IPW builds the pseudo-population in which $P(A=1\mid X)=0.5$ in every stratum.

### 8.3 Continuous treatment: GPS-weighted MSM (Ch8 Part I, Example 2)
Typical NHANES exposures of this kind: `mvpa_min`, `sleep_avg`, `caff_mg`. The generalized propensity score replaces $P(A\mid\mathbf X)$ with a density:
$$
sw_i=\frac{f(A_i)}{f(A_i\mid\mathbf X_i)},\qquad \hat f(A_i)=\phi\Big(\tfrac{A_i-\bar A}{s_A}\Big)\Big/s_A,\quad \hat f(A_i\mid\mathbf X_i)=\phi\Big(\tfrac{A_i-\mathbf X_i^\top\hat\beta}{\tilde\sigma}\Big)\Big/\tilde\sigma
$$
```r
den  <- lm(A ~ X1 + X2 + X3, data = ds)               # A | X, normal linear model
qqnorm(resid(den)); qqline(resid(den))                # check normality; transform A if skewed
num  <- dnorm(ds$A, mean(ds$A), sd(ds$A))
dens <- dnorm(ds$A, fitted(den), summary(den)$sigma)
ds$sw <- num / dens; boxplot(ds$sw)                   # stabilized; inspect, truncate if needed

des <- svydesign(ids = ~1, weights = ~sw, data = ds)
svyglm(Y ~ A, design = des)                           # causal slope per unit of A
svyglm(Y ~ A + I(A^2), design = des)                  # or splines: flexible dose-response
svyglm(Yb ~ A, design = des, family = quasibinomial)  # binary Y: causal log OR per unit
```
- **Balance check:** there are no "groups" any more. Use the **weighted correlation** between $A$ and each covariate, target $|r|<0.1$: `cov.wt(cbind(x, A), wt = sw, cor = TRUE)$cor[1, 2]`.
- The linear MSM assumes a linear dose-response. Add $a^2$ or splines if that is implausible.
- Skewed or zero-inflated doses (`mvpa_min`, `caff_mg`) break the normal density. Transform (log1p), dichotomize with a justified cut-off, or model the GPS with boosting (Zhu, Coffman & Ghosh 2015).
- SE: `svyglm` treats the weights as fixed. Bootstrap and re-estimate the weights each time (template §11).

### 8.4 Multi-level treatment (Ch8 Part I, *supplementary code*)
Example: sleep duration categorized as short / normal / long. Model $P(A=k\mid\mathbf X)$ with multinomial logistic regression. Then weight by $1/P(A=A_i\mid\mathbf X_i)$, or by the stabilized $P(A=A_i)/P(A=A_i\mid\mathbf X_i)$:
```r
library(nnet)
ds$A <- relevel(factor(ds$A), ref = "normal")
mfit  <- multinom(A ~ X1 + X2 + X3, data = ds, trace = FALSE)
P     <- fitted(mfit)                                          # n x K matrix
p_obs <- P[cbind(seq_len(nrow(ds)), as.integer(ds$A))]         # P(observed level | X)
ds$sw <- as.numeric(prop.table(table(ds$A))[ds$A]) / p_obs
summary(svyglm(Y ~ A, design = svydesign(ids = ~1, weights = ~sw, data = ds)))
# each coefficient = E(Y^k) - E(Y^ref)
# balance: each level vs the rest
sapply(levels(ds$A), function(k)
  sapply(ds[, c("X1","X2","X3")], std.diff, as.integer(ds$A == k), ds$sw))
```
Positivity must hold for **every** level, so check the overlap of each column of `P`.

### 8.5 Time-varying treatment (Ch8 Part II)
With data $(X(0),A(0),X(1),A(1),\dots,Y)$, a covariate that is affected by earlier treatment and also confounds later treatment **cannot be handled by regression adjustment**. Conditioning on it blocks part of the effect of earlier treatment. MSMs with IPW avoid this. Identification requires **sequential ignorability**, $A(t)\perp Y^{\bar a}\mid \bar A(t-1),\bar X(t)$.
$$
sw_i=\prod_{t=0}^K\frac{P(A(t)=a_i(t)\mid\bar A(t-1))}{P(A(t)=a_i(t)\mid\bar A(t-1),\bar X(t))}
$$
```r
pr_obs <- function(fit, a) ifelse(a == 1, fitted(fit), 1 - fitted(fit))
w1n <- pr_obs(glm(A1 ~ 1,            binomial, hiv), hiv$A1)
w1d <- pr_obs(glm(A1 ~ X1,           binomial, hiv), hiv$A1)
w2n <- pr_obs(glm(A2 ~ A1,           binomial, hiv), hiv$A2)
w2d <- pr_obs(glm(A2 ~ X1 + X2 + A1, binomial, hiv), hiv$A2)
hiv$sw <- (w1n/w1d) * (w2n/w2d)                       # unstabilized: 1/(w1d*w2d)
des <- svydesign(ids = ~1, weights = ~sw, data = hiv)
summary(svyglm(Y ~ A1 + A2, design = des))            # effect of each period's treatment
summary(svyglm(Y ~ A1 * A2, design = des))            # saturated: test the interaction
# alternative MSM: Y ~ cum(a) = A1 + A2 (effect only through cumulative dose)
```
Checked on simulated data with a true MSM $E(Y^{a_1a_2})=-1.1a_1-0.8a_2$ ($n=200{,}000$): the MSM gave $-1.10,-0.80$. `lm(Y ~ A1 + A2 + X1 + X2)` gave $-0.59$ for $A_1$, because it adjusts away the part of $A_1$'s effect that runs through $X_2$.
*NHANES 2021–2023 is cross-sectional, so this applies only if it is linked to follow-up data.*

### 8.6 Missing covariates: IPW for missingness (A3 Q2(d–e))
Complete-case analysis is unbiased only under MCAR (roughly; more precisely, when missingness is unrelated to the outcome given the model's covariates). With `pir` about 10–15% missing:
1. Define $R_i=1$ if the covariate is observed. Fit `glm(R ~ A + Y + other X, binomial)`. Significant predictors are **evidence against MCAR**.
2. Weight complete cases by $1/\hat P(R_i=1\mid\cdot)$. This is valid under **MAR** given the variables in that model.
3. Multiply by the treatment IPTW; fit the PS model on the complete cases with the missingness weights.
```r
ds$R <- as.integer(!is.na(ds$pir))
r_fit <- glm(R ~ A + Y + age + female + educ, family = binomial, data = ds)
ds$w_obs <- 1 / fitted(r_fit)
cc <- subset(ds, R == 1)
ps <- fitted(glm(A ~ pir + age + female + educ, family = quasibinomial, data = cc, weights = w_obs))
w  <- cc$w_obs * ifelse(cc$A == 1, 1/ps, 1/(1 - ps))
```
For matched pairs (A3(e)), the pair weight is the product of the two members' weights.
*Supplementary:* multiple imputation (`mice`, with $A$ and $Y$ in the imputation model) is the usual alternative. Run the PS analysis in each imputed set and pool with Rubin's rules.

### 8.7 NHANES survey weights (*supplementary*, not on the slides)
Without survey weights, the PS analysis estimates the ACE **in the sample**. To generalize to the US population (DuGoff, Schuler & Stuart 2014):
1. include the survey weight in the PS model, as a covariate or as a `weights =` argument;
2. final weight = survey weight × IPTW;
3. analyse with the full design (`SDMVPSU`, `SDMVSTRA`, `nest = TRUE`).
```r
ds$w_comb <- ds$WTMEC2YR * IPTW
des <- svydesign(ids = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~w_comb, nest = TRUE, data = nhanes_all)
des_sub <- subset(des, analytic_sample)        # subset AFTER building the design (correct variance)
svyglm(Y ~ A, design = des_sub)
```
Use `WTDR2D` instead of `WTMEC2YR` when the analysis uses the dietary recalls. Balance should be checked with the combined weights (template §13).

### 8.8 Time-to-event outcome (Ch5 + Ch8; Cole et al. 2003)
The marginal hazard ratio comes from a Cox model with IPW weights. The robust (sandwich) SE accounts for the weighting; bootstrap if PS uncertainty matters.
```r
library(survival)
fit <- coxph(Surv(time, status) ~ A, data = ds, weights = IPTW, robust = TRUE)
summary(fit)                                         # use the "robust se" column
km  <- survfit(Surv(time, status) ~ A, data = ds, weights = IPTW)   # adjusted survival curves
plot(km, col = 1:2); cox.zph(fit)                    # check proportional hazards
```
*NHANES 2021–2023 has no linked mortality file yet, so this matters only for older cycles.*

### 8.9 Matched designs and conditional logistic regression (Ch4, A3)
After **1:1 PS matching without replacement** with a binary outcome, the pairs are a matched design. Analyse within pairs, so that pair-specific nuisance terms cancel:
```r
mm <- Match(Tr = A, X = PS, M = 1, replace = FALSE, estimand = "ATT", caliper = 0.2)
pairs <- data.frame(y    = Yb[c(mm$index.treated, mm$index.control)],
                    A    = rep(1:0, each = length(mm$index.treated)),
                    pair = rep(seq_along(mm$index.treated), 2))
library(survival)
clogit(y ~ A + strata(pair), data = pairs)          # conditional (within-pair) OR, ATT
mcnemar.test(table(pairs$y[pairs$A == 1], pairs$y[pairs$A == 0]))   # discordant pairs
```
For a matched **case–control** study (A3), `clogit(case ~ exposure + X + strata(set))` gives adjusted ORs. Ignoring the matching (unconditional `glm`) gave OR 8.24 against 7.25 from `clogit`. Incomplete pairs drop out of the conditional likelihood.

### 8.10 Instrumental variables and regression discontinuity (A1, A2 report; *supplementary code*)
Use these when SITA is implausible but a variable $Z$ shifts treatment without affecting $Y$ directly.
- **Assumptions:** relevance ($Z$ moves $A$; first-stage $F>10$), exclusion ($Z$ affects $Y$ only through $A$), independence ($Z$ is as good as random), monotonicity (no defiers). Under these the estimand is the **LATE** among compliers, not the ACE.
- **Fuzzy RDD** is IV with $Z=1\{\text{running variable}\ge c\}$, estimated locally around the cut-off. Example (A1 report): HPV vaccine eligibility by birth date, two-stage regression, intention-to-treat effect = the effect of eligibility.
```r
wald <- (mean(Y[Z==1]) - mean(Y[Z==0])) / (mean(A[Z==1]) - mean(A[Z==0]))   # binary Z, no X
s1 <- lm(A ~ Z + X1 + X2); summary(s1)$fstatistic                           # relevance
s2 <- lm(Y ~ fitted(s1) + X1 + X2)          # 2SLS point estimate; its lm() SE is WRONG
# correct SEs: AER::ivreg(Y ~ A + X1 + X2 | Z + X1 + X2) or bootstrap both stages
```
Exclusion and independence can't be tested, just like SITA. Argue them from subject-matter knowledge.

### 8.11 Sensitivity to unmeasured confounding: E-value (*supplementary*)
The E-value (VanderWeele & Ding 2017) is the minimum strength of association, on the RR scale, that an unmeasured confounder would need with **both** $A$ and $Y$ to fully explain away the estimate:
$$
E=RR+\sqrt{RR(RR-1)}\quad(\text{use }1/RR\text{ if }RR<1)
$$
Compute it for the point estimate and for the CI limit closest to 1 (that limit's E-value is 1 if the CI crosses the null). For a continuous $Y$, approximate $RR\approx e^{0.91\,d}$ with $d=\widehat{ACE}/SD(Y)$.
```r
evalue <- function(rr) { rr <- ifelse(rr < 1, 1/rr, rr); rr + sqrt(rr*(rr - 1)) }
evalue(exp(0.91 * abs(ACE.2) / sd(Y)))           # template §14
```
NHEFS check (template run, main-effects PS: IPW₂ 3.34 kg, sandwich SE 0.50, SD(Y) 7.88): E-value 2.30, CI limit 1.96. An unmeasured confounder associated with both quitting and weight gain at RR ≈ 2 could move the CI to include 0.

---

## 9. Common pitfalls

1. **Putting $Y$ into the PS model**, or picking the PS model by how the effect estimate looks. Pick it by balance only.
2. **Calling the PS model good because of AUC or significant coefficients.** The goal is balance, not prediction.
3. **Ignoring poor overlap.** It produces extreme weights and unstable estimates.
4. **Bootstrapping without refitting the PS.** The SE comes out too small or wrong.
5. **Reading $\beta_A$ from a model with interactions as the ACE.** See Ch7 §2: average over $\mathbf X$.
6. **Comparing ASMD values computed with different formulas.** `stddiff.R` divides by the treated SD; `cobalt` and `tableone` may use a pooled SD.
7. **One-sided p-value formulas**, such as `pnorm(z)*2`. Use `2*pnorm(-abs(z))`.
8. **Treating balance on $\mathbf X$ as proof of no confounding.** Unmeasured confounders can't be checked.
9. **Adjusting for a post-treatment variable** (a mediator such as `bmi`, or a time-varying confounder affected by earlier treatment). It blocks part of the effect; use an MSM (§8.5).
10. **Reading a conditional OR or HR as the marginal causal effect.** Average the predictions (g-computation) or fit a weighted MSM (§8.2).
11. **Truncating or trimming without saying so**, or truncating in the main estimate but not inside the bootstrap.
12. **Calling a caliper or trimmed estimate the ACE.** Dropping subjects changes the target population.

---

## 10. R quick reference

| Task | Code |
|---|---|
| PS | `PS <- fitted(glm(A ~ X, family = binomial))` |
| PS (LightGBM) | `lgb.train(list(objective="binary", ...), lgb.Dataset(Xmat, label=A))`; pick `num_iteration` by min mean ASMD |
| PS (OAL) | `glmnet(Xs, A, family="binomial", penalty.factor=abs(beta_ols)^-gamma)`; pick λ by min wAMD |
| PS (OAL, package) | `fit <- oalasso::oal(A ~ X, data = ds, outcome = ~ Y)`; `PS <- fit$ps` |
| Overlap | `tapply(PS, A, summary)`; `hist(PS[A==a])` |
| Match | `Matching::Match(Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATE")` |
| Strata | `cut(PS, quantile(PS, 0:4/4), include.lowest = TRUE)` |
| IPTW | `ifelse(A == 1, 1/PS, 1/(1-PS))` |
| Weighted MSM | `svyglm(Y ~ A, design = svydesign(ids = ~1, weights = ~IPTW, data = ds))` |
| DR | `mean((A*Y-(A-PS)*m1)/PS) - mean(((1-A)*Y+(A-PS)*m0)/(1-PS))` |
| Balance | `sapply(x, std.diff, A, w)` |
| SE | bootstrap with the PS refit, or `numDeriv::jacobian` stacked sandwich |
| G-computation | `f <- lm(Y ~ A*X)`; `mean(predict(f, transform(d, A=1)) - predict(f, transform(d, A=0)))` |
| PS regression | `lm(Y ~ A * splines::ns(ps, 3))`, then average the predicted contrast |
| ATT / ATC | `Match(..., estimand = "ATT")`; ACE = `mean(A)*ATT + (1-mean(A))*ATC` |
| Covariate matching | `Match(Y, A, X = model.matrix(~X)[,-1], Weight = 2, BiasAdjust = TRUE)` |
| DR SE (IF) | `sqrt(sum(I_i^2))/n` |
| Stabilized weights | `ifelse(A==1, mean(A)/PS, (1-mean(A))/(1-PS))`; truncate with `pmin(w, 10)` |
| Causal RD / RR / OR | weighted `svyglm(Y ~ A)` with gaussian / `quasipoisson` / `quasibinomial` |
| Continuous A (GPS) | `dnorm(A, mean(A), sd(A)) / dnorm(A, fitted(lm(A ~ X)), sigma)` |
| Multi-level A | `nnet::multinom(A ~ X)`; `sw = P(A=a) / P(A=a \| X)` |
| Time-varying A | product over t of `P(A_t \| Abar_{t-1}) / P(A_t \| Abar_{t-1}, Xbar_t)` |
| Missing covariate | `w = IPTW / P(R=1 \| A, Y, X)` |
| Survey + PS | `svydesign(ids=~SDMVPSU, strata=~SDMVSTRA, weights=~WTMEC2YR*IPTW, nest=TRUE)` |
| Survival | `coxph(Surv(t, d) ~ A, weights = IPTW, robust = TRUE)` |
| Matched pairs, binary Y | `survival::clogit(y ~ A + strata(pair))` |
| IV | first stage `lm(A ~ Z + X)`; `AER::ivreg(Y ~ A + X \| Z + X)` |
| E-value | `RR + sqrt(RR*(RR-1))` |
