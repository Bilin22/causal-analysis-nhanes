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

library(Matching)   # PS matching
library(survey)     # weighted regression (svyglm)
library(numDeriv)   # jacobian for the sandwich variance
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
ds <- ds[complete.cases(ds[, c(trt, outcome, covars)]), ]
for (v in factor_vars) ds[[v]] <- factor(ds[[v]])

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
# ML-based PS are compared through IPW2 + balance in Section 7.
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
  c(ipw_fun(d), DR = dr_fun(d))
}))
boot_se <- apply(boot, 2, sd)

## ---- 6. BALANCE DIAGNOSTICS -------------------------------------------
bal_raw <- balance_table(X, A, rep(1, n))
bal_ipw <- balance_table(X, A, IPTW)
idx     <- c(rr$index.treated, rr$index.control)
bal_mat <- balance_table(X[idx, , drop = FALSE], A[idx], rep(1, length(idx)))
bal <- data.frame(term = bal_raw$term, raw = bal_raw$ASMD,
                  IPW = bal_ipw$ASMD, matched = bal_mat$ASMD)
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
  method = c("Naive", "Matching", "Stratification (avg)", "IPW1 (HT)",
             "IPW2 (normalized)", "Doubly robust"),
  ACE = c(naive_est, match_est, strat_avg, ACE.1, ACE.2, DR.est),
  SE  = c(naive_se, match_se, NA, boot_se["IPW1"], ipw_sand_se, boot_se["DR"]),
  SE_type = c("OLS", "Abadie-Imbens", "-", "bootstrap", "sandwich (stacked EE)", "bootstrap")
)
results$CI_low  <- results$ACE - 1.96 * results$SE
results$CI_high <- results$ACE + 1.96 * results$SE
print(results, digits = 3)
cat("Stratum-specific effects:", round(strat_est, 3), "\n")
cat("IPW2 SEs -> svyglm:", round(ipw_svy_se, 3),
    " sandwich:", round(ipw_sand_se, 3),
    " bootstrap:", round(boot_se["IPW2"], 3), "\n")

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
