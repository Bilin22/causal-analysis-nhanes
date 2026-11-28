############################################################################
# Causal Analysis Template: Propensity Score Workflow (STAT 931)
# Companion to causal_analysis_guide.md
#
# Edit the CONFIG block, then run top to bottom.
# Default config reproduces the HELP case study (homelessness -> pcs).
############################################################################

## ---- 0. CONFIG ----------------------------------------------------------
data_file  <- "help.csv"                        # path to your data
trt        <- "homeless"                        # binary treatment A (0/1)
outcome    <- "pcs"                             # continuous outcome Y
covars     <- c("age", "female", "i1", "mcs")   # confounders X
factor_vars <- c("female")                      # covariates to treat as factors
B          <- 1000                              # bootstrap replicates (slides use 10000)
set.seed(931)

# Alternative (machine-learning) PS models, Section 3b
run_lightgbm   <- TRUE        # gradient boosted trees, tuned by balance
run_oal        <- TRUE        # outcome-adaptive lasso (oalasso package + manual glmnet)
oal_candidates <- covars      # candidate covariates for OAL (may include extra variables)
boot_ml        <- FALSE       # bootstrap SEs for the ML-PS estimators (slow)
B_ml           <- 200         # replicates if boot_ml = TRUE

# Extensions, Sections 9-14 (leave NULL to skip a section)
trunc_cap   <- 10      # weight cap for the truncation sensitivity analysis (Section 9)
bin_outcome <- NULL    # name of a binary 0/1 outcome -> causal RD / RR / OR (Section 10)
cont_trt    <- NULL    # name of a continuous treatment -> GPS-weighted MSM (Section 11)
cont_covars <- covars  # confounders of the continuous treatment (must not contain cont_trt)
miss_var    <- NULL    # one covariate with missing values -> IPW for missingness (Section 12)
svy         <- NULL    # NHANES design, e.g. list(psu = "SDMVPSU", strata = "SDMVSTRA",
                       #                         weight = "WTMEC2YR")      (Section 13)

library(Matching)   # PS matching
library(survey)     # weighted regression (svyglm)
library(numDeriv)   # jacobian for the sandwich variance
library(splines)    # ns() for PS regression adjustment
if (run_lightgbm) library(lightgbm)    # install.packages("lightgbm")
if (run_oal) { library(glmnet); library(oalasso) }   # install.packages(c("glmnet","oalasso"))

## ---- helper: absolute standardized mean difference (stddiff.R) ---------
std.diff <- function(u, z, w) {
  if (!is.factor(u)) {
    sd1 <- sd(u[z == 1], na.rm = TRUE)
    if (sd1 > 0) {
      abs(weighted.mean(u[z == 1], w[z == 1], na.rm = TRUE) -
          weighted.mean(u[z == 0], w[z == 0], na.rm = TRUE)) / sd1
    } else { warning("Covariate with standard deviation 0."); 0 }
  } else {
    sapply(levels(u), function(l) std.diff(as.numeric(u == l), z, w))
  }
}

# balance table: one row per covariate (or factor level)
balance_table <- function(X, z, w) {
  out <- lapply(X, std.diff, z, w)
  v <- unlist(out)
  data.frame(term = names(v), ASMD = round(v, 4), row.names = NULL)
}

## ---- 1. DATA -----------------------------------------------------------
if (!exists("ds")) ds <- read.csv(data_file)
for (v in factor_vars) ds[[v]] <- factor(ds[[v]])
ds_full <- ds                                     # before dropping incomplete rows (Sections 11-12)
ds <- ds[complete.cases(ds[, c(trt, outcome, covars)]), ]

A <- ds[[trt]]
Y <- ds[[outcome]]
X <- ds[, covars, drop = FALSE]
n <- nrow(ds)

ps_formula  <- reformulate(covars, response = trt)
out_formula <- reformulate(covars, response = outcome)

## ---- 2. NAIVE (unadjusted) --------------------------------------------
naive <- lm(reformulate(trt, response = outcome), data = ds)
naive_est <- coef(naive)[trt]
naive_se  <- summary(naive)$coef[trt, "Std. Error"]

## ---- 3. ESTIMATE THE PROPENSITY SCORE ---------------------------------
# (optional) which covariates predict the outcome?
for (v in covars) print(summary(lm(reformulate(v, response = outcome), data = ds))$coef[-1, , drop = FALSE])

glm1 <- glm(ps_formula, data = ds, family = binomial)
PS <- fitted(glm1)
summary(glm1)

