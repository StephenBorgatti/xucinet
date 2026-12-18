# MRQAP and LR-QAP.
#
# UCINET: Tools | Testing Hypotheses | Dyadic (QAP) | MR-QAP Linear Regression
# | Double Dekker Semi-Partialling MRQAP (uc_QaPDekkerRegression.pas, engine
# G1Tools/umrqapdekker.pas) and | Original (Y permutation) method
# (xmrqapna.pas, networkregressionNA); | LR-QAP Logistic Regression
# (uc_lrqap.pas, engine G1Tools/ulrqap.pas with ulogisticregressionnr).
# Repositories StephenBorgatti/ucinet at commit c7b4956 and
# StephenBorgatti/tools at commit 207958a.
#
# Double Dekker semi-partialling (the default, as in UCINET and the book):
#   1. the observed OLS regression of Y on the X's, over the off-diagonal cells
#      (one triangle when Y and every X are symmetric) where nothing is
#      missing; coefficients, standardized coefficients (population sd), HC0
#      robust standard errors and their t, R-square, adjusted R-square;
#   2. R-square's significance: QAP correlation of Y with the fitted values,
#      the proportion as large;
#   3. for each X_k: regress X_k on the other X's, keep the residual matrix,
#      permute its rows and columns together, regress Y on the other X's and
#      the permuted residuals, and compare the classical t of that term with
#      the observed classical t (the same as X_k's, by Frisch-Waugh-Lovell).
#   Missing values (#75, Steve 18 December 2026; the same rule as UCINET 6's
#   umrqapdekker from tools branch fix-mrqap-dsp): Y and each X have their own
#   missing cells. X_k is residualized over every cell where all X's are
#   observed, whether or not Y is, and the residual is missing wherever an X
#   is; only that mask moves with a permutation. A permutation keeps cell (i,j)
#   when Y and the other X's are observed there and the permuted residual is
#   too; a permutation with no more cells than coefficients, or a singular
#   design, is not counted. The R-square test permutes fitted values computed
#   wherever all X's are observed, and does not count a permutation with 2
#   pairs or fewer.
#   UCINET issue 31: with no missing data the unit's fast path divides the
#   coefficient by its variance (b / SE^2) instead of its standard error, so
#   its statistic is not t and its p-values differ from the path it takes when
#   data are missing. Here it is t on both. UCINET issue 32 (Y-permutation):
#   the unit decides symmetry from the X matrices only; here Y counts too.
#   Where cells are missing, the unit's Dekker path filled the permuted column
#   out of step with the other columns (fixed on the tools branch above); here
#   each permutation keeps the cells described above (ledger entry 41).
# Y permutation: Y's rows and columns are permuted together against the fixed
#   X's and the coefficients themselves are compared (xmrqapna); R-square's
#   significance is the proportion of permuted R-squares as large.
# Both methods return the same table; `method` changes only how its p-values
# are obtained. Defaults: 2000 permutations, 2-tailed, t-statistics tracked.
#
# LR-QAP: logistic regression of the dichotomized Y (> 0) on the X's by
# maximum likelihood (Newton-Raphson from zero, 20 iterations, steps <= 1e-4,
# as ulogisticregressionnr), each coefficient's Wald z (labelled T) compared
# with its permutation distribution. Double Dekker semi-partialling (default
# since UCINET 6.850, UCINET-ISSUES 47; xucinet #38): X_k's OLS residual on the
# other X's is permuted in X_k's place and the logistic model refitted, as for
# MRQAP; or Y permuted against the fixed X's. The model's significance is the
# proportion of Y-permuted log-likelihoods as large (pseudo R-squares with
# missing data) under either method. Permutations whose fit fails (no
# convergence, singular information: separation) are left out and counted.
# McFadden's pseudo R-square. Defaults: 1000 permutations, 2-tailed, data
# treated as non-symmetric (both triangles), as the dialog.

