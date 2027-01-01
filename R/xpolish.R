# Polishing a partition by label propagation.
#
# UCINET: Network | Communities/Subgroups | Polish (via Label Propagation),
# uc_PolishPartition.pas, and the command polishpart(), runpolishpart in
# Xdpmat.pas (repository StephenBorgatti/ucinet at commit 524f52d). Both call
# segregate() in G2Tools/uclustools.pas (repository StephenBorgatti/tools at
# commit 47ed98e), which polish_partition() below ports.
#
# Dialog defaults: 100 iterations at most; "Allow reduction in the number of
# groups" not checked.
#
# The visiting order is tivec.randomlypermute (G2Tools/utivec.pas) on Delphi's
# random numbers. UCINET through 6.856 has no seed and starts from the clock; later
# versions have one, and the same seed gives the same partition. Steve, 1 January 2027 (#81,
# #83): this replaces the step that ended Factions by moving nodes with one tie.
#
# UCINET issue 59 (through 6.856, not copied): the dialog reads a missing cell as a tie, the
# number of changes is wrong unless the groups are coded 1, 2, ..., and the
# dialog's Identity partition cannot be used.

#' Polish a partition
#'
#' UCINET: Network | Communities/Subgroups | Polish (via Label Propagation).
#' Starts from any partition of the nodes and moves each node that has more ties
#' to another group than to its own into that group, until no node moves.
#'
#' The nodes are visited in random order. A node moves to the group with which
#' it has the most ties, but only if that is more than it has with its own
#' group; if the counts are equal it stays. If several other groups tie for the
#' most, it joins the lowest-numbered, as in UCINET. Group numbers are arbitrary, so
#' the report names each node placed that way and the groups that tied. The rounds repeat until nothing moves, or
#' for `maxit` rounds.
#'
#' Ties are counted: their values are ignored, as are self-ties and missing ties.
#' For directed data a node's outgoing ties are the ones counted.
#'
#' @section A second criterion:
#' A partition can be judged by more than one criterion. Methods such as
#' [xfactions()] and [xlouvain()] optimize one measure over the whole network.
#' Polishing applies a second criterion afterward, node by node: each node should
#' have at least as many ties to its own group as to any other. (The exception is
#' the only member of a group, which stays when `collapse` is `FALSE`.)
#'
#' The two criteria can disagree, so modularity often falls. Which partition
#' to prefer depends on which criterion matters more for the research question. The
#' report gives the modularity before and after; [xmoca()] gives other measures of
#' both partitions. Large groups tend to gain nodes.
#'
#' Nodes are visited in random order, so another `seed` can give another result.
#'
#' @section UCINET equivalent:
#' Network | Communities/Subgroups | Polish (via Label Propagation), and the
#' command `polishpart()`. *Max iterations* is `maxit`, and *Allow reduction in
#' the number of groups* is `collapse`. The same seed gives the same partition in
#' UCINET, except that UCINET through version 6.856 has no seed, so its runs cannot be
#' repeated exactly.
#'
#' @param net A network (any accepted form). 1-mode.
#' @param partition The partition to start from:
#'   * a vector with one value per node; names, if present, are matched to the
#'     node labels;
#'   * the name of a node attribute, looked up first in `data` and then in `net`;
#'   * the result of a routine that finds one partition, such as [xfactions()],
#'     [xlouvain()] or [xgirvannewman()] (its highest-modularity partition). For a
#'     result with several, such as [xcommunities()], give one column:
#'     `partition = result$nodes$louvain`.
#'
#'   Nodes with a missing group are left out and stay missing.
#' @param relation Which relation of a multi-relation dataset, by name (in any
#'   case) or position. Defaults to the first.
#' @param collapse `FALSE` (the default) never moves the last member out of a
#'   group, so the number of groups stays the same. `TRUE` lets groups empty.
#' @param maxit The most rounds to run; default 100.
#' @param seed The random seed, a whole number. `NULL` picks one between 1 and
#'   1000, and the report says which.
#' @param data A data frame, a node-level result (its node table is used), or a
#'   list of them, in which to look `partition` up first when it is a name.
#' @return An object of class `c("xpolish", "xucinet_output")`. `$nodes` has
#'   `Start`, the group each node started in, and `Cluster`, the one it ended in;
#'   `$summary` the number of nodes moved, of iterations (rounds) and of clusters, and
#'   the modularity before and after. Groups are numbered 1, 2, ...; if yours had
#'   other codes, the report says which number is which.
#' @seealso [xfactions()], [xlabelpropagation()], which starts with every node in
#'   its own group; [xmoca()].
#' @examples
#' f <- xfactions(zachary, k = 4, seed = 1)
#' p <- xpolish(zachary, f, seed = 1)
#' p
#'
#' # other measures, before and after
#' xmoca(zachary, p)
#' @export
xpolish <- function(net, partition, relation = NULL, collapse = FALSE, maxit = 100,
                    seed = NULL, data = NULL) {
  net <- xnet(net, substitute(net))
  expr <- deparse1(substitute(partition))
  rel <- ego_relation(net, relation, "xpolish()")
  m <- rel$m
  labels <- rownames(m)
  if (!isTRUE(collapse) && !isFALSE(collapse)) {
    stop("xpolish(): collapse must be TRUE or FALSE.", call. = FALSE)
  }
  whole <- function(v) is.numeric(v) && length(v) == 1L && is.finite(v) && v == round(v)
  if (!whole(maxit) || maxit < 1) {
    stop("xpolish(): maxit must be a whole number, 1 or more.", call. = FALSE)
  }
  if (is.null(seed)) seed <- sample.int(1000, 1)
  if (!whole(seed)) stop("xpolish(): seed must be a whole number.", call. = FALSE)

  # A result that reports one partition has it in `Cluster`.
  if (inherits(partition, c(partition_results, "xgirvannewman"))) {
    found <- .subset2(partition, "nodes")
    at <- match("Cluster", node_headings(found))
    if (!is.na(at)) {
      partition <- stats::setNames(.subset2(found, at), rownames(found))
    }
  }
  parts <- partition_columns(partition, net, labels, data, expr, "xpolish()")
  if (length(parts) > 1L) {
    stop("xpolish() polishes one partition at a time, and this has ", length(parts), " (",
         paste(utils::head(names(parts), 6), collapse = ", "),
         if (length(parts) > 6) ", ...", ").\n",
         "  Give one column, e.g. partition = result$nodes$louvain.", call. = FALSE)
  }
  given <- parts[[1]]
  ok <- !is.na(given)
  codes <- sort(unique(given[ok]), method = "radix")
  start <- match(given, codes)
  ng <- length(codes)

  assumptions <- rel$note
  if (!identical(as.character(codes), as.character(seq_len(ng)))) {
    assumptions <- c(assumptions, paste0(
      "Groups numbered: ", paste(seq_len(ng), "=", codes, collapse = ", "), "."))
  }
  a <- m
  diag(a) <- 0
  if (any(!a %in% c(0, 1, NA))) {
    assumptions <- c(assumptions, "Values of ties ignored: any value above 0 is a tie.")
  }
  if (anyNA(a)) assumptions <- c(assumptions, "Missing ties are not counted.")
  a <- (!is.na(a) & a > 0) * 1
  if (!isSymmetric(unname(a))) {
    assumptions <- c(assumptions, "Directed data: each node's outgoing ties are counted.")
  }
  if (!all(ok)) {
    assumptions <- c(assumptions, sprintf("%d node%s with no group left out.",
                                          sum(!ok), if (sum(!ok) == 1) "" else "s"))
  }

  res <- polish_partition(unname(a[ok, ok, drop = FALSE]), start[ok], ng, collapse,
                          maxit, seed)
  if (!res$converged) {
    assumptions <- c(assumptions, paste0(
      "Stopped after ", res$iterations, " iteration", if (res$iterations == 1) "" else "s",
      " with nodes still moving."))
  }
  part <- start
  part[ok] <- res$part
  moved <- which(ok & part != start)

  nodes <- data.frame(Start = start, Cluster = part, row.names = labels,
                      check.names = FALSE)
  preamble <- if (length(moved)) {
    c("Nodes moved:", "",
      paste0("  ", format(labels[moved]), "  from ", start[moved], " to ", part[moved]))
  } else "No nodes moved."
  # Placed by the lower group number: the same lines go in the notes, which the
  # report does not print a second time.
  tied <- res$tied[lengths(res$tied) > 0]
  by_number <- paste0(
    labels[ok][lengths(res$tied) > 0], " had equally many ties to groups ",
    vapply(tied, function(g) paste(paste(g[-length(g)], collapse = ", "), "and",
                                   g[length(g)]), character(1)),
    ", and was put in the ", ifelse(lengths(tied) == 2L, "lower", "lowest"),
    "-numbered one.", recycle0 = TRUE)
  if (length(by_number)) {
    preamble <- c(preamble, "", by_number)
    assumptions <- c(assumptions, by_number)
  }

  new_xucinet_output(
    "Polish Partition Via Label Propagation", net,
    nodes = nodes,
    summary = list(`Nodes moved` = length(moved),
                   Iterations = res$iterations,
                   Clusters = length(unique(part[ok])),
                   `Modularity before` = community_modularity(m, start),
                   `Modularity after` = community_modularity(m, part)),
    assumptions = assumptions,
    fields = c("Allow reduction in classes:" = if (collapse) "YES" else "NO",
               "Maximum no. of iterations:" = format(maxit),
               "Random number seed:" = format(seed)),
    preamble = preamble,
    nodes_title = "Partition before and after",
    subclass = "xpolish", call = match.call())
}