# overlap / positivity check
print(tapply(PS, A, summary))
par(mfrow = c(2, 1))
hist(PS[A == 0], breaks = seq(0, 1, 0.1), col = "lightblue", main = "", xlab = "PS | A = 0")
hist(PS[A == 1], breaks = seq(0, 1, 0.1), col = "lightblue", main = "", xlab = "PS | A = 1")
par(mfrow = c(1, 1))

## ---- 3b. ALTERNATIVE PS MODELS (LightGBM, OAL) ------------------------
# Each produces a PS vector. Steps 4-6 below use the logistic PS; the
# ML-based PS are compared through IPW2 + balance in Section 8.
ipw2 <- function(ps, a = A, y = Y)
  sum(a * y / ps) / sum(a / ps) - sum((1 - a) * y / (1 - ps)) / sum((1 - a) / (1 - ps))
mean_asmd <- function(Xb, a, w) mean(unlist(lapply(Xb, std.diff, a, w)))

## LightGBM: fit a long boosting path, pick #trees by minimum mean ASMD
lgb_ps <- function(d, nrounds = 2000, step = 25, plot_path = FALSE) {
  a  <- d[[trt]]
  Xb <- d[, covars, drop = FALSE]
  Xm <- model.matrix(~ ., data = Xb)[, -1, drop = FALSE]   # numeric matrix (factors -> dummies)
  params <- list(objective = "binary", learning_rate = 0.01,
                 num_leaves = 4, max_depth = 2, min_data_in_leaf = 20,
                 bagging_fraction = 0.8, bagging_freq = 1, lambda_l2 = 1,
                 verbose = -1, seed = 931)
  fit <- lgb.train(params = params, data = lgb.Dataset(Xm, label = a), nrounds = nrounds)
  iters <- seq(step, nrounds, by = step)
  path  <- sapply(iters, function(k) {
    ps <- predict(fit, Xm, num_iteration = k)
    mean_asmd(Xb, a, ifelse(a == 1, 1 / ps, 1 / (1 - ps)))
  })
  best_k <- iters[which.min(path)]
  if (plot_path) { plot(iters, path, type = "l", xlab = "number of trees",
                        ylab = "mean ASMD", main = "LightGBM balance path")
                   abline(v = best_k, lty = 2) }
  ps <- pmin(pmax(predict(fit, Xm, num_iteration = best_k), 0.01), 0.99)
  list(ps = ps, best_k = best_k, fit = fit)
}

## OAL, manual glmnet version (Shortreed & Ertefaie 2017 grid, wAMD selection)
oal_manual_ps <- function(d) {
  a  <- d[[trt]]; y <- d[[outcome]]
  Xs <- scale(model.matrix(reformulate(oal_candidates), data = d)[, -1, drop = FALSE])
  nn <- nrow(Xs)
  b  <- coef(lm(y ~ a + Xs))[-(1:2)]                       # outcome coefs (standardized X)
  wamd <- function(ps) {
    w <- ifelse(a == 1, 1 / ps, 1 / (1 - ps))
    sum(abs(b) * apply(Xs, 2, function(x)
      abs(weighted.mean(x[a == 1], w[a == 1]) - weighted.mean(x[a == 0], w[a == 0]))))
  }
  lambda_exp <- c(-10, -5, -2, -1, -0.75, -0.5, -0.25, 0.25, 0.49)
  gamma_vals <- 2 * (3 - lambda_exp)
  fits <- lapply(seq_along(lambda_exp), function(k) {
    pf  <- abs(b)^(-gamma_vals[k])
    lam <- (nn^lambda_exp[k] / nn) * sum(pf) / ncol(Xs)    # matches lambda_n * sum(w_j |a_j|)
    f   <- glmnet(Xs, a, family = "binomial", alpha = 1, penalty.factor = pf,
                  lambda = lam, standardize = FALSE)
    ps  <- pmin(pmax(as.vector(predict(f, Xs, type = "response")), 0.01), 0.99)
    list(ps = ps, wamd = wamd(ps), coef = setNames(as.vector(coef(f))[-1], colnames(Xs)))
  })
  best <- which.min(sapply(fits, `[[`, "wamd"))
  list(ps = fits[[best]]$ps, delta = lambda_exp[best], coef = fits[[best]]$coef,
       path = data.frame(delta = lambda_exp, gamma = gamma_vals,
                         wAMD = sapply(fits, `[[`, "wamd"),
                         n_sel = sapply(fits, function(f) sum(f$coef != 0))))
}