#' Multiple regression QAP
#'
#' UCINET: Tools | Testing Hypotheses | Dyadic (QAP) | MR-QAP Linear
#' Regression. Ordinary least squares regression of one network on others,
#' cell by cell, with p-values from QAP permutations, so that the dependence
#' among the dyads does not invalidate the test (book, 14.5.2).
#'
#' `method = "dsp"`, the default, is Dekker, Krackhardt and Snijders'
#' double semi-partialling: each predictor is residualized on the others, the
#' residuals are permuted, and the predictor's t-statistic is compared with its
#' permutation distribution. It is robust to collinearity and to network
#' autocorrelation. `method = "yperm"` permutes the dependent network instead
#' and compares the coefficients.
#'
#' The reported standard errors and t are robust (Huber-White), as UCINET
#' reports them; conventional standard errors play no part in the p-values.
#'
#' @section UCINET equivalent:
#' Tools | Testing Hypotheses | Dyadic (QAP) | MR-QAP Linear Regression |
#' Double Dekker Semi-Partialling MRQAP (`method = "dsp"`) or Original (Y
#' permutation) method (`"yperm"`). *Number of permutations* is `nperm`,
#' *P-values* is `tails`, the partition file is `partition`.
#'
#' @param formula `y ~ x1 + x2`, where the names are relations of `nets`.
#' @param nets The networks: a named list of matrices or networks, or a
#'   multi-relation network whose relations the formula names.
#' @param nperm Number of random permutations. UCINET's default is 2000.
#' @param method `"dsp"` (the default) or `"yperm"`.
#' @param seed Random seed.
#' @param tails 2 (the default) or 1.
#' @param partition Optional group of each node: nodes are then permuted only
#'   within their group (UCINET's partition file, Double Dekker only).
#' @return An object of class `c("xmrqap", "xucinet_output")`. `$summary`:
#'   R-square, adjusted R-square, the significance of R-square, the number of
#'   observations and permutations. `$matrices`: the coefficient table with
#'   unstandardized and standardized coefficients, robust SE, t, the p-value,
#'   the three proportions, the mean and sd of the permuted coefficients and
#'   the collinearity diagnostics.
#' @seealso [xqap()], [xlrqap()].
#' @examples
#' xmrqap(Advice ~ Friendship + ReportTo, hightech, nperm = 200, seed = 1)
#' @export
xmrqap <- function(formula, nets, nperm = 2000, method = c("dsp", "yperm"),
                   seed = NULL, tails = 2, partition = NULL) {
  method <- match.arg(method)
  tails <- check_tails(tails)
  d <- qap_design(formula, nets)
  n <- d$n
  if (!is.null(partition) && length(partition) != n) {
    stop("xmrqap(): the partition has ", length(partition), " values for ",
         n, " nodes.", call. = FALSE)
  }
  perms <- qap_perms(n, nperm, seed, partition)

  obs <- mrqap_observed(d)
  fitp <- NA_real_
  k <- length(d$xnames)
  pvals <- matrix(NA_real_, k + 1, 3); avg <- sdv <- rep(NA_real_, k + 1)
  sig <- rep(NA_real_, k + 1)

  if (method == "dsp") {
    # R-square: QAP correlation of Y with the fitted values, as large
    yhat <- dsp_yhat(d, obs)
    rq <- perm_test(function(p) qap_r(d$y, yhat[p, p], d$cells), n, nperm,
                    perms = perms)
    fitp <- rq$ge
    for (j in seq_len(k)) {
      r <- dsp_one(d, j, perms, tails)
      pvals[j, ] <- c(r$ge, r$le, r$ext); sig[j] <- r$sig
      avg[j] <- r$bmean; sdv[j] <- r$bsd
    }
  } else {
    yp <- mrqap_yperm(d, obs, perms, tails)
    pvals <- yp$pvals; sig <- yp$sig; avg <- yp$avg; sdv <- yp$sd
    fitp <- yp$fitp
  }

  tab <- cbind(`Un-Stdized` = obs$coef, `Stdized Coef` = obs$beta,
               `Robust SE` = obs$rse, `T-stat` = obs$rt, `P-value` = sig,
               `As Large` = pvals[, 1], `As Small` = pvals[, 2],
               `As Extreme` = pvals[, 3], `Perm Avg` = avg, `Perm SD` = sdv,
               `Collin R-Sqr` = c(obs$collin, NA),
               Tolerance = c(1 - obs$collin, NA),
               VIF = c(1 / (1 - obs$collin), NA))
  rownames(tab) <- c(d$xnames, "Intercept")

  new_xucinet_output(
    if (method == "dsp") "MRQAP Dekker semi-partialling" else
      "Multiple Regression QAP via Permutation Method",
    list(title = d$yname),
    summary = list(`R-Square` = obs$r2, `Adj R-Sqr` = obs$adjr2,
                   `P(R-Sqr)` = fitp, Obs = obs$nobs, Perms = nperm),
    matrices = list(`REGRESSION COEFFICIENTS` = tab),
    assumptions = c(
      if (d$sym) "Y and every X are symmetric: one triangle is used.",
      if (obs$nobs < length(d$cells)) sprintf(
        "%d cells with a missing value dropped.", length(d$cells) - obs$nobs),
      sprintf("%d permutations; p-values are %d-tailed%s.", nperm, tails,
              if (method == "dsp") ", from the t-statistics" else
                ", from the coefficients"),
      if (!is.null(partition)) "Permutations are within the groups of the partition."),
    fields = c("Dependent variable:" = d$yname,
               "Independent variables:" = paste(d$xnames, collapse = ", "),
               "Method:" = if (method == "dsp") "Double Dekker semi-partialling"
                           else "Y permutation",
               "Random seed:" = if (is.null(seed)) "(R session)" else format(seed)),
    summary_title = "MODEL FIT",
    subclass = "xmrqap", call = match.call())
}

