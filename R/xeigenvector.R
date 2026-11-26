#' Eigenvector centrality
#'
#' UCINET: Network | Centrality | Eigenvector Centrality. Importance defined
#' recursively: a node is central to the extent that its neighbours are.
#'
#' Ported from `runeigencent` in `Xdpmat.pas`. The data are symmetrized by
#' maximum first, as UCINET does, and it says so in the printed report.
#'
#' On a **connected** graph this is the principal eigenvector, scaled to unit
#' length and with its sign flipped positive; the principal eigenvalue is
#' reported beside it.
#'
#' On a **disconnected** graph UCINET switches method, and so do we. A principal
#' eigenvector is only defined up to a component, so running one on a
#' disconnected graph gives everything to a single component and zero to the
#' rest, which is arithmetic rather than a finding. UCINET falls back to the
#' Everett-Borgatti lambda-squared score, `lambda^2 * sum(v) * v(i)` computed
#' within each component, which puts the components on a common footing. The
#' switch happens when more than one component has more than one node, so
#' isolates alone do not trigger it.
#'
#' @param net A network (any accepted form).
#' @param relation Which relation of a multi-relation dataset, by name (in any case) or
#'   position. Defaults to the first.
#' @param mode For 2-mode data: `"both"` (the default; the rows, then the
#'   columns, with a `Mode` column), `"rows"` or `"cols"`. The scores are
#'   UCINET's 2-Mode Centrality, computed on the bipartite graph and normalized
#'   by the size of the opposite mode (Borgatti and Everett 1997); see
#'   [xcentrality()]. `$summary` then holds a row and a column
#'   centralization, both whatever `mode` is: the sum of differences from the
#'   mode's most central node over its largest possible value in a bipartite
#'   graph of the same size. UCINET reports none for 2-mode data (DIFFERENCES
#'   52). Ignored for 1-mode data.
#' @return An `xucinet_output`. `$nodes` has one `Eigenvector` column;
#'   `$summary` carries the eigenvector centralization as a percentage, as
#'   UCINET's dialog reports it, and the principal eigenvalue, or the component
#'   count when
#'   the lambda-squared method was used instead.
#' @examples
#' xeigenvector(campnet)
#' @export
xeigenvector <- function(net, relation = NULL, mode = c("both", "rows", "cols")) {
  mode <- match.arg(mode)
  net <- xnet(net, substitute(net))
  m <- as.matrix(net, relation = relation)
  if (is_twomode(net, m)) {
    return(twomode_single(net, m, mode, c(Eigenvector = "Eigenvector"),
                          "Eigenvector", "xeigenvector", match.call()))
  }
  assumptions <- character()
  if (xnrelations(net) > 1) {
    assumptions <- c(assumptions,
                     sprintf("Relation: %s (of %d).",
                             if (is.null(relation)) xrelations(net)[1] else relation,
                             xnrelations(net)))
  }
  if (!isSymmetric(unname(m))) {
    assumptions <- c(assumptions, "Data automatically symmetrized by maximum.")
  }
  s <- symmetrize_max(m)
  s[is.na(s)] <- 0
  a <- adjacency(s)

  comp <- components_of(a)
  nontrivial <- n_nontrivial(comp)

  if (nontrivial > 1) {
    v <- eb_lambda_squared(a)
    if (sum(v) < 0) v <- -v
    assumptions <- c(
      assumptions,
      sprintf("Network is disconnected (%d components, %d non-trivial).",
              length(unique(comp)), nontrivial),
      "Using Everett-Borgatti lambda-squared method.")
    summary <- list(Components = length(unique(comp)),
                    `Non-trivial components` = nontrivial)
  } else {
    # UCINET runs eigen() on the symmetrized VALUED matrix here, not on the
    # dichotomized one - only the component test uses the graph.
    e <- principal_eigen(s)
    v <- e$vector
    summary <- list(`Principal eigenvalue` = e$value)
  }

  # Eigenvector centralization, as the Eigenvector Centrality dialog reports it
  # (uc_EigenvectorCentrality.pas, getcentralization; ucinet c7b4956): the sum
  # of differences from the largest score, as a percentage of the most a
  # unit-length vector can have, which is a star's. Computed on the positive
  # vector before any output normalization, and the dialog's default
  # normalization is unit length anyway.
  n <- length(v)
  summary[["Eigenvector centralization (%)"]] <- if (n > 2) {
    100 * sum(max(v) - v) / ((n - 1) * (sqrt(0.5) - sqrt(1 / (2 * (n - 1)))))
  } else NA_real_

  nodes <- data.frame(Eigenvector = v, row.names = rownames(m),
                      check.names = FALSE)

  out <- new_xucinet_output(
    "Eigenvector centrality", net,
    nodes = nodes, summary = summary, assumptions = assumptions,
    nodes_title = paste0("Eigenvector centrality of ", net$title),
    stats_block = FALSE,
    subclass = "xeigenvector", call = match.call())
  out$primary <- r_name("Eigenvector")
  out
}