## OAL, oalasso package version
oal_pkg_ps <- function(d)
  oal(reformulate(oal_candidates, response = trt), data = d,
      outcome = reformulate(outcome))

if (run_lightgbm) {
  lgb_res <- lgb_ps(ds, plot_path = TRUE)
  PS_lgb  <- lgb_res$ps
  cat("LightGBM: best number of trees =", lgb_res$best_k, "\n")
  print(lgb.importance(lgb_res$fit))
}
if (run_oal) {
  fit_oal <- oal_pkg_ps(ds)
  print(fit_oal)                     # retained / excluded covariates and selected lambda
  print(fit_oal$path)                # wAMD along the lambda grid
  print(round(fit_oal$coef.path, 3)) # PS coefficients along the grid
  PS_oal <- fit_oal$ps

  oal_man <- oal_manual_ps(ds)
  print(oal_man$path)
  PS_oal_manual <- oal_man$ps
  cat("OAL package vs manual: max |PS difference| =",
      signif(max(abs(PS_oal - PS_oal_manual)), 3), "\n")
}

## ---- 4a. MATCHING -----------------------------------------------------
rr <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATE")
summary(rr)
match_est <- as.numeric(rr$est)
match_se  <- rr$se
match_p   <- 2 * pnorm(-abs(match_est / match_se))

## ---- 4b. STRATIFICATION (K = 4 PS quartiles) -------------------------
strata <- cut(PS, breaks = quantile(PS, probs = seq(0, 1, 0.25)),
              labels = c("Q1", "Q2", "Q3", "Q4"), include.lowest = TRUE)
print(table(strata, A))
strat_est <- sapply(levels(strata), function(s)
  coef(lm(reformulate(trt, response = outcome), data = ds[strata == s, ]))[trt])
names(strat_est) <- levels(strata)
strat_p <- sapply(levels(strata), function(s)
  t.test(Y[strata == s & A == 1], Y[strata == s & A == 0])$p.value)
strat_avg <- mean(strat_est)                         # equal-size strata
strat_wavg <- sum(strat_est * table(strata)) / n     # size-weighted (same idea)

## ---- 4c. INVERSE PROBABILITY WEIGHTING --------------------------------
ACE.1 <- mean(A * Y / PS) - mean((1 - A) * Y / (1 - PS))                 # Horvitz-Thompson
ACE.2 <- sum(A * Y / PS) / sum(A / PS) -
         sum((1 - A) * Y / (1 - PS)) / sum((1 - A) / (1 - PS))           # normalized (Hajek)

IPTW <- ifelse(A == 1, 1 / PS, 1 / (1 - PS))
boxplot(IPTW ~ A, main = "IPTW")                    # look for extreme weights
print(summary(IPTW))

design.ps <- svydesign(ids = ~1, weights = ~IPTW, data = ds)
msm1 <- svyglm(reformulate(trt, response = outcome), design = design.ps)
summary(msm1)                                       # coef = ACE.2; SE ignores PS estimation
ipw_svy_se <- summary(msm1)$coef[trt, "Std. Error"]

# Sandwich SE via stacked estimating equations (accounts for PS estimation)
Xm   <- model.matrix(glm1)
p    <- ncol(Xm)
mu1  <- sum(A * Y / PS) / sum(A / PS)
mu0  <- sum((1 - A) * Y / (1 - PS)) / sum((1 - A) / (1 - PS))
theta.hat <- c(coef(glm1), mu1, mu0)
U <- function(theta) {
  beta <- theta[1:p]; m1 <- theta[p + 1]; m0 <- theta[p + 2]
  ps <- as.vector(plogis(Xm %*% beta))
  cbind(Xm * (A - ps),                 # PS score equations
        A * (Y - m1) / ps,             # mu1 equation
        (1 - A) * (Y - m0) / (1 - ps)) # mu0 equation
}
H <- -jacobian(function(th) colMeans(U(th)), theta.hat)
J <- crossprod(U(theta.hat)) / n
V <- solve(H) %*% J %*% t(solve(H)) / n
ipw_sand_se <- sqrt(V[p + 1, p + 1] + V[p + 2, p + 2] - 2 * V[p + 1, p + 2])