#' Logistic regression QAP
#'
#' UCINET: Tools | Testing Hypotheses | Dyadic (QAP) | LR-QAP Logistic
#' Regression. Logistic regression of a binary network on others, cell by
#' cell, with p-values from QAP permutations (book, 14.5.2). The dependent
#' network is dichotomized (values above 0 are ties).
#'
#' `method = "dsp"`, the default, is Dekker, Krackhardt and Snijders' (2007)
#' double semi-partialling, as in [xmrqap()]: each predictor is regressed on
#' the others by ordinary least squares, the residual matrix is permuted (rows
#' and columns together) and put in the predictor's place, the logistic model
#' is refitted, and the predictor's z (b / SE, labelled T) is compared with its
#' permutation distribution. Since the residual differs from the predictor by
#' a linear combination of the other predictors, the observed coefficient,
#' standard error and z are those of the original model. `method = "yperm"`
#' permutes the dependent network against the fixed predictors instead.
#' Either way the model's significance comes from permuting the dependent
#' network (the test of the hypothesis that no predictor matters).
#'
#' The model is fitted by Newton-Raphson from zero, as UCINET fits it, and a
#' fit has failed when it has not converged in 20 iterations (every step at
#' most 1e-4) or its information matrix is singular. Complete or
#' quasi-complete separation shows up this way. Those permutations are not a
#' random subset (separation is likeliest where the predictor looks strong), so
#' each p-value is given as two bounds (xucinet #39): `Sig` leaves the failed
#' permutations out, (1 + count) / (1 + permutations that converged), and
#' `Sig.Upper` counts them as at least as extreme as the observed value,
#' (1 + count + failed) / (1 + `nperm`). The true p-value lies between the two.
#' Both columns are always in the object and are equal when nothing failed; the
#' report prints `Sig.Upper` (in the model fit and the coefficient table) only
#' when some permuted fit failed, and then adds a note after the table with the
#' number that failed, per test under `"dsp"`. The proportions `P(ge)`, `P(le)`
#' and `P(ext)` and the summaries of the permuted coefficients are over the fits
#' that converged. A model that fails on the observed data is an error.
#'
#' @section UCINET equivalent:
#' Tools | Testing Hypotheses | Dyadic (QAP) | LR-QAP Logistic Regression.
#' *Permutation method* is `method` (Double Dekker semi-partialling or
#' Y-permutation), *Number of permutations* is `nperm`, *P-values* is
#' `tails`, *Data are* symmetric is `symmetric = TRUE`.
#'
#' @inheritParams xmrqap
#' @param nperm Number of random permutations. UCINET's default is 1000.
#' @param method `"dsp"` (the default) or `"yperm"`.
#' @param symmetric Use only one triangle? `FALSE` by default, as the dialog.
#' @return An object of class `c("xlrqap", "xucinet_output")`. `$summary`:
#'   log-likelihood (`LL`), McFadden's pseudo R-square (`R-Sqr`), the
#'   significance of the model (`Sig`, failed fits left out, and `Sig.Upper`,
#'   failed fits counted as extreme), the number of observations (`Obs`) and
#'   permutations (`Perms`), and the number of permuted fits that failed in
#'   the model's test (`Failed`, the Y permutations). `$matrices`: the
#'   coefficient table, one row per term: the coefficients (`Coef`), odds
#'   ratios, z (`T`), the two p-values (`Sig`, `Sig.Upper`), the mean, minimum,
#'   maximum and sd of the permuted coefficients, the three proportions, and
#'   `Failed`, the number of that term's permuted fits that failed (its own
#'   permutations under `"dsp"`, the shared Y permutations under `"yperm"`;
#'   kept in the object, not printed). The intercept's test columns are
#'   missing. The method is the report's `Method:` field (`$fields`).
#' @references Dekker, D., Krackhardt, D. and Snijders, T. A. B. (2007).
#'   Sensitivity of MRQAP tests to collinearity and autocorrelation
#'   conditions. *Psychometrika* 72(4), 563-581.
#' @seealso [xmrqap()].
#' @examples
#' xlrqap(Advice ~ Friendship + ReportTo, hightech, nperm = 100, seed = 1)
#' @export
xlrqap <- function(formula, nets, nperm = 1000, method = c("dsp", "yperm"),
                   seed = NULL, tails = 2, symmetric = FALSE) {
  method <- match.arg(method)
  tails <- check_tails(tails)
  d <- qap_design(formula, nets, sym = isTRUE(symmetric))
  n <- d$n
  y01 <- (d$y > 0) * 1
  X <- cbind(Intercept = 1, d$xmat)
  k1 <- ncol(X)
  yobs <- y01[d$cells]
  if (length(unique(yobs[d$xok & !is.na(yobs)])) < 2) {
    stop("xlrqap(): the dependent variable is a constant.", call. = FALSE)
  }
  obs <- lr_fit(X, yobs, d$xok)
  if (obs$failed) {
    stop("xlrqap(): the logistic regression does not converge on these data ",
         "(complete or quasi-complete separation, or collinear predictors).",
         call. = FALSE)
  }
  perms <- qap_perms(n, nperm, seed, NULL)
  hasmiss <- obs$nobs < length(d$cells)

  # Y permutation: the model's significance under either method, and the
  # coefficients' under method = "yperm"
  stat <- function(p) {
    f <- lr_fit(X, y01[p, p][d$cells], d$xok)
    if (is.null(f) || f$failed) return(rep(NA_real_, 2 * k1 + 1))
    c(f$t, f$b, if (hasmiss) f$r2 else f$ll)
  }
  res <- perm_test(stat, n, nperm, tails = tails, perms = perms,
                   observed = c(obs$t, obs$b, if (hasmiss) obs$r2 else obs$ll))
  ti <- seq_len(k1); bi <- k1 + ti
  mfail <- nperm - res$n[2 * k1 + 1]
  sig <- res$sig[ti]; ge <- res$ge[ti]; le <- res$le[ti]; ext <- res$ext[ti]
  avg <- res$mean[bi]; mn <- res$min[bi]; mx <- res$max[bi]; sdv <- res$sd[bi]
  failed <- nperm - res$n[ti]

  if (method == "dsp" && nperm >= 1) {
    for (j in 2:k1) {
      r <- lr_dsp_one(d, X, yobs, j, obs, perms, tails)
      sig[j] <- r$t$sig; ge[j] <- r$t$ge; le[j] <- r$t$le; ext[j] <- r$t$ext
      avg[j] <- r$b$mean; mn[j] <- r$b$min; mx[j] <- r$b$max; sdv[j] <- r$b$sd
      failed[j] <- nperm - r$t$n
    }
  }

  blank <- function(v) { v[1] <- NA; v }
  tab <- cbind(Coef = obs$b, OddsRat = exp(obs$b), T = obs$t,
               Sig = blank(sig), Sig.Upper = blank(lr_upper(sig, failed, nperm)),
               Avg = blank(avg), Min = blank(mn),
               Max = blank(mx), SD = blank(sdv), `P(ge)` = blank(ge),
               `P(le)` = blank(le), `P(ext)` = blank(ext),
               Failed = blank(failed))
  rownames(tab) <- colnames(X)
  tname <- "LR Coefficients & Permutation Results (T-stats used in permutations)"
  anyfail <- mfail > 0 || any(tab[, "Failed"] > 0, na.rm = TRUE)
  mname <- if (method == "dsp") "Double Dekker semi-partialling" else "Y-permutation"
  summ <- list(LL = obs$ll, `R-Sqr` = obs$r2, Sig = res$ge[2 * k1 + 1],
               Sig.Upper = lr_upper(res$ge[2 * k1 + 1], mfail, nperm),
               Obs = obs$nobs, Perms = nperm, Failed = mfail)
  # the upper bounds are printed only when some permuted fit failed; Failed
  # per term is in the note
  showcols <- setdiff(colnames(tab), c("Failed", if (!anyfail) "Sig.Upper"))

  new_xucinet_output(
    "Logistic Regression QAP", list(title = d$yname),
    summary = summ,
    matrices = stats::setNames(list(tab), tname),
    assumptions = c(
      "Dependent variable dichotomized: values above 0 are ties.",
      "The r-squared shown is McFadden's pseudo r-squared.",
      if (hasmiss) "Your data have missing values; the model's significance compares pseudo r-squares.",
      sprintf("%d permutations by %s; p-values are %d-tailed, from the t-statistics%s.",
              nperm, mname, tails,
              if (method == "dsp") "; the model's significance by Y-permutation" else "")),
    fields = c("Dependent variable:" = d$yname,
               "Independent variables:" = paste(d$xnames, collapse = ", "),
               "Method:" = mname,
               "Data are:" = if (isTRUE(symmetric)) "Symmetric" else "Non-symmetric",
               "Random seed:" = if (is.null(seed)) "(R session)" else format(seed)),
    summary_title = "Overall fit of the logistic regression model",
    show_summary = if (anyfail) NULL else setdiff(names(summ), "Sig.Upper"),
    show_matrix_columns = stats::setNames(list(showcols), tname),
    epilogue = if (anyfail) lr_fail_note(method, nperm, mfail, failed[-1],
                                         colnames(X)[-1]),
    subclass = "xlrqap", call = match.call())
}

