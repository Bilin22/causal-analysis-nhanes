## =============================================================================
## STAT931 final project — build one clean analytic dataset from NHANES 2021–23
## Pulls the needed files, keeps ~45 raw columns, recodes missing codes,
## and derives exposures / outcomes / confounders for ALL candidate questions
## (activity, sleep, caffeine, depression, liver, food security).
## Subset to the question-specific variables later; do NOT complete-case here.
## =============================================================================
library(nhanesA); library(dplyr); library(purrr); library(tidyr)

## translated = FALSE keeps numeric codes (7/9/77/99...), which we recode below.
## (The default translated = TRUE turns codes into text labels like "Refused".)
get <- function(f, vars) {
  nhanes(f, translated = FALSE) |>
    rename_with(toupper) |>
    select(any_of(c("SEQN", vars)))
}

raw <- list(
  get("DEMO_L",  c("RIDSTATR","RIAGENDR","RIDAGEYR","RIDRETH3","DMDEDUC2","DMDMARTZ",
                   "INDFMPIR","RIDEXPRG","WTINT2YR","WTMEC2YR","SDMVPSU","SDMVSTRA")),
  get("BMX_L",   c("BMXBMI","BMXWAIST")),
  get("SMQ_L",   c("SMQ020","SMQ040")),
  get("ALQ_L",   c("ALQ111","ALQ121","ALQ130")),
  get("MCQ_L",   c("MCQ160B","MCQ160C","MCQ160D","MCQ160E","MCQ160F","MCQ160P",
                   "MCQ220","MCQ160L","MCQ510D")),
  get("DIQ_L",   c("DIQ010")),
  get("BPQ_L",   c("BPQ020","BPQ150")),
  get("HIQ_L",   c("HIQ011")),
  get("FSQ_L",   c("FSDAD")),
  get("PAQ_L",   c("PAD790Q","PAD790U","PAD800","PAD810Q","PAD810U","PAD820","PAD680")),
  get("SLQ_L",   c("SLQ300","SLQ310","SLD012","SLQ320","SLQ330","SLD013")),
  get("DPQ_L",   sprintf("DPQ%03d", seq(10, 90, 10))),
  get("LUX_L",   c("LUAXSTAT","LUXCAPM","LUXSMED")),
  get("GHB_L",   c("LBXGH", "WTPH2YR")),      # WTPH2YR = phlebotomy weight (blood analytes)
  get("HSCRP_L", c("LBXHSCRP")),
  get("BPXO_L",  c(paste0("BPXOSY", 1:3), paste0("BPXODI", 1:3))),
  get("DR1TOT_L",c("DR1DRSTZ","DR1TCAFF","DR1TKCAL","WTDRD1","WTDR2D")),
  get("DR2TOT_L",c("DR2DRSTZ","DR2TCAFF","DR2TKCAL"))
) |> reduce(left_join, by = "SEQN")

## ---- 1. Missing codes -> NA (codes differ by variable, so be explicit) ---------
na_codes <- function(x, codes) replace(x, x %in% codes, NA)
yn <- function(x) case_when(x == 1 ~ 1L, x == 2 ~ 0L, TRUE ~ NA_integer_)   # 1/2 -> 1/0

d <- raw |>
  mutate(
    across(c(DMDEDUC2, SMQ020, SMQ040, ALQ111, DIQ010, BPQ020, BPQ150, HIQ011,
             starts_with("MCQ"), num_range("DPQ0", seq(10, 90, 10), width = 2)),
           ~ na_codes(.x, c(7, 9))),
    DMDMARTZ = na_codes(DMDMARTZ, c(77, 99)),
    ALQ121   = na_codes(ALQ121, c(77, 99)),          # NB: 7 and 9 are VALID here
    ALQ130   = na_codes(ALQ130, c(777, 999)),
    across(c(PAD790Q, PAD800, PAD810Q, PAD820, PAD680), ~ na_codes(.x, c(7777, 9999))),
    across(c(SLQ300, SLQ310, SLQ320, SLQ330), ~ na_if(na_if(as.character(.x), "77777"), "99999"))
  )

## ---- 2. Sample restrictions (apply to everyone) --------------------------------
d <- d |>
  filter(RIDAGEYR >= 20,                 # DMDEDUC2 & MCQ160L asked of 20+
         RIDSTATR == 2,                  # MEC-examined (has exam weight)
         is.na(RIDEXPRG) | RIDEXPRG != 1)  # not pregnant

## ---- 3. Derived variables ------------------------------------------------------
per_week <- function(q, u) case_when(u == "D" ~ q * 7, u == "W" ~ q,
                                     u == "M" ~ q / 4.345, u == "Y" ~ q / 52.18)
hhmm <- function(s) { p <- strsplit(s, ":"); sapply(p, \(z) if (length(z) == 2)
                        as.numeric(z[1]) + as.numeric(z[2]) / 60 else NA_real_) }