## ---- 4d. DOUBLY ROBUST (AIPW) -----------------------------------------
dr_fun <- function(d) {
  a  <- d[[trt]]; y <- d[[outcome]]
  ps <- fitted(glm(ps_formula, data = d, family = binomial))
  m1 <- predict(lm(out_formula, data = d[a == 1, ]), newdata = d)
  m0 <- predict(lm(out_formula, data = d[a == 0, ]), newdata = d)
  mean((a * y - (a - ps) * m1) / ps) -
    mean(((1 - a) * y + (a - ps) * m0) / (1 - ps))
}
DR.est <- dr_fun(ds)

# Influence-function (sandwich) SE, Ch7 Part III: Var = sum(I_i^2) / n^2.
# Valid only if BOTH the PS and outcome models are correct; the bootstrap is safer.
m1_all <- predict(lm(out_formula, data = ds[A == 1, ]), newdata = ds)
m0_all <- predict(lm(out_formula, data = ds[A == 0, ]), newdata = ds)
I_i <- (A * Y - (A - PS) * m1_all) / PS -
       ((1 - A) * Y + (A - PS) * m0_all) / (1 - PS) - DR.est
dr_if_se <- sqrt(sum(I_i^2)) / n

## ---- 4e. REGRESSION ADJUSTMENT / G-COMPUTATION (Ch7 Part I) -----------
# g-formula: ACE = E_X[ m(1,X) - m(0,X) ]. Predict everyone under A=1 and A=0, average.
# (i) outcome regression on X with A x X interactions (beta_A alone is NOT the ACE here)
gcomp_fun <- function(d) {
  f  <- lm(reformulate(c(trt, covars, paste0(trt, ":", covars)), response = outcome), data = d)
  d1 <- d; d1[[trt]] <- 1
  d0 <- d; d0[[trt]] <- 0
  mean(predict(f, d1) - predict(f, d0))
}
# (ii) PS regression adjustment: Y ~ A * ns(ps, 3), then average the predicted contrast.
#      Needs BOTH the PS model and the outcome model correct (not doubly robust).
psreg_fun <- function(d) {
  d$.ps <- fitted(glm(ps_formula, data = d, family = binomial))
  f  <- lm(as.formula(paste(outcome, "~", trt, "* ns(.ps, 3)")), data = d)
  d1 <- d; d1[[trt]] <- 1
  d0 <- d; d0[[trt]] <- 0
  mean(predict(f, d1) - predict(f, d0))
}
gcomp_est <- gcomp_fun(ds)
psreg_est <- psreg_fun(ds)
ds$.ps <- PS
psreg_lin <- coef(lm(reformulate(c(trt, ".ps"), response = outcome), data = ds))[trt]  # Y ~ A + ps

## ---- 4f. MATCHING VARIANTS (Ch7 Part II, A4 Q3) ------------------------
# balance of a Match() object: stack matched pairs, use the Match weights (ties / M > 1)
match_asmd <- function(m) {
  idx <- c(m$index.treated, m$index.control)
  balance_table(X[idx, , drop = FALSE], A[idx], c(m$weights, m$weights))$ASMD
}
rr_att <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATT")
rr_atc <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATC")
ace_from_att_atc <- mean(A) * rr_att$est + (1 - mean(A)) * rr_atc$est   # ACE = n1/n ACET + n0/n ACEC
rr_m3  <- Match(Y = Y, Tr = A, X = PS, M = 3, replace = TRUE, estimand = "ATE")
rr_cal <- Match(Y = Y, Tr = A, X = PS, M = 1, replace = TRUE, estimand = "ATE",
                caliper = 0.2)                     # 0.2 SD of PS; unmatched units are dropped
# covariate (Mahalanobis) matching + Abadie-Imbens bias adjustment: no PS model needed
Xcov   <- model.matrix(reformulate(covars), data = ds)[, -1, drop = FALSE]
rr_mah <- Match(Y = Y, Tr = A, X = Xcov, M = 1, replace = TRUE, estimand = "ATE",
                Weight = 2, BiasAdjust = TRUE)
match_list <- list(`PS 1:1 ATE` = rr, `PS 1:1 ATT` = rr_att, `PS 1:1 ATC` = rr_atc,
                   `PS 1:3 ATE` = rr_m3, `PS caliper 0.2` = rr_cal,
                   `Mahalanobis + bias adj.` = rr_mah)
match_compare <- data.frame(
  variant   = names(match_list),
  estimate  = sapply(match_list, function(m) as.numeric(m$est)),
  AI_SE     = sapply(match_list, `[[`, "se"),
  n_dropped = sapply(match_list, function(m) round(m$ndrops)),
  mean_ASMD = sapply(match_list, function(m) mean(match_asmd(m))),
  max_ASMD  = sapply(match_list, function(m) max(match_asmd(m))),
  row.names = NULL)
