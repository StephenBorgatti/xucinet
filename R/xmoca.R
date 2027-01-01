# Measures of cluster adequacy for any partition.
#
# UCINET: Tools | Cluster Analysis | Measures of Clustering Adequacy (MOCA),
# which opens uc_mocadlg.pas (TMocaDlg.runmoca; repository
# StephenBorgatti/ucinet at commit 524f52d). The version Johnson's clustering
# prints is calcmoca in G1Tools/umoca.pas (repository StephenBorgatti/tools at
# commit 47ed98e). (uc_moca.pas is an unfinished form no menu opens.)
#
# Dialog defaults: "Ignore diagonal values" checked; "Do not symmetrize". It
# reads the first matrix of the network dataset and every column of the
# partitions dataset, and prints one row per partition.
#
# The measures are Steve's choice (1 Jan 2027, asnr2e docs/prompts/xmoca.md;
# #79), not the dialog's: Corr and Modularity (its Corr and Q) and the number of
# clusters are UCINET's; Match, Within and Silhouette are added; Q-prime, E-I,
# S, Kappa and Yules are left out. The formulas are in R/partition-quality.R,
# shared with xhclust(), xhomophily() and xfactions().
#
# UCINET issue 58: the dialog's Q squares the row sums, which is Newman's Q only
# on symmetric data, and counts the diagonal even when told to ignore it.