# The upper bound of a permutation p-value when `f` of the `nperm` draws gave
# no value (#39): p = (1 + count) / (1 + nperm - f) left them out, and
# (1 + count + f) / (1 + nperm) counts them as at least as extreme.
lr_upper <- function(p, f, nperm) (p * (1 + nperm - f) + f) / (1 + nperm)

# The note printed after the coefficient table when permuted fits failed.
lr_fail_note <- function(method, nperm, mfail, tfail, tnames) {
  if (method == "dsp") {
    ntest <- 1 + length(tfail)
    what <- sprintf("%d of the %d permuted fits did not converge (%d per test: the model %d, %s)",
                    mfail + sum(tfail), ntest * nperm, nperm, mfail,
                    paste(tnames, tfail, collapse = ", "))
  } else {
    what <- sprintf("%d of the %d permuted fits did not converge", mfail, nperm)
  }
  strwrap(paste0(what, ", usually because a predictor perfectly separates the 0s ",
    "from the 1s in that permutation. Sig leaves those permutations out; Sig.Upper ",
    "counts them as at least as extreme as the observed value. The true p-value lies ",
    "between the two. If they lead to different conclusions, the result depends on ",
    "the failed permutations and should be reported with both values."), width = 80)
}

# Logistic regression of yv (0/1) on X over the cells `ok` where yv is
# present, as ulogisticregressionnr fits it: Newton-Raphson from zero, at most
# 20 iterations, converged when every step is at most 1e-4 (singletolerance).
# `failed` when it has not converged or X'VX is singular; that is how complete
# and quasi-complete separation show. SE and z are taken at the final
# coefficients. NULL when yv is constant over the cells used.
lr_fit <- function(X, yv, ok) {
  use <- ok & !is.na(yv)
  Xu <- X[use, , drop = FALSE]
  yu <- yv[use]
  if (length(unique(yu)) < 2) return(NULL)
  b <- numeric(ncol(Xu))
  info <- function(b) {
    pr <- 1 / (1 + exp(-drop(Xu %*% b)))
    list(pr = pr, xvx = crossprod(Xu * (pr * (1 - pr)), Xu))
  }
  converged <- FALSE
  for (it in seq_len(20)) {
    s <- info(b)
    step <- tryCatch(solve(s$xvx, crossprod(Xu, yu - s$pr)),
                     error = function(e) NULL)
    if (is.null(step) || anyNA(step)) break
    b <- b + drop(step)
    if (all(abs(step) <= 1e-4)) { converged <- TRUE; break }
  }
  s <- info(b)
  v <- tryCatch(solve(s$xvx), error = function(e) NULL)
  failed <- !converged || is.null(v)
  se <- if (is.null(v)) rep(NA_real_, length(b)) else sqrt(pmax(diag(v), 0))
  pr <- s$pr
  ll <- sum(ifelse(yu > 0, log(pr), log(1 - pr)))
  p0 <- mean(yu)
  ll0 <- sum(ifelse(yu > 0, log(p0), log(1 - p0)))
  names(b) <- colnames(X)
  list(b = b, t = b / se, ll = ll, r2 = 1 - ll / ll0, nobs = sum(use),
       failed = failed)
}