print(match_compare, digits = 3)
cat("ACE from n1/n * ATT + n0/n * ATC:", round(ace_from_att_atc, 3), "\n")

## ---- 5. BOOTSTRAP SEs (refit PS in every resample) --------------------
ipw_fun <- function(d) {
  a <- d[[trt]]; y <- d[[outcome]]
  ps <- fitted(glm(ps_formula, data = d, family = binomial))
  c(IPW1 = mean(a * y / ps) - mean((1 - a) * y / (1 - ps)),
    IPW2 = sum(a * y / ps) / sum(a / ps) -
           sum((1 - a) * y / (1 - ps)) / sum((1 - a) / (1 - ps)))
}
boot <- t(replicate(B, {
  d <- ds[sample(n, n, replace = TRUE), ]
  c(ipw_fun(d), DR = dr_fun(d), gcomp = gcomp_fun(d), psreg = psreg_fun(d))
}))
boot_se <- apply(boot, 2, sd)

## ---- 6. BALANCE DIAGNOSTICS -------------------------------------------
bal_raw <- balance_table(X, A, rep(1, n))
bal_ipw <- balance_table(X, A, IPTW)
bal <- data.frame(term = bal_raw$term, raw = bal_raw$ASMD,
                  IPW = bal_ipw$ASMD, matched = match_asmd(rr))   # Match weights handle ties
print(bal)
cat("ASMD mean / max:\n")
print(sapply(bal[-1], function(v) c(mean = mean(v), max = max(v))))
cat("All ASMD < 0.1 after IPW?", all(bal$IPW < 0.1), "\n")

# balance within each PS stratum (stratification check)
for (s in levels(strata)) {
  k <- strata == s
  cat("Stratum", s, ": max ASMD =",
      round(max(balance_table(X[k, , drop = FALSE], A[k], rep(1, sum(k)))$ASMD), 3), "\n")
}

## ---- 7. SUMMARY TABLE --------------------------------------------------
results <- data.frame(
  method = c("Naive", "G-computation (Y ~ A*X)", "PS regression (Y ~ A*ns(ps))",
             "Matching", "Mahalanobis matching + bias adj.", "Stratification (avg)",
             "IPW1 (HT)", "IPW2 (normalized)", "Doubly robust"),
  ACE = c(naive_est, gcomp_est, psreg_est, match_est, as.numeric(rr_mah$est), strat_avg,
          ACE.1, ACE.2, DR.est),
  SE  = c(naive_se, boot_se["gcomp"], boot_se["psreg"], match_se, rr_mah$se, NA,
          boot_se["IPW1"], ipw_sand_se, boot_se["DR"]),
  SE_type = c("OLS", "bootstrap", "bootstrap", "Abadie-Imbens", "Abadie-Imbens", "-",
              "bootstrap", "sandwich (stacked EE)", "bootstrap")
)
results$CI_low  <- results$ACE - 1.96 * results$SE
results$CI_high <- results$ACE + 1.96 * results$SE
print(results, digits = 3)
cat("Stratum-specific effects:", round(strat_est, 3), "\n")
cat("IPW2 SEs -> svyglm:", round(ipw_svy_se, 3),
    " sandwich:", round(ipw_sand_se, 3),
    " bootstrap:", round(boot_se["IPW2"], 3), "\n")
cat("DR SEs -> bootstrap:", round(boot_se["DR"], 3),
    " influence function:", round(dr_if_se, 3), "\n")
cat("PS regression, linear Y ~ A + ps: beta_A =", round(psreg_lin, 3), "\n")

## ---- 8. COMPARE PS MODELS (IPW2 estimate + balance) --------------------
ps_list <- list(logistic = PS)
if (run_lightgbm) ps_list$lightgbm <- PS_lgb
if (run_oal) { ps_list$oal_pkg <- PS_oal; ps_list$oal_manual <- PS_oal_manual }

ml_se <- setNames(rep(NA_real_, length(ps_list)), names(ps_list))
ml_se["logistic"] <- boot_se["IPW2"]
if (boot_ml && (run_lightgbm || run_oal)) {
  # redo the WHOLE PS procedure (incl. tuning) in every resample
  bt <- t(replicate(B_ml, {
    d <- ds[sample(n, n, replace = TRUE), ]
    c(lightgbm   = if (run_lightgbm) ipw2(lgb_ps(d)$ps, d[[trt]], d[[outcome]]) else NA,
      oal_pkg    = if (run_oal) ipw2(oal_pkg_ps(d)$ps, d[[trt]], d[[outcome]]) else NA,
      oal_manual = if (run_oal) ipw2(oal_manual_ps(d)$ps, d[[trt]], d[[outcome]]) else NA)
  }))
  bse <- apply(bt, 2, sd, na.rm = TRUE)
  ml_se[intersect(names(bse), names(ml_se))] <- bse[intersect(names(bse), names(ml_se))]
}