#' Measures of the quality of a partition
#'
#' UCINET: Tools | Cluster Analysis | Measures of Clustering Adequacy (MOCA).
#' Scores one or more partitions of the nodes, however they were obtained, on
#' several measures of quality, so that they can be compared. Book section 11.4.
#'
#' * `Clusters`: the number of groups.
#' * `Match`: the proportion of pairs that match the ideal network, in which
#'   everyone is tied within groups and no one between them. Binary data only;
#'   missing for valued data and for dissimilarities.
#' * `Corr`: the correlation, over pairs, between the proximities and being in
#'   the same group, signed so that higher is better for similarities and for
#'   dissimilarities.
#' * `Within`: the proportion of ties (or of tie strength) that falls within
#'   groups. This is `h` in [xhomophily()]. Missing for dissimilarities.
#' * `Modularity`: Newman's Q (Newman and Girvan, 2004): `Within`, less what it
#'   would be if ties fell at random given each node's number of ties. For
#'   dissimilarities it is computed on `1 / (1 + d)`.
#' * `Silhouette`: the average silhouette width, as in [xhclust()]; similarities
#'   are first turned into dissimilarities, `max - x`. Missing for binary
#'   networks, where `1 - x` is not a useful distance, and when ties are missing.
#'
#' `Corr`, `Modularity` and `Silhouette` are missing for a single cluster, and
#' `Silhouette` also when every node is its own cluster. The diagonal is
#' ignored.
#'
#' @section Choosing among partitions:
#' The report does not mark a best partition, because the measures depend on the
#' number of groups. As the number of groups increases, `Match` and `Corr` tend
#' to rise and `Within` to fall, so use them to compare partitions with similar
#' numbers of groups. Modularity can be used across different numbers of groups.
#'
#' @section Directed networks:
#' For directed data every measure but `Silhouette` uses all ordered pairs, and
#' `Modularity` is the directed form of Q, so `Corr`, `Within` and `Modularity`
#' equal `Corr`, `h` and `Modul Q` in [xhomophily()]. [xcommunities()] and the
#' routines it runs symmetrize by the maximum first, so the modularity they
#' report for directed data can differ. `directed = FALSE` ignores direction (a
#' tie either way is a tie) and gives their figure. `Silhouette` is computed on
#' the average of the two directions.
#'
#' @section UCINET equivalent:
#' Tools | Cluster Analysis | Measures of Clustering Adequacy (MOCA). UCINET has
#' `Corr`, `Q` (`Modularity`) and the number of clusters, and reports further
#' measures that are not given here (Q-prime, E-I, S, Kappa and Yules).
#'
#' @param x A network (any accepted form) or a square proximity matrix. 1-mode
#'   only.
#' @param partition The partition or partitions:
#'   * a vector with one value per node; names, if present, are matched to the
#'     node labels;
#'   * the name of a node attribute, looked up first in `data` and then in `x`;
#'   * a matrix or data frame with one partition per column; row names, if
#'     present, are matched to the node labels;
#'   * the result of [xhclust()], [xcommunities()], [xfactions()], [xlouvain()],
#'     [xleiden()], [xfastgreedy()], [xlabelpropagation()] or
#'     [xgirvannewman()]. Every partition in it is scored; for
#'     [xgirvannewman()] that is every one it passed through (`C2`, `C3`, ...), and
#'     for [xpolish()] the partitions before and after.
#'
#'   Nodes with a missing group are left out of that partition's measures.
#' @param type `"similarities"` (the default: larger values, such as ties, mean
#'   closer) or `"dissimilarities"` (larger values mean further apart); may be
#'   abbreviated.
#' @param relation Which relation of a multi-relation dataset, by name (in any
#'   case) or position. Defaults to the first.
#' @param directed `NULL` (detect) or `TRUE` uses all ordered pairs; `FALSE`
#'   ignores the direction of ties. Dissimilarities are always symmetrized, by
#'   averaging, as in [xhclust()].
#' @param data A data frame, a node-level result (its node table is used), or a
#'   list of them, in which to look `partition` up first when it is a name.
#' @return An object of class `c("xmoca", "xucinet_output")`. `$summary` is a
#'   data frame with one row per partition, named after the partition, and the
#'   six columns above.
#' @references Newman, M. E. J., and Girvan, M. (2004). Finding and evaluating
#'   community structure in networks. *Physical Review E*, 69(2), 026113.
#' @seealso [xhclust()], [xcommunities()], [xfactions()] and [xgirvannewman()],
#'   which find partitions; [xhomophily()] for more measures of one attribute.
#' @examples
#' xmoca(campnet, "gender")
#'
#' xmoca(zachary, xcommunities(zachary, seed = 1))
#'
#' # every partition Girvan-Newman passes through
#' xmoca(zachary, xgirvannewman(zachary))
#' @export
xmoca <- function(x, partition, type = "similarities", relation = NULL,
                  directed = NULL, data = NULL) {
  net <- xnet(x, substitute(x))
  expr <- deparse1(substitute(partition))
  type <- match_type(type, "xmoca")
  rel <- ego_relation(net, relation, "xmoca()")
  m <- rel$m
  parts <- partition_columns(partition, net, rownames(m), data, expr)
  is_sim <- type == "similarities"
  assumptions <- rel$note

  if (is_sim) {
    if (any(is.infinite(m))) {
      stop("xmoca() cannot use infinite values.", call. = FALSE)
    }
    diag(m) <- 0
    if (isFALSE(directed)) {
      m <- pmax(m, t(m))
      assumptions <- c(assumptions, "Direction of ties ignored.")
    }
    values <- m[row(m) != col(m)]
    gaps <- anyNA(values)
    binary <- all(values %in% c(0, 1, NA))
    if (!isSymmetric(unname(m))) {
      assumptions <- c(assumptions, paste0(
        "Directed data: all ordered pairs are used. xcommunities() symmetrizes by the ",
        "maximum first, so its modularity can differ."))
      if (!binary && !gaps) {
        assumptions <- c(assumptions, "Silhouette computed on the average of Xij and Xji.")
      }
    }
    if (gaps) {
      assumptions <- c(assumptions, paste0(
        "Missing ties left out", if (!binary) "; Silhouette needs complete data", "."))
    }
    silhouette <- !binary && !gaps
  } else {
    diag(m) <- 0
    check_proximities(m, "xmoca")
    sym <- symmetrize_average(m)
    conv <- to_dissimilarity(sym$m, type, "xmoca")
    m <- conv$d
    assumptions <- c(assumptions, sym$notes, conv$notes, "Modularity computed on 1 / (1 + d).")
    binary <- FALSE
    silhouette <- TRUE
  }

  rows <- lapply(parts, function(p) {
    ok <- !is.na(p)
    partition_measures(m[ok, ok, drop = FALSE], renumber_first(p[ok]), is_sim,
                       binary, silhouette)
  })
  left_out <- vapply(parts, function(p) sum(is.na(p)), integer(1))
  for (nm in names(parts)[left_out > 0]) {
    assumptions <- c(assumptions, sprintf(
      "%s: %d node%s with no group left out.", nm, left_out[[nm]],
      if (left_out[[nm]] == 1) "" else "s"))
  }

  new_xucinet_output(
    "Measures of Cluster Adequacy", net,
    summary = as.data.frame(do.call(rbind, rows), optional = TRUE),
    assumptions = assumptions,
    fields = c("Type of Data:" = type_label(type), "Ignore diagonal values:" = "YES"),
    subclass = "xmoca", call = match.call())
}