midsleep <- function(onset, dur) (onset + dur / 2) %% 24
circ_diff <- function(a, b) { x <- abs(a - b) %% 24; pmin(x, 24 - x) }
# ALQ121 frequency category -> drinking days per year
alq_days <- c(`0`=0, `1`=365, `2`=300, `3`=182, `4`=104, `5`=52,
              `6`=30, `7`=12, `8`=9, `9`=4.5, `10`=1.5)

d <- d |>
  mutate(
    ## --- covariates / confounders ---
    age      = RIDAGEYR,
    female   = as.integer(RIAGENDR == 2),
    race     = factor(RIDRETH3, levels = c(3,1,2,4,6,7),
                      labels = c("NH White","Mexican Am","Other Hisp","NH Black","NH Asian","Other")),
    educ     = factor(case_when(DMDEDUC2 %in% 1:2 ~ "<HS", DMDEDUC2 == 3 ~ "HS/GED",
                                DMDEDUC2 %in% 4:5 ~ "Some college+"),
                      levels = c("<HS","HS/GED","Some college+")),
    married  = as.integer(DMDMARTZ == 1),
    pir      = INDFMPIR,                                  # ~10-15% missing: impute or add NA indicator
    insured  = yn(HIQ011),
    food_insecure = as.integer(FSDAD %in% 2:4),           # marginal/low/very low vs full
    food_insecure = if_else(is.na(FSDAD), NA_integer_, food_insecure),
    bmi = BMXBMI, waist = BMXWAIST,                       # often MEDIATORS — see notes
    smoke    = factor(case_when(SMQ020 == 2 ~ "Never", SMQ040 == 3 ~ "Former",
                                SMQ040 %in% 1:2 ~ "Current"),
                      levels = c("Never","Former","Current")),
    drinks_wk = case_when(ALQ111 == 2 | ALQ121 == 0 ~ 0,
                          TRUE ~ alq_days[as.character(ALQ121)] * ALQ130 / 52),
    heavy_drink = as.integer(drinks_wk > if_else(female == 1, 7, 14)),
    sbp = rowMeans(across(BPXOSY1:BPXOSY3), na.rm = TRUE),
    dbp = rowMeans(across(BPXODI1:BPXODI3), na.rm = TRUE),
    across(c(sbp, dbp), ~ replace(.x, is.nan(.x), NA)),
    hba1c = LBXGH,
    diabetes = as.integer(DIQ010 == 1 | (!is.na(LBXGH) & LBXGH >= 6.5)),
    hypertension = as.integer(BPQ020 == 1 | BPQ150 == 1 | sbp >= 130 | dbp >= 80),
    cvd    = as.integer(if_any(c(MCQ160B, MCQ160C, MCQ160D, MCQ160E, MCQ160F), ~ .x == 1)),
    cancer = yn(MCQ220),
    copd   = yn(MCQ160P),
    viral_hep = as.integer(!is.na(MCQ510D)),               # checkbox item: any value = viral hepatitis ticked

    ## --- physical activity (leisure-time, min/week) ---
    mod_min = if_else(PAD790Q == 0, 0, per_week(PAD790Q, PAD790U) * PAD800),
    vig_min = if_else(PAD810Q == 0, 0, per_week(PAD810Q, PAD810U) * PAD820),
    mvpa_min = mod_min + 2 * vig_min,                     # vigorous counts double
    meets_pa = as.integer(mvpa_min >= 150),
    pa_cat   = cut(mvpa_min, c(-Inf, 0, 149.99, Inf),
                   labels = c("Inactive","Insufficient","Meets")),
    sedentary_hr = PAD680 / 60,

    ## --- sleep ---
    sleep_wd = SLD012, sleep_we = SLD013,
    sleep_avg = (5 * sleep_wd + 2 * sleep_we) / 7,
    short_sleep = as.integer(sleep_avg < 7),
    social_jetlag = circ_diff(midsleep(hhmm(SLQ320), sleep_we),
                              midsleep(hhmm(SLQ300), sleep_wd)),    # hours
    sjl_1h = as.integer(social_jetlag >= 1),

    ## --- caffeine (needs both recalls reliable; use WTDR2D as weight) ---
    diet_ok  = DR1DRSTZ == 1 & DR2DRSTZ == 1,
    caff_mg  = if_else(diet_ok, (DR1TCAFF + DR2TCAFF) / 2, NA_real_),
    kcal     = if_else(diet_ok, (DR1TKCAL + DR2TKCAL) / 2, NA_real_),
    caff_cat = cut(caff_mg, c(-Inf, 0, 200, Inf), labels = c("None","Low (<=200mg)","High (>200mg)")),

    ## --- depression ---
    phq9 = rowSums(across(num_range("DPQ0", seq(10, 90, 10), width = 2))),  # NA if any item NA
    phq8 = phq9 - DPQ030,                                   # drop sleep item (for sleep exposures)
    depressed = as.integer(phq8 >= 10),

    ## --- liver (valid exams only) ---
    liver_ok = LUAXSTAT == 1,
    cap = if_else(liver_ok, LUXCAPM, NA_real_),            # dB/m
    lsm = if_else(liver_ok, LUXSMED, NA_real_),            # kPa
    steatosis = as.integer(cap >= 274),                     # Eddowes 2019 cut-off (S1+)
    fibrosis  = as.integer(lsm >= 8),                       # >= F2 (common cut-off)
    log_crp = log(LBXHSCRP + 0.01)
  )