ps_compare <- data.frame(
  ps_model  = names(ps_list),
  IPW2_ACE  = sapply(ps_list, ipw2),
  boot_SE   = ml_se,
  mean_ASMD = sapply(ps_list, function(p) mean_asmd(X, A, ifelse(A == 1, 1 / p, 1 / (1 - p)))),
  max_ASMD  = sapply(ps_list, function(p) max(unlist(lapply(X, std.diff, A, ifelse(A == 1, 1 / p, 1 / (1 - p)))))),
  max_IPTW  = sapply(ps_list, function(p) max(ifelse(A == 1, 1 / p, 1 / (1 - p)))),
  row.names = NULL)
print(ps_compare, digits = 3)

############################################################################
# EXTENSIONS (Ch8 MSM, A3, A4). Each section runs only if its CONFIG is set.
############################################################################
ipw2_w <- function(w, a = A, y = Y)                      # normalized IPW with any weights
  sum(a * w * y) / sum(a * w) - sum((1 - a) * w * y) / sum((1 - a) * w)

## ---- 9. STABILIZED / TRUNCATED / TRIMMED WEIGHTS (Ch8, A4 Q3) ----------
# Stabilized: sw = P(A = a) / P(A = a | X). Same IPW2 estimate for a binary A
# (saturated MSM) but smaller weight variance; does NOT fix positivity problems.
SW   <- ifelse(A == 1, mean(A) / PS, (1 - mean(A)) / (1 - PS))
q    <- quantile(IPTW, c(0.01, 0.99))
trim <- PS >= 0.1 & PS <= 0.9                       # Crump-style trimming: changes the estimand
w_list <- list(IPTW = IPTW, stabilized = SW,
               capped = pmin(IPTW, trunc_cap),
               pct_1_99 = pmin(pmax(IPTW, q[1]), q[2]))
wt_sens <- data.frame(
  weights   = c(names(w_list), "trimmed PS [0.1, 0.9]"),
  n         = c(rep(n, length(w_list)), sum(trim)),
  IPW2_ACE  = c(sapply(w_list, ipw2_w), ipw2_w(IPTW[trim], A[trim], Y[trim])),
  max_w     = c(sapply(w_list, max), max(IPTW[trim])),
  mean_ASMD = c(sapply(w_list, function(w) mean_asmd(X, A, w)),
                mean_asmd(X[trim, , drop = FALSE], A[trim], IPTW[trim])),
  row.names = NULL)
print(wt_sens, digits = 3)
cat("Weights above cap", trunc_cap, ":", sum(IPTW > trunc_cap), "\n")

