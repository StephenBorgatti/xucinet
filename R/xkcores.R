# K-cores.
#
# UCINET: Network | Regions | K-Core (menu item KCore1, procedure kcores in
# Xkcore.pas, dialog KCoreDlg.pas; repository StephenBorgatti/ucinet, working
# copy of 5 Dec 2026). The coreness of each node is the Batagelj-Zaversnik
# peeling of G1Tools/ukcores.pas (procedure cores; repository
# StephenBorgatti/tools), already ported as kcore_numbers() in R/xcohesion.R.
#
# What the menu routine does with its input (Xkcore.pas, procedure kcores):
#
#   binarize    every off-diagonal value that is not 0 or 1 is set to 1 if it
#               is positive and to 0 otherwise, with the warning "Matrix
#               dichotomized by setting all values larger than 1 to 1";
#   symmetrize  Xij and Xji are both set to max(Xij, Xji), with the warning
#               "Matrix symmetrized by setting Xij and Xji to Max(Xij,Xji)";
#   diagonal    ignored (degrees count i <> j only).
#
# So a directed network is treated as its underlying graph, and a valued one as
# "any positive value is a tie". getkcores then deletes, for k = 1, 2, ..., every
# node with fewer than k ties to the nodes still present, repeating until none
# is left, and gives a node deleted at step k the coreness k - 1. That is the
# same number the peeling gives, which is why kcore_numbers() is reused.
#
# The command-line kcore() (runkcorelev in Xdpmat.pas) differs for directed
# data: it calls outkcores, the out-degree cores, when the matrix is not
# symmetric. xkcores() follows the menu. For symmetric data the two agree.
#
# The menu routine also saves a partition-by-actor matrix: the weak components
# of what is left after each step at which the number of components rises. The
# summary table here reports the same thing as a count per k (Components), with
# the number of nodes and ties of each k-core beside it.

#' K-cores
#'
#' UCINET: Network | Regions | K-Core. The k-core of a network is the largest
#' subgraph in which every node has at least k ties to other members. A node's
#' coreness is the largest k for which it is in the k-core. Removing the 1-core
#' removes the isolates; removing successive cores strips a large network down
#' to its most cohesive part (7.5.1).
#'
#' As in UCINET, the network is dichotomized (any positive value is a tie),
#' symmetrized by the maximum (a tie in either direction is a tie), and the
#' diagonal is ignored. Dichotomize a valued network first, with
#' [xdichotomize()], to use a cutoff other than zero.
#'
#' @param net A network (any accepted form), 1-mode.
#' @param relation Which relation of a multi-relation dataset, by name (in any
#'   case) or position. Defaults to the first.
#' @return An object of class `c("xkcores", "xucinet_output")`. `$nodes` holds
#'   each node's coreness, in the original node order; `$summary` the largest
#'   k; `$matrices$Cores` one row per k from 1 to the largest, with the number
#'   of nodes, ties and (weak) components of the k-core.
#' @seealso [xcomponents()], [xcohesion()] (whose `K-core index` is the
#'   largest k), [xplot()] (`keep =` draws a k-core).
#' @examples
#' kc <- xkcores(xdichotomize(pv504, cutoff = 3))
#' kc
#' # Draw the nodes with coreness 7 or more
#' xplot(xdichotomize(pv504, cutoff = 3), keep = kc$nodes$coreness >= 7,
#'       label = FALSE, nodecolor = kc$nodes$coreness)
#' @export
xkcores <- function(net, relation = NULL) {
  net <- xnet(net, substitute(net))
  if (identical(net$mode, "2-mode")) {
    stop("xkcores() needs 1-mode data, as UCINET's K-Core does.", call. = FALSE)
  }
  m <- pick_relation(net, relation)
  labs <- rownames(m)
  if (is.null(labs)) labs <- as.character(seq_len(nrow(m)))

  assumptions <- character(0)
  if (xnrelations(net) > 1) {
    assumptions <- sprintf("Relation: %s (of %d).", relation_label(net, relation),
                           xnrelations(net))
  }
  off <- m
  diag(off) <- 0
  if (any(!is.na(off) & off != 0 & off != 1)) {
    assumptions <- c(assumptions,
                     "Matrix dichotomized by setting all values larger than 1 to 1.")
  }
  a <- binary_offdiag(m)
  if (!isSymmetric(unname(a))) {
    assumptions <- c(assumptions,
                     "Matrix symmetrized by setting Xij and Xji to Max(Xij,Xji).")
    a <- symmetrize_max(a)
  }

  core <- kcore_numbers(a)
  kmax <- max(c(0L, core))
  cores <- matrix(0, max(kmax, 0), 3,
                  dimnames = list(seq_len(kmax), c("Nodes", "Ties", "Components")))
  for (k in seq_len(kmax)) {
    v <- which(core >= k)
    s <- a[v, v, drop = FALSE]
    cores[k, ] <- c(length(v), sum(s) / 2, max(components_of(s)))
  }

  new_xucinet_output(
    "K-Cores", net,
    nodes = data.frame(Node = labs, Coreness = as.integer(core),
                       stringsAsFactors = FALSE),
    summary = list("Largest k" = kmax),
    matrices = list(Cores = cores),
    assumptions = assumptions, subclass = "xkcores",
    nodes_title = "Coreness values for each node",
    summary_title = "K-cores")
}