# One partition (1..k, no gaps) of one matrix: the row of the table.
partition_measures <- function(m, g, is_sim, binary, silhouette) {
  cells <- partition_cells(m)
  sums <- partition_sums(cells, g)
  k <- length(sums$size)
  corr <- partition_corr(cells, sums)
  q <- NA_real_
  if (k > 1) {
    qc <- if (is_sim) cells else partition_cells(1 / (1 + m))
    qs <- if (is_sim) sums else partition_sums(qc, g)
    if (qc$total > 0) q <- partition_q(qs$within, qs$out, qs$into, qc$total)
  }
  sil <- NA_real_
  if (silhouette && k > 1) {
    # Similarities are turned into dissimilarities as xhclust() does.
    ds <- if (is_sim) {
      d <- to_dissimilarity(symmetrize_average(m)$m, "similarities", "xmoca")$d
      partition_sums(partition_cells(d), g)
    } else sums
    sil <- partition_silhouette(ds)
  }
  ties_within <- sum(sums$within)
  c(Clusters = k,
    Match = if (binary && cells$pairs) {
      1 - partition_mismatches(sums$pairs_within, ties_within, cells$total) / cells$pairs
    } else NA_real_,
    Corr = if (is_sim) corr else -corr,
    Within = if (is_sim) partition_within(ties_within, cells$total) else NA_real_,
    Modularity = q,
    Silhouette = sil)
}

# The results whose node table holds partitions and nothing else.
partition_results <- c("xhclust", "xcommunities", "xfactions", "xlouvain", "xleiden",
                       "xfastgreedy", "xlabelpropagation", "xpolish")

# `partition =` in any of its forms, as a named list of vectors in node order.
partition_columns <- function(partition, net, labels, data, expr, fn = "xmoca()") {
  if (inherits(partition, "xucinet_output")) {
    if (inherits(partition, "xgirvannewman")) {
      # Its node table has only the partition with the highest modularity.
      partition <- .subset2(partition, "matrices")$Partitions
    } else if (inherits(partition, partition_results)) {
      partition <- .subset2(partition, "nodes")
    } else {
      stop(fn, ": a result of ", class(partition)[1], "() is not a set of partitions.\n",
           "  Give the column that holds the groups, e.g. partition = result$nodes$cluster.",
           call. = FALSE)
    }
  } else if (inherits(partition, "xucinet")) {
    stop(fn, ": partition is a network; it has to be a vector, an attribute name, a ",
         "table with one partition per column, or a result with partitions.", call. = FALSE)
  }

  if (is.data.frame(partition) || is.matrix(partition)) {
    if (is.data.frame(partition)) {
      heads <- node_headings(partition)
      # A data frame's automatic row names are positions, not labels.
      given <- if (.row_names_info(partition) > 0) rownames(partition)
      cols <- unname(lapply(seq_along(partition), function(j) .subset2(partition, j)))
    } else {
      heads <- colnames(partition)
      given <- rownames(partition)
      cols <- lapply(seq_len(ncol(partition)), function(j) unname(partition[, j]))
    }
    if (is.null(heads)) heads <- paste0("P", seq_along(cols))
    if (!length(cols)) stop(fn, ": partition has no columns.", call. = FALSE)
  } else if (is.atomic(partition) && length(partition)) {
    res <- if (is.character(partition) && length(partition) == 1) {
      resolve_attribute(partition, net, data, expr)
    } else {
      list(values = partition, labels = names(partition),
           name = if (grepl("^[[:alnum:]_.$]+$", expr)) sub("^.*\\$", "", expr) else "")
    }
    heads <- if (nzchar(res$name)) res$name else "Partition"
    given <- res$labels
    cols <- list(unname(res$values))
  } else {
    stop(fn, ": partition has to be a vector, an attribute name, a table with one ",
         "partition per column, or a result with partitions.", call. = FALSE)
  }

  order <- partition_order(given, length(cols[[1]]), labels)
  cols <- lapply(cols, function(v) v[order])
  names(cols) <- make.unique(heads)
  cols <- cols[!vapply(cols, function(v) all(is.na(v)), logical(1))]
  if (!length(cols)) stop(fn, ": every node's group is missing.", call. = FALSE)
  cols
}

# Where each node's value is: by label when the values have labels, by position
# when they have none. Labels that are not the nodes' are an error, never a
# positional match (#59).
partition_order <- function(given, len, labels) {
  n <- length(labels)
  if (len != n) {
    stop("the partition has ", len, " values but the network has ", n, " nodes.",
         call. = FALSE)
  }
  if (is.null(given)) return(seq_len(n))
  at <- match(labels, given)
  if (!anyNA(at) && !anyDuplicated(given)) return(at)
  # Labels 1, 2, ... on a network with other labels are positions.
  if (identical(as.character(given), as.character(seq_len(n))) && !any(labels %in% given)) {
    return(seq_len(n))
  }
  if (anyDuplicated(given)) {
    stop("the partition has more than one value for ", given[anyDuplicated(given)], ".",
         call. = FALSE)
  }
  stop("the partition's names do not match the node labels: no value for ",
       paste(utils::head(labels[is.na(at)], 5), collapse = ", "),
       if (sum(is.na(at)) > 5) ", ...", ".", call. = FALSE)
}