## ---- 10. BINARY OUTCOME: causal RD / RR / OR (Ch8 Part I, A2, A4 Q2) ----
# MSMs  P(Y^a=1) = psi0 + psi1 a     -> RD = psi1        (identity link)
#       log P(Y^a=1) = th0 + th1 a   -> RR = exp(th1)    (log link, quasipoisson)
#       logit P(Y^a=1) = b0 + b1 a   -> OR = exp(b1)     (logit link, quasibinomial)
if (!is.null(bin_outcome)) {
  db <- ds[!is.na(ds[[bin_outcome]]), ]
  out_bin <- reformulate(covars, response = bin_outcome)
  eff <- function(p1, p0) c(RD = p1 - p0, logRR = log(p1 / p0), logOR = qlogis(p1) - qlogis(p0))
  bin_fun <- function(d) {
    a  <- d[[trt]]; y <- d[[bin_outcome]]
    ps <- fitted(glm(ps_formula, data = d, family = binomial))
    w  <- ifelse(a == 1, 1 / ps, 1 / (1 - ps))
    # IPW: weighted risks (= saturated weighted MSM)
    ipw <- eff(weighted.mean(y[a == 1], w[a == 1]), weighted.mean(y[a == 0], w[a == 0]))
    # g-computation: logistic outcome model with A x X, average predicted risks
    fo <- glm(reformulate(c(trt, covars, paste0(trt, ":", covars)), response = bin_outcome),
              family = binomial, data = d)
    d1 <- d; d1[[trt]] <- 1; d0 <- d; d0[[trt]] <- 0
    gc <- eff(mean(predict(fo, d1, type = "response")), mean(predict(fo, d0, type = "response")))
    # DR (AIPW) with arm-specific logistic outcome models
    m1 <- predict(glm(out_bin, family = binomial, data = d[a == 1, ]), newdata = d, type = "response")
    m0 <- predict(glm(out_bin, family = binomial, data = d[a == 0, ]), newdata = d, type = "response")
    dr <- eff(mean((a * y - (a - ps) * m1) / ps), mean(((1 - a) * y + (a - ps) * m0) / (1 - ps)))
    # naive (crude 2x2)
    nv <- eff(mean(y[a == 1]), mean(y[a == 0]))
    c(Naive = nv, IPW = ipw, Gcomp = gc, DR = dr)
  }
  bin_est  <- bin_fun(db)
  bin_boot <- t(replicate(B, bin_fun(db[sample(nrow(db), replace = TRUE), ])))
  bin_se   <- apply(bin_boot, 2, sd)
  lo <- bin_est - 1.96 * bin_se; hi <- bin_est + 1.96 * bin_se
  is_log <- grepl("log", names(bin_est))                 # report RR / OR on the ratio scale
  bin_tab <- data.frame(
    method   = sub("\\..*", "", names(bin_est)),
    measure  = sub("log", "", sub(".*\\.", "", names(bin_est))),
    estimate = ifelse(is_log, exp(bin_est), bin_est),
    CI_low   = ifelse(is_log, exp(lo), lo),
    CI_high  = ifelse(is_log, exp(hi), hi), row.names = NULL)
  print(bin_tab, digits = 3)

  # The same IPW estimates as weighted MSMs (svyglm SEs treat weights as fixed)
  db$.w <- IPTW[!is.na(ds[[bin_outcome]])]
  des_b <- svydesign(ids = ~1, weights = ~.w, data = db)
  f_bin <- reformulate(trt, response = bin_outcome)
  print(rbind(
    RD    = coef(svyglm(f_bin, design = des_b))[trt],
    logRR = coef(svyglm(f_bin, design = des_b, family = quasipoisson))[trt],
    logOR = coef(svyglm(f_bin, design = des_b, family = quasibinomial))[trt]))
}

## ---- 11. CONTINUOUS TREATMENT: GPS-weighted MSM (Ch8 Part I, Example 2) -
# sw_i = f(A_i) / f(A_i | X_i), both approximated by normal densities.
if (!is.null(cont_trt)) {
  dc <- ds_full[complete.cases(ds_full[, c(cont_trt, outcome, cont_covars)]), ]
  gps_w <- function(d) {
    a   <- d[[cont_trt]]
    den <- lm(reformulate(cont_covars, response = cont_trt), data = d)
    dnorm(a, mean(a), sd(a)) / dnorm(a, fitted(den), summary(den)$sigma)
  }
  den_fit <- lm(reformulate(cont_covars, response = cont_trt), data = dc)
  par(mfrow = c(1, 2))
  qqnorm(resid(den_fit), main = "Residuals of A ~ X"); qqline(resid(den_fit))
  dc$.sw <- gps_w(dc)
  boxplot(dc$.sw, main = "Stabilized GPS weights")
  par(mfrow = c(1, 1))
  print(summary(dc$.sw))

  # balance: weighted Pearson correlation between A and each covariate (target |r| < 0.1)
  wcor <- function(x, a, w) cov.wt(cbind(x, a), wt = w, cor = TRUE)$cor[1, 2]
  Xc   <- model.matrix(reformulate(cont_covars), data = dc)[, -1, drop = FALSE]
  ac   <- dc[[cont_trt]]
  print(round(data.frame(
    raw      = apply(Xc, 2, wcor, a = ac, w = rep(1, nrow(dc))),
    weighted = apply(Xc, 2, wcor, a = ac, w = dc$.sw)), 3))

  des_c <- svydesign(ids = ~1, weights = ~.sw, data = dc)
  msm_lin  <- svyglm(reformulate(cont_trt, response = outcome), design = des_c)
  msm_quad <- svyglm(as.formula(paste(outcome, "~", cont_trt, "+ I(", cont_trt, "^2)")),
                     design = des_c)                   # more flexible dose-response
  print(summary(msm_lin)$coef); print(summary(msm_quad)$coef)
  # bootstrap SE of the slope, re-estimating the weights each time
  slope_boot <- replicate(B, {
    d <- dc[sample(nrow(dc), replace = TRUE), ]
    w <- gps_w(d)
    coef(lm(reformulate(cont_trt, response = outcome), data = d, weights = w))[cont_trt]
  })
  cat("MSM slope:", round(coef(msm_lin)[cont_trt], 3),
      " svyglm SE:", round(summary(msm_lin)$coef[cont_trt, 2], 3),
      " bootstrap SE:", round(sd(slope_boot), 3), "\n")
  # binary Y: svyglm(Y ~ A, design = des_c, family = quasibinomial) -> causal OR per unit of A
}

