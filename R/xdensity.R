#' Density and average degree
#'
#' UCINET: Network | Whole Networks | Density | Density Overall. Phase 0 pilot
#' routine: the first function golden-tested against UCINET output, and the
#' template every later routine follows.
#'
#' @param net A network (any accepted form).
#' @param relation The relations to report, by name (in any case) or position.
#'   `NULL` (the default) reports every relation, one row each.
#' @param directed `NULL` (detect), `TRUE` or `FALSE`. Detection is reported as
#'   an assumption in the printed output.
#' @param weighted `NULL` (use values if the matrix is valued), `TRUE` or
#'   `FALSE` (dichotomize at > 0 first).
#' @param diagonal Logical; include the diagonal? UCINET's default is `FALSE`.
#' @return An object of class `c("xdensity", "xucinet_output")` with `$summary`
#'   a table of density, number of ties, standard deviation and average degree,
#'   one row per relation (named by the dataset for a single relation), so
#'   `xdensity(net)$summary$Density` is the density of each.
#'
#'   For 2-mode data average degree is reported twice, as
#'   `Avg Degree (rows)` and `Avg Degree (cols)`, because neither margin is
#'   "the" node set. UCINET reports the column figure alone; see the
#'   differences vignette.
#' @examples
#' m <- matrix(c(0,1,1, 1,0,0, 1,0,0), 3, 3)
#' xdensity(m)
#'
#' # a dataset name works too, as it does on UCINET's command line
#' xdensity("campnet")
#' xdensity(hightech)                         # every relation
#' xdensity(hightech, relation = "Friendship")
#' @export
xdensity <- function(net, relation = NULL, directed = NULL, weighted = NULL,
                     diagonal = FALSE) {
  net <- xnet(net, substitute(net), directed = directed)
  ids <- relation_ids(net, relation)
  assumptions <- character()
  if (is.null(directed)) {
    assumptions <- c(assumptions, sprintf("Data treated as %s (detected from symmetry).",
                                          if (isTRUE(net$directed)) "directed" else "undirected"))
  }
  # A 2-mode matrix has no diagonal to leave out: cell (i,i) is row-node i tied
  # to column-node i, two different things. UCINET counts every cell, and says
  # so in its own log ("Dataset DAVIS treated as 2-mode because it is not
  # square"). Excluding a pseudo-diagonal put our davis density at 0.324 against
  # UCINET's 0.353.
  twomode <- identical(net$mode, "2-mode")
  dichotomized <- character(0)
  one <- function(i) {
    m <- as.matrix(net, relation = i)
    valued <- any(m != 0 & m != 1, na.rm = TRUE)
    if (isFALSE(weighted) && valued) {
      m <- dichotomize_matrix(m)
      dichotomized <<- c(dichotomized, xrelations(net)[i])
    }
    cells <- if (diagonal || twomode) as.vector(m) else m[row(m) != col(m)]
    cells <- cells[!is.na(cells)]
    density <- mean(cells)
    ties <- sum(cells != 0)
    # UCINET divides the total by the number of COLUMNS, so davis reports 89/14
    # rather than 89/18. Every square network agrees either way, so only 2-mode
    # data tells the denominators apart.
    #
    # UCINET 6.849 changed this. It used to divide by the number of columns, so
    # davis reported 89/14; it now divides by the number of NODES, counting both
    # modes, so davis reports 89/32 = 2.781. A square network is unaffected either
    # way, since ties/n is what it always was.
    #
    # We follow the new figure, and add the two per-margin averages beside it,
    # because "attendances per woman" and "attendances per event" are the numbers
    # a reader of a 2-mode table actually wants and neither is recoverable from
    # 89/32 without knowing both margins. Ledger entry 2.
    total <- sum(cells)
    nodes <- if (twomode) nrow(m) + ncol(m) else ncol(m)
    avg_degree <- list("Avg Degree" = total / nodes)
    if (twomode) {
      avg_degree <- c(avg_degree,
                      list("Avg Degree (rows)" = total / nrow(m),
                           "Avg Degree (cols)" = total / ncol(m)))
    }
    # Column order is UCINET's own, from its Density report: Density, No. of Ties,
    # Std Dev, Avg Degree. Std Dev is the population form - uestimator.calc in
    # ustats.pas sets variance := mcssq/n, not mcssq/(n-1), and UCINET's report
    # for campnet prints 0.381 where stats::sd() would give 0.382.
    c(list("Density" = density,
           "No. of Ties" = ties,
           "Std Dev" = uci_stats(cells)[["Std Dev"]]),
      avg_degree)
  }
  summary <- rows_by_relation(net, ids, one)
  if (length(dichotomized)) {
    assumptions <- c(assumptions, if (xnrelations(net) == 1L) "Data dichotomized at > 0."
                     else paste0("Relation ", dichotomized, " dichotomized at > 0."))
  }
  new_xucinet_output("Density / Average Matrix Value", net, summary = summary,
                     assumptions = assumptions, subclass = "xdensity",
                     call = match.call())
}