# Double semi-partialling for column jx of X (not the intercept): the OLS
# residual of X_jx on the other columns over the cells the observed model
# used, permuted rows and columns together, in X_jx's place; the logistic
# refit's z and b for that term.
lr_dsp_one <- function(d, X, yobs, jx, obs, perms, tails) {
  n <- d$n
  use0 <- d$xok & !is.na(yobs)
  Z <- X[, -jx, drop = FALSE]
  rj <- stats::lm.fit(Z[use0, , drop = FALSE], X[use0, jx])$residuals
  R <- matrix(NA_real_, n, n); R[d$cells[use0]] <- rj
  if (d$sym) R[upper.tri(R)] <- t(R)[upper.tri(R)]
  draws <- vapply(perms, function(p) {
    xk <- R[p, p][d$cells]
    Xp <- X; Xp[, jx] <- xk
    f <- lr_fit(Xp, yobs, use0 & !is.na(xk))
    if (is.null(f) || f$failed) c(NA_real_, NA_real_) else c(f$t[[jx]], f$b[[jx]])
  }, numeric(2))
  list(t = perm_summary(obs$t[[jx]], draws[1, , drop = FALSE], tails),
       b = perm_summary(obs$b[[jx]], draws[2, , drop = FALSE], tails))
}

# ---- shared machinery -----------------------------------------------------------

