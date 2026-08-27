# ---------------------------------------------------------------------------
# Build the analysis panel from the raw Kaggle file.
#
#   Rscript R/01-build.R
#
# Run R/00-download.R first. The output lands in data/, which is gitignored:
# the competition licence does not allow the data to be redistributed, so
# everyone builds their own copy from the same source and the same code.
#
# Source: Home Credit Default Risk, credit_card_balance.csv (Kaggle).
# One row = one credit card account in one month.
#
#   SK_ID_PREV       account id
#   MONTHS_BALANCE   calendar month, counted back from the application date
#   cohort           the calendar month this account's limit was first raised
#                    (Inf = never raised). This is the variable the whole
#                    repository is about: accounts enter treatment at different
#                    times, and that is what breaks a naive two-way model.
#   k                months from this account's own increase (NA = never)
#   treated          1 if the limit was ever raised by more than 5%
#   post             1 for months after that increase
#   dpd30            1 if more than 30 days past due that month
#
# Unlike the fixed-effects repository, treated accounts are NOT trimmed to a
# window here. A staggered design needs the full history: which months an
# account is observed in, relative to every other cohort, is exactly what
# decides the comparisons an estimator ends up making.
# ---------------------------------------------------------------------------
suppressMessages({library(data.table); library(arrow)})

RAW <- "kaggle/raw/credit_card_balance.csv"
OUT <- "data/card_panel.csv.gz"
MIN_PRE <- 3L; MIN_POST <- 3L; MIN_CONTROL <- 8L

cc <- fread(RAW, select = c("SK_ID_PREV", "MONTHS_BALANCE",
                            "AMT_CREDIT_LIMIT_ACTUAL", "SK_DPD"))
setorder(cc, SK_ID_PREV, MONTHS_BALANCE)

cc[, limit_prev := shift(AMT_CREDIT_LIMIT_ACTUAL), by = SK_ID_PREV]
cc[, increase := !is.na(limit_prev) & limit_prev > 0 &
     AMT_CREDIT_LIMIT_ACTUAL > limit_prev * 1.05]

events <- cc[increase == TRUE, .(m_event = min(MONTHS_BALANCE)), by = SK_ID_PREV]
spans  <- cc[, .(n = .N, from_m = min(MONTHS_BALANCE), to_m = max(MONTHS_BALANCE)),
             by = SK_ID_PREV]
events <- merge(events, spans, by = "SK_ID_PREV")[
  m_event - from_m >= MIN_PRE & to_m - m_event >= MIN_POST]
controls <- spans[!SK_ID_PREV %in% cc[increase == TRUE]$SK_ID_PREV &
                    n >= MIN_CONTROL, .(SK_ID_PREV)]

d <- cc[SK_ID_PREV %in% c(events$SK_ID_PREV, controls$SK_ID_PREV)]
d <- merge(d, events[, .(SK_ID_PREV, m_event)], by = "SK_ID_PREV", all.x = TRUE)

d[, treated := as.integer(!is.na(m_event))]
d[, k       := MONTHS_BALANCE - m_event]
d[, post    := as.integer(!is.na(k) & k >= 1L)]
d[, dpd30   := as.integer(SK_DPD > 30)]
# fixest expects never-treated cohorts to sit outside the period range. A finite
# sentinel would make it generate a relative period for every calendar month
# those accounts appear in — see the chapter on memory.
d[, cohort  := fifelse(treated == 1L, as.numeric(m_event), Inf)]

dir.create("data", showWarnings = FALSE)
fwrite(d[, .(SK_ID_PREV, MONTHS_BALANCE, cohort, k, treated, post, dpd30)], OUT)
message(sprintf("%s rows | %s treated accounts in %s cohorts | %s never-treated -> %s",
                format(nrow(d), big.mark = " "),
                format(uniqueN(d[treated == 1]$SK_ID_PREV), big.mark = " "),
                uniqueN(d[treated == 1]$cohort),
                format(uniqueN(d[treated == 0]$SK_ID_PREV), big.mark = " "), OUT))
message("\nNext: quarto render")
