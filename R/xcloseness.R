#' Closeness centrality
#'
#' UCINET: Network | Centrality | Closeness. How near a node is to all the
#' others.
#'
#' UCINET's dialog has no method selector: it reports **three** measures at once,
#' each with its own options, and prints which options it used. This function
#' does the same, and its defaults are UCINET's defaults, confirmed from the
#' golden run rather than chosen here:
#'
#' \describe{
#'   \item{`FreeClo`}{Freeman closeness. Unreachable pairs are set to the
#'     maximum observed distance plus one, then the score is `(n - 1) / sum(d)`.}
#'   \item{`ValClo`}{Valente-Foreman reverse distance. `diameter + 1 - d`, zero
#'     where unreachable, averaged over `n - 1`, then divided by the diameter.}
#'   \item{`RecipClo`}{Reciprocal distance. `1/d`, zero where unreachable,
#'     averaged over `n - 1`.}
#' }
#'
#' Directed data gives six columns, an out and an in version of each, and
#' UCINET's naming is not quite parallel: the Freeman pair are `OutClose` and
#' `InClose`, not `OutFreeClo`.
#'
#' `undefined` covers the case SPEC D7 flags as a danger zone. The four values
#' are UCINET's four, in its own words: `"max1"` is *max observed distance plus
#' 1*, `"n"` is *N (number of nodes)*, `"zero"` is *ignore unreachables* and
#' computes closeness within components, `"avg"` substitutes the mean observed
#' distance. They apply to the Freeman measure; the other two have their own
#' fixed conventions, as UCINET's dialog does.
#'
#' @param net A network (any accepted form).
#' @param relation Which relation of a multi-relation dataset, by name (in any case) or
#'   position. Defaults to the first.
#' @param directed `NULL` (detect from symmetry), `TRUE` or `FALSE`.
#' @param undefined What to do with unreachable pairs: `"max1"` (default),
#'   `"n"`, `"zero"` or `"avg"`.
#' @param mode For 2-mode data: `"both"` (the default; the rows, then the
#'   columns, with a `Mode` column), `"rows"` or `"cols"`. The scores are
#'   UCINET's 2-Mode Centrality, computed on the bipartite graph and normalized
#'   by the size of the opposite mode (Borgatti and Everett 1997); see
#'   [xcentrality()]. `$summary` then holds a row and a column
#'   centralization, both whatever `mode` is: the sum of differences from the
#'   mode's most central node over its largest possible value in a bipartite
#'   graph of the same size. UCINET reports none for 2-mode data (DIFFERENCES
#'   52). Ignored for 1-mode data.
#' @return An `xucinet_output` whose `$nodes` holds the three measures, or six
#'   for directed data, and whose `$summary` holds the closeness centralization
#'   as a percentage (in- and out- for directed data). UCINET's current Closeness
#'   dialog does not print one; the figure is the one its legacy Closeness
#'   routine printed, from Freeman closeness, and is missing when the network is
#'   not connected.
#' @examples
#' xcloseness(campnet)
#' @export
xcloseness <- function(net, relation = NULL, directed = NULL,
                       undefined = c("max1", "n", "zero", "avg"),
                       mode = c("both", "rows", "cols")) {
  undefined <- match.arg(undefined)
  mode <- match.arg(mode)
  net <- xnet(net, substitute(net), directed = directed)
  m <- as.matrix(net, relation = relation)
  if (is_twomode(net, m)) {
    return(twomode_single(net, m, mode, c(Closeness = "Closeness"),
                          "Closeness", "xcloseness", match.call()))
  }
  assumptions <- character()
  if (xnrelations(net) > 1) {
    assumptions <- c(assumptions,
                     sprintf("Relation: %s (of %d).",
                             relation_label(net, relation),
                             xnrelations(net)))
  }
  a <- adjacency(m)
  sym <- if (is.null(directed)) isSymmetric(unname(a)) else !directed
  if (!is.null(directed) && !directed) a <- adjacency(symmetrize_max(a))

  n <- nrow(a)
  d <- geodesics(a)
  maxobs <- suppressWarnings(max(d, na.rm = TRUE))
  if (!is.finite(maxobs)) maxobs <- 0
  diameter <- maxobs

  substitute_for <- switch(undefined,
                           max1 = maxobs + 1,
                           n    = n,
                           zero = 0,
                           avg  = { obs <- d[!is.na(d) & d > 0]
                                    if (length(obs)) mean(obs) else 0 })

  # Freeman: substitute, sum, divide N-1 by the total.
  freeman <- function(dm) {
    dd <- dm; dd[is.na(dd)] <- substitute_for
    tot <- rowSums(dd)
    ifelse(tot > 0, (n - 1) / tot, NA_real_)
  }
  # Valente-Foreman: reverse distance, zero where unreachable, averaged, then
  # divided by the diameter.
  valente <- function(dm) {
    rd <- diameter + 1 - dm
    rd[is.na(rd)] <- 0
    diag(rd) <- 0
    if (diameter > 0) (rowSums(rd) / (n - 1)) / diameter else rep(NA_real_, n)
  }
  # Reciprocal distance: 1/d, zero where unreachable, averaged over n - 1.
  reciprocal <- function(dm) {
    rr <- 1 / dm
    rr[!is.finite(rr)] <- 0
    rowSums(rr) / (n - 1)
  }

  labels <- rownames(m)
  if (sym) {
    nodes <- data.frame(FreeClo = freeman(d), ValClo = valente(d),
                        RecipClo = reciprocal(d),
                        row.names = labels, check.names = FALSE)
  } else {
    # "Out" reads along the rows, "In" along the columns.
    td <- t(d)
    nodes <- data.frame(OutClose = freeman(d),    InClose = freeman(td),
                        OutValClo = valente(d),   InValClo = valente(td),
                        OutRecipClo = reciprocal(d),
                        InRecipClo = reciprocal(td),
                        row.names = labels, check.names = FALSE)
  }

  assumptions <- c(
    assumptions,
    sprintf("(Freeman) Set undefined distances to: %s",
            switch(undefined,
                   max1 = "Max observed distance plus 1",
                   n    = "N (number of nodes)",
                   zero = "Missing (ignore unreachables)",
                   avg  = "Mean observed distance")),
    "(Freeman) Output options: Divide totals into N-1 (Freeman normalization)",
    "(Valente-Foreman) Handle undefined distances: Set reverse distance to zero",
    "(Valente-Foreman) Output options: Divide averages by diameter",
    "(Reciprocal) Handle undefined distances: Set reciprocal distance to zero",
    "(Reciprocal) Output options: Averages")

  # Closeness centralization, from UCINET's legacy Closeness routine
  # (xcloseness.pas, runFreemanCloseness; ucinet c7b4956), since the current
  # Closeness dialog prints none (Steve, 23 Sep 2026; ledger entry 31). With
  # c_i = 100 (n - 1) / farness_i it is
  #   (2n - 3) * sum(max c - c_i) / (n^2 - 3n + 2)          a percentage,
  # the in- and out-versions for directed data, and it is computed only for a
  # connected network ("Network centralization not computed for unconnected
  # graphs"). The CLI's centralization() divides the same sum by a star's,
  # which is the same number as a proportion.
  connected <- !anyNA(d[row(d) != col(d)])
  cz <- function(p) {
    c100 <- 100 * p
    if (!connected || n < 3) return(NA_real_)
    (2 * n - 3) * sum(max(c100) - c100) / (n^2 - 3 * n + 2)
  }
  summary <- if (sym) {
    list(`Network Centralization (%)` = cz(nodes$FreeClo))
  } else {
    list(`Network in-Centralization (%)` = cz(nodes$InClose),
         `Network out-Centralization (%)` = cz(nodes$OutClose))
  }
  if (!connected) {
    assumptions <- c(assumptions,
                     "Network centralization not computed for unconnected graphs.")
  }

  out <- new_xucinet_output(
    "Closeness centrality measures", net,
    nodes = nodes, summary = summary, assumptions = assumptions,
    nodes_title = NULL,
    stats_block = FALSE,          # uc_ClosenessMeasures.pas prints none
    subclass = "xcloseness", call = match.call())
  out$primary <- r_name(if (sym) "FreeClo" else "OutClose")
  out
}