# The dependent and independent matrices named in the formula, the cells used
# and the design matrix over them. `sym` NULL: one triangle when Y and every X
# are symmetric (the Dekker unit's rule).
qap_design <- function(formula, nets, sym = NULL) {
  if (inherits(nets, "xucinet")) {
    mats <- relation_list(nets)
  } else if (is.list(nets) && !is.null(names(nets))) {
    mats <- lapply(nets, function(z) as.matrix(xnet(z, quote(z))))
  } else {
    stop("nets must be a named list of networks or a multi-relation network.",
         call. = FALSE)
  }
  yname <- all.vars(formula[[2]])
  xnames <- attr(stats::terms(formula), "term.labels")
  need <- c(yname, xnames)
  # Formula terms name relations; a term that matches one only when case is
  # ignored takes the formula's spelling (match_relation).
  hit <- match_relation(need, names(mats))
  ok <- !is.na(hit)
  names(mats)[hit[ok]] <- need[ok]
  miss <- need[!ok]
  if (length(miss)) {
    stop("Not relations of nets: ", paste(miss, collapse = ", "), ".\n",
         "  Available: ", paste(names(mats), collapse = ", "), call. = FALSE)
  }
  y <- mats[[yname]]
  n <- nrow(y)
  if (n != ncol(y)) stop("QAP needs square matrices.", call. = FALSE)
  for (nm in xnames) {
    if (!identical(dim(mats[[nm]]), dim(y))) {
      stop("Matrix ", nm, " is not the same size as ", yname, ".", call. = FALSE)
    }
  }
  if (is.null(sym)) {
    sym <- isSymmetric(unname(y)) &&
      all(vapply(xnames, function(nm) isSymmetric(unname(mats[[nm]])), logical(1)))
  }
  cells <- qap_cells(n, sym)
  xmat <- vapply(xnames, function(nm) mats[[nm]][cells], numeric(length(cells)))
  xmat <- matrix(xmat, ncol = length(xnames), dimnames = list(NULL, xnames))
  list(y = y, mats = mats[xnames], xmat = xmat, xok = stats::complete.cases(xmat),
       cells = cells, n = n, sym = sym, yname = yname, xnames = xnames)
}