# segregate(): `a` is a 0/1 matrix with an empty diagonal, `p` the groups 1..ng.
# The order is reshuffled every round from the order of the round before, as the
# Delphi does (randomlypermute works in place). `tied` has, for each node, the
# groups that tied for the most of its ties when it last moved, if more than one.
polish_partition <- function(a, p, ng, collapse, maxit, seed) {
  n <- length(p)
  rng <- delphi_rng(seed)
  alters <- lapply(seq_len(n), function(i) which(a[i, ] > 0))
  size <- tabulate(p, ng)
  nodes <- seq_len(n)
  tied <- vector("list", n)
  iterations <- 0
  changes <- 1
  while (iterations < maxit && changes > 0) {
    iterations <- iterations + 1
    changes <- 0
    for (i in seq_len(n)) {
      j <- i + delphi_random(rng, n - i + 1)
      nodes[c(i, j)] <- nodes[c(j, i)]
    }
    for (i in nodes) {
      own <- p[i]
      freq <- tabulate(p[alters[[i]]], ng)
      g <- which.max(freq)                     # the first of the largest
      if (freq[g] > freq[own] && (collapse || size[own] > 1)) {
        size[own] <- size[own] - 1
        size[g] <- size[g] + 1
        p[i] <- g
        best <- which(freq == freq[g])
        tied[i] <- list(if (length(best) > 1L) best)
        changes <- changes + 1
      }
    }
  }
  list(part = p, iterations = iterations, converged = changes == 0,
       tied = tied)
}