## ---- 3b. Coffee / tea / caffeine timing from the per-food files ---------------
## DR1IFF_L / DR2IFF_L have ONE ROW PER FOOD ITEM -> summarise to one row per person.
## Coffee is identified from the USDA food descriptions (DRXFCD_L).
fcd <- nhanes("DRXFCD_L", translated = FALSE) |> rename_with(toupper)
desc_col <- intersect(c("DRXFCLD", "DRXFCSD"), names(fcd))[1]
fcd <- fcd |>
  transmute(food_code = DRXFDCD, desc = tolower(.data[[desc_col]])) |>
  mutate(is_coffee = grepl("^coffee", desc) & !grepl("creamer|cake|ice cream|candy", desc),
         is_decaf  = is_coffee & grepl("decaf", desc),
         is_tea    = grepl("^tea", desc))

clock_hr <- function(t) if (is.numeric(t)) t / 3600 else       # SAS time = seconds
  sapply(strsplit(as.character(t), ":"), \(z) as.numeric(z[1]) + as.numeric(z[2]) / 60)

iff_day <- function(f, day) {
  pre <- paste0("DR", day)
  nhanes(f, translated = FALSE) |> rename_with(toupper) |>
    transmute(SEQN, food_code = .data[[paste0(pre, "IFDCD")]],
              grams = .data[[paste0(pre, "IGRMS")]],
              caff  = .data[[paste0(pre, "ICAFF")]],
              hr    = clock_hr(.data[[paste0(pre, "_020")]])) |>
    left_join(fcd, by = "food_code") |>
    group_by(SEQN) |>
    summarise(coffee_g = sum(grams[is_coffee & !is_decaf], na.rm = TRUE),
              decaf_g  = sum(grams[is_decaf], na.rm = TRUE),
              tea_g    = sum(grams[is_tea], na.rm = TRUE),
              caff_pm  = sum(caff[hr >= 14], na.rm = TRUE),       # caffeine after 2 pm
              .groups = "drop")
}
bev <- full_join(iff_day("DR1IFF_L", 1), iff_day("DR2IFF_L", 2),
                 by = "SEQN", suffix = c("_1", "_2")) |>
  mutate(coffee_cups = (coffee_g_1 + coffee_g_2) / 2 / 240,       # 8 fl oz cup ~ 240 g
         decaf_cups  = (decaf_g_1  + decaf_g_2)  / 2 / 240,       # negative-control exposure
         tea_cups    = (tea_g_1    + tea_g_2)    / 2 / 240,
         caff_pm_mg  = (caff_pm_1  + caff_pm_2)  / 2) |>
  select(SEQN, coffee_cups, decaf_cups, tea_cups, caff_pm_mg)

d <- d |>
  left_join(bev, by = "SEQN") |>
  mutate(across(c(coffee_cups, decaf_cups, tea_cups, caff_pm_mg),
                ~ if_else(diet_ok, coalesce(.x, 0), NA_real_)),  # reliable recalls only
         coffee_cat = cut(coffee_cups, c(-Inf, 1e-9, 2, Inf), right = FALSE,
                          labels = c("None", "<2 cups", ">=2 cups")),
         late_caff  = as.integer(caff_pm_mg >= 100))              # >= ~1 cup after 2 pm

## ---- 4. Keep only the clean columns -------------------------------------------
analytic <- d |>
  select(SEQN, SDMVPSU, SDMVSTRA, WTMEC2YR, WTPH2YR, WTDR2D,
         age, female, race, educ, married, pir, insured, food_insecure,
         bmi, waist, smoke, drinks_wk, heavy_drink,
         sbp, dbp, hba1c, diabetes, hypertension, cvd, cancer, copd, viral_hep,
         mvpa_min, meets_pa, pa_cat, sedentary_hr,
         sleep_avg, short_sleep, social_jetlag, sjl_1h,
         caff_mg, caff_cat, kcal,
         coffee_cups, coffee_cat, decaf_cups, tea_cups, caff_pm_mg, late_caff,
         phq8, phq9, depressed,
         cap, lsm, steatosis, fibrosis, log_crp)

saveRDS(analytic, here::here("data", "nhanes_2021_23_analytic.rds"))

## Quick check: missingness of every column
print(sort(round(colMeans(is.na(analytic)) * 100, 1), decreasing = TRUE))