# The permutations, drawn once so every term of a model sees the same ones;
# within groups when a partition is given.
qap_perms <- function(n, nperm, seed, partition) {
  with_seed(seed, lapply(seq_len(nperm), function(i) {
    if (is.null(partition)) return(sample.int(n))
    p <- seq_len(n)
    for (g in unique(partition)) {
      idx <- which(partition == g)
      p[idx] <- if (length(idx) > 1) sample(idx) else idx
    }
    p
  }))
}

# The correlation of y and x over the cells where both are observed, and the
# number of those cells; NA (not counted) with 2 cells or fewer, or when one
# side does not vary (#75).
qap_r_pairs <- function(y, x, cells) {
  a <- y[cells]; b <- x[cells]
  ok <- !is.na(a) & !is.na(b)
  np <- sum(ok)
  r <- if (np <= 2) NA_real_ else suppressWarnings(stats::cor(a[ok], b[ok]))
  c(r, np)
}

qap_r <- function(y, x, cells) qap_r_pairs(y, x, cells)[1]

# The fitted values the R-square test permutes: wherever every X is observed,
# whether or not Y is, so only the X's missing cells move with a permutation
# (#75). One triangle is mirrored, or a permutation that maps a cell into the
# other triangle reads NA there and the test runs on a random subset of the
# dyads (UCINET-ISSUES 50).
dsp_yhat <- function(d, obs) {
  n <- d$n
  yhat <- matrix(NA_real_, n, n)
  X <- cbind(d$xmat[d$xok, , drop = FALSE], 1)
  yhat[d$cells[d$xok]] <- drop(X %*% obs$coef)
  if (d$sym) yhat[upper.tri(yhat)] <- t(yhat)[upper.tri(yhat)]
  yhat
}

# The observed regression of runobservedregression.
mrqap_observed <- function(d) {
  yv <- d$y[d$cells]
  use <- d$xok & !is.na(yv)
  X <- cbind(d$xmat[use, , drop = FALSE], Intercept = 1)
  yy <- yv[use]
  nobs <- length(yy)
  f <- stats::lm.fit(X, yy)
  b <- f$coefficients
  e <- f$residuals
  xtxi <- chol2inv(qr.R(f$qr))
  meat <- crossprod(X * e)
  rse <- sqrt(diag(xtxi %*% meat %*% xtxi))
  k <- ncol(d$xmat)
  r2 <- 1 - sum(e^2) / sum((yy - mean(yy))^2)
  sd_pop <- function(v) sqrt(mean((v - mean(v))^2))
  beta <- c(b[seq_len(k)] * apply(X[, seq_len(k), drop = FALSE], 2, sd_pop) / sd_pop(yy), NA)
  collin <- vapply(seq_len(k), function(j) {
    if (k == 1) return(0)
    Z <- cbind(X[, -c(j, k + 1), drop = FALSE], 1)
    ej <- stats::lm.fit(Z, X[, j])$residuals
    1 - sum(ej^2) / sum((X[, j] - mean(X[, j]))^2)
  }, numeric(1))
  list(coef = unname(b), beta = unname(beta), rse = unname(rse),
       rt = unname(b / rse), r2 = r2,
       adjr2 = 1 - (1 - r2) * (nobs - 1) / (nobs - k - 1), nobs = nobs,
       fitted = drop(X %*% b), use = use, collin = collin)
}