## ---- 12. MISSING COVARIATE: IPW for missingness (A3 Q2 d-e) -------------
# R = 1 if miss_var observed. Model P(R=1 | A, Y, other X); weight complete cases by 1/P(R=1).
# Valid under MAR given the variables in the missingness model.
if (!is.null(miss_var)) {
  others <- setdiff(covars, miss_var)
  dm <- ds_full[complete.cases(ds_full[, c(trt, outcome, others)]), ]
  dm$.R <- as.integer(!is.na(dm[[miss_var]]))
  cat("Proportion with", miss_var, "observed:", round(mean(dm$.R), 3), "\n")
  r_fit <- glm(reformulate(c(trt, outcome, others), response = ".R"),
               family = binomial, data = dm)
  print(summary(r_fit)$coef)              # significant predictors -> evidence against MCAR
  dm$.wobs <- 1 / fitted(r_fit)
  dcc <- dm[dm$.R == 1, ]
  a <- dcc[[trt]]; y <- dcc[[outcome]]
  ps_cc  <- fitted(glm(ps_formula, data = dcc, family = binomial))
  ps_ipm <- fitted(glm(ps_formula, data = dcc, family = quasibinomial, weights = .wobs))
  miss_tab <- c(
    complete_case = ipw2_w(ifelse(a == 1, 1 / ps_cc, 1 / (1 - ps_cc)), a, y),
    IPW_missing   = ipw2_w(dcc$.wobs * ifelse(a == 1, 1 / ps_ipm, 1 / (1 - ps_ipm)), a, y))
  print(round(miss_tab, 3))
}

## ---- 13. SURVEY WEIGHTS (NHANES; supplementary, not in the slides) ------
# Common practice (DuGoff et al. 2014): fit the PS with the survey weight, multiply the
# survey weight by the IPTW, analyse with the full design. SE treats weights as fixed.
# Caveat: for a subsample, build the design on the FULL file and use subset(design, ...).
if (!is.null(svy)) {
  ds$.svyw <- ds[[svy$weight]] / mean(ds[[svy$weight]])
  ps_svy   <- fitted(glm(ps_formula, data = ds, family = quasibinomial, weights = .svyw))
  ds$.wcomb <- ds$.svyw * ifelse(A == 1, 1 / ps_svy, 1 / (1 - ps_svy))
  des_s <- svydesign(ids = reformulate(svy$psu), strata = reformulate(svy$strata),
                     weights = ~.wcomb, nest = TRUE, data = ds)
  print(summary(svyglm(reformulate(trt, response = outcome), design = des_s))$coef)
  print(data.frame(term = bal_raw$term,
                   survey_only = balance_table(X, A, ds$.svyw)$ASMD,
                   survey_x_IPTW = balance_table(X, A, ds$.wcomb)$ASMD))
}

## ---- 14. SENSITIVITY TO UNMEASURED CONFOUNDING: E-value (supplementary) --
# E-value (VanderWeele & Ding 2017): minimum strength of association (RR scale) an
# unmeasured confounder needs with both A and Y to explain the estimate away.
# Continuous Y: approximate RR = exp(0.91 * d), d = ACE / SD(Y).
evalue <- function(rr) { rr <- ifelse(rr < 1, 1 / rr, rr); rr + sqrt(rr * (rr - 1)) }
d_std   <- ACE.2 / sd(Y)
d_lim   <- (abs(ACE.2) - 1.96 * ipw_sand_se) / sd(Y)     # CI limit closest to the null
E_point <- evalue(exp(0.91 * abs(d_std)))
E_ci    <- if (d_lim <= 0) 1 else evalue(exp(0.91 * d_lim))
cat("E-value (IPW2): point", round(E_point, 2), " CI limit", round(E_ci, 2), "\n")
# Binary Y: evalue(exp(bin_est["DR.logRR"])) and the same for the CI limit closest to 1.