# Y permutation (xmrqapna): permute Y against the fixed X's and compare the
# coefficients, and R-square.
mrqap_yperm <- function(d, obs, perms, tails) {
  k <- ncol(d$xmat)
  X <- cbind(d$xmat, Intercept = 1)
  stat <- function(p) {
    yv <- d$y[p, p][d$cells]
    use <- d$xok & !is.na(yv)
    if (sum(use) <= ncol(X)) return(rep(NA_real_, ncol(X) + 1))
    f <- stats::.lm.fit(X[use, , drop = FALSE], yv[use])
    e <- f$residuals
    yy <- yv[use]
    c(f$coefficients, 1 - sum(e^2) / sum((yy - mean(yy))^2))
  }
  res <- perm_test(stat, d$n, length(perms), tails = tails, perms = perms,
                   observed = c(obs$coef, obs$r2))
  idx <- seq_len(k + 1)
  list(pvals = cbind(res$ge, res$le, res$ext)[idx, , drop = FALSE],
       sig = res$sig[idx], avg = res$mean[idx], sd = res$sd[idx],
       fitp = res$ge[k + 2])
}

# Double semi-partialling for predictor j: residualize, permute, compare t.
dsp_one <- function(d, j, perms, tails) {
  dr <- dsp_draws(d, j, perms)
  tt <- perm_summary(dr$obs[2], dr$draws[2, , drop = FALSE], tails)
  bb <- dr$draws[1, ]; bb <- bb[!is.na(bb)]
  list(ge = tt$ge, le = tt$le, ext = tt$ext, sig = tt$sig,
       bmean = mean(bb), bsd = if (length(bb) > 1) stats::sd(bb) else NA)
}

# Predictor j's coefficient, t and number of cells, observed and for each
# permutation (a 3 x nperm matrix; b and t NA for a permutation not counted).
# X_j is residualized on the other X's over every cell where all X's are
# observed, whether or not Y is, and the residual matrix is missing wherever an
# X is. A permutation moves only that mask: it keeps cell (i,j) when Y and the
# other X's are observed at (i,j) and the permuted residual is too. The error
# variance uses that permutation's cells; a permutation with no more cells
# than coefficients, or a singular design, gives no b or t, and a standard
# error of 1e-15 or less gives no t (as UCINET 6's umrqapdekker; #75).
dsp_draws <- function(d, j, perms) {
  n <- d$n
  yv <- d$y[d$cells]
  others <- d$xmat[, -j, drop = FALSE]
  Z <- cbind(others, 1)
  rj <- stats::lm.fit(Z[d$xok, , drop = FALSE], d$xmat[d$xok, j])$residuals
  R <- matrix(NA_real_, n, n); R[d$cells[d$xok]] <- rj
  if (d$sym) R[upper.tri(R)] <- t(R)[upper.tri(R)]
  fixed <- !is.na(yv)
  if (ncol(others)) fixed <- fixed & stats::complete.cases(others)
  one <- function(p) {
    xk <- R[p, p][d$cells]
    use <- fixed & !is.na(xk)
    nr <- sum(use)
    X <- cbind(xk[use], others[use, , drop = FALSE], 1)
    if (nr <= ncol(X)) return(c(NA_real_, NA_real_, nr))
    f <- stats::lm.fit(X, yv[use])
    if (f$rank < ncol(X)) return(c(NA_real_, NA_real_, nr))
    e <- f$residuals
    s2 <- sum(e^2) / (nr - ncol(X))
    v <- s2 * chol2inv(qr.R(f$qr))[1, 1]
    b <- unname(f$coefficients[1])
    se <- if (v > 0) sqrt(v) else 0
    c(b, if (se > 1e-15) b / se else NA_real_, nr)
  }
  list(obs = one(seq_len(n)),
       draws = matrix(vapply(perms, one, numeric(3)), nrow = 3))
}
