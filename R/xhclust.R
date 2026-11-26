# Ported from borgworld::bhiclus(), bcophenetic() and create_partition_table()
# (R/b_hiclus.R, commit 2eb26f4, 25 October 2025) and bmoca() (R/b_moca.R,
# commit ad1e0ca, 7 October 2025). Numbers are borgworld's where the two agree;
# the report is UCINET's (XCluster.pas, Tools/G1Tools/Udendro.pas and
# Tools/G1Tools/umoca.pas, ucinet and tools repositories, 18 September 2026).
# The vendored borgworld sources are in inst/reference/borgworld/.
#
# Departures from borgworld, each decided by Steve on 18 September 2026 and
# recorded in dev/design/ch06-questions.md:
#   - one partition per DISTINCT merge level, as UCINET's Johnson2 records them,
#     rather than one per merge step (question 4c);
#   - the text cluster diagram is UCINET's, not print_ascii_dendrogram (4c);
#   - Gamma is not reported (question 8); modularity follows UCINET's formula
#     in umoca.pas rather than borgworld's pairwise loop, which leaves the
#     diagonal out of the null model;
#   - k = fills a Cluster column and one summary line (question 12); since
#     23 Sep 2026 both are always present, missing without k.
#
# Similarity input is clustered on max - x, but every level is reported back on
# the similarity scale (Steve, 19 Oct 2026; issue #40), as Johnson2 does with
# sim = true: GetClosestPair takes the largest value and level.cell^[npart]
# stores the similarity itself (Tools/G1Tools/Uclus.pas). The partitions are
# the same either way; only the labels change.

#' Johnson's hierarchical clustering
#'
#' UCINET: Tools | Cluster Analysis | Johnson's Hierarchical. Agglomerative
#' clustering of a proximity matrix by single, complete or average linkage
#' (Johnson, 1967), reported as UCINET reports it: a text cluster diagram, the
#' partition at each merge level, measures of cluster adequacy and cluster
#' sizes. Book section 6.4.
#'
#' `type` has no default. A matrix of 0/1 ties, a matrix of geodesic distances
#' and a matrix of co-membership counts all have the same shape, and only the
#' caller knows whether large values mean close or far. Pass `type =
#' "similarities"` when larger values mean closer (correlations, tie strengths,
#' co-memberships) and `type = "dissimilarities"` when larger values mean
#' further apart (distances, geodesics). Similarities are clustered as
#' dissimilarities `max - x`, where the maximum is taken over the off-diagonal
#' cells, but the levels are reported as similarities, as UCINET reports them:
#' the text cluster diagram, the `$nodes` column names, `$levels` and the axis
#' of the plot all show the values of the input matrix, decreasing down the
#' diagram.
#'
#' UCINET records a new partition only when the merge distance changes, so
#' tied merges collapse into one level; the partition table here does the
#' same, which is why it can have fewer columns than `n - 1`. Where merge
#' distances tie, UCINET merges the first tied pair in original index order and
#' `hclust()` uses its own rule, so the two can produce different (equally
#' correct) merge orders at the same levels; see the differences vignette.
#'
#' On linkage names: UCINET's `WTD_AVERAGE` is the size-weighted average
#' `(x * s1 + y * s2) / (s1 + s2)`, which is UPGMA and `hclust(method =
#' "average")`. Its `SIMPLE_AVERAGE` is `(x + y) / 2`, which R calls
#' `"mcquitty"` and is not offered here. The adjectives run the opposite way
#' from R's, which is why this note exists.
#'
#' @param x A square proximity matrix: a matrix, `dist` object, data frame,
#'   `xucinet` object or file name. An asymmetric matrix is symmetrized by
#'   averaging, as UCINET does, and the report says so.
#' @param type `"similarities"` or `"dissimilarities"` (or `"s"` / `"d"`).
#'   Required; see Details.
#' @param method Linkage: `"average"` (UCINET's default, `WTD_AVERAGE`),
#'   `"single"` or `"complete"`.
#' @param k Optional number of clusters. Fills the `Cluster` column of `$nodes`
#'   with `cutree(hc, k)`; the level table itself is unchanged.
#' @param plot Draw the dendrogram with base graphics ([plot.xhclust()]). The
#'   text cluster diagram is printed regardless.
#' @return An `xucinet_output` of subclass `xhclust`. `$nodes` is the
#'   partition indicator matrix as a data frame, one column per distinct merge
#'   level, named as UCINET names them (`1(8)206` is level 1, eight clusters,
#'   merge level 206), plus `Cluster`, which is missing unless `k` is
#'   given. As in UCINET, which saves this matrix but does not print it, it is
#'   not part of the printed report. `$summary` holds the cophenetic
#'   correlation, the number of levels and the number of clusters requested
#'   (missing without `k`). `$matrices` holds
#'   `Measures of cluster adequacy` (`Corr`, `Modularity`, `Silhouette` by
#'   level) and `Cluster sizes` (proportion of items in each cluster, by
#'   level). `$hclust` is the underlying `stats::hclust` object, so `cutree()`
#'   and `as.dendrogram()` work on it directly; it is always built on the
#'   dissimilarities, so for similarity input its heights are
#'   `$max_similarity - level`. `$levels` is the numeric vector of merge
#'   levels in the units of the input: distances for dissimilarity input
#'   (increasing), similarities for similarity input (decreasing).
#'   `$max_similarity` is the largest off-diagonal similarity used in the
#'   conversion, missing for dissimilarity input.
#'
#'   `Corr` is the correlation between the proximities and a same-cluster
#'   indicator, signed so that higher is better for both input types; for
#'   dissimilarity input UCINET prints it with the opposite sign. `Modularity`
#'   is Newman's Q of the partition on the similarity matrix (for dissimilarity
#'   input, on `1 / (1 + d)`). `Silhouette` is the average silhouette width on
#'   the dissimilarities.
#' @references Johnson, S. C. (1967). Hierarchical clustering schemes.
#'   *Psychometrika*, 32, 241-254.
#' @seealso [xmds()], [xcorrespondence()]
#' @examples
#' xhclust(cities, type = "dissimilarities", method = "single", plot = FALSE)
#'
#' res <- xhclust(cities, type = "d", k = 3, plot = FALSE)
#' res$nodes$cluster
#' @export
xhclust <- function(x, type, method = c("average", "single", "complete"),
                    k = NULL, plot = TRUE) {
  px <- xprox(x, substitute(x), "xhclust()")
  type <- match_type(type, "xhclust")
  method <- match.arg(tolower(method), c("average", "single", "complete"))
  m <- check_proximities(px$m, "xhclust")
  n <- nrow(m)
  if (n < 2L) stop("xhclust() needs at least two items.", call. = FALSE)
  assumptions <- px$assumptions

  sym <- symmetrize_average(m)
  assumptions <- c(assumptions, sym$notes)
  conv <- to_dissimilarity(sym$m, type, "xhclust", note = FALSE)
  assumptions <- c(assumptions, conv$notes)
  d <- conv$d
  mx <- conv$mx
  is_sim <- type == "similarities"
  labels <- rownames(m)

  hc <- stats::hclust(stats::as.dist(d), method = method)

  # ---- partitions, one per distinct level (Johnson2 in Uclus.pas) ----------
  lv <- collapse_levels(hc, n)
  part <- lv$part                       # n x npart, renumbered 1..k
  ids <- lv$ids                         # n x npart, largest-index ids for the diagram
  # Reported levels are in the units of the input (see the file header).
  levels <- if (is_sim) mx - lv$levels else lv$levels
  npart <- length(levels)
  nclus <- apply(part, 2, function(v) length(unique(v)))
  dd <- hclust_decimals(levels)
  level_lab <- formatC(levels, format = "f", digits = dd)
  # handlesavepart: column j is "<j>(<clusters>)<level>".
  colnames(part) <- paste0(seq_len(npart), "(", nclus, ")", level_lab)
  rownames(part) <- labels

  # ---- cophenetic correlation (bcophenetic on the dissimilarities) ---------
  coph <- stats::cophenetic(hc)
  coph_corr <- suppressWarnings(stats::cor(d[lower.tri(d)], as.matrix(coph)[lower.tri(d)]))

  # ---- measures of cluster adequacy and cluster sizes ----------------------
  sim <- if (is_sim) sym$m else 1 / (1 + d)
  diag(sim) <- 0
  moca <- moca_table(d, sim, part)
  colnames(moca) <- paste0(seq_len(npart), " (", nclus, ")")
  sizes <- cluster_sizes(part, nclus)
  colnames(sizes) <- colnames(moca)

  nodes <- as.data.frame(part, check.names = FALSE, stringsAsFactors = FALSE)
  # The partitions print under UCINET's headings, "1(9)1.0000", and are named
  # level1, level2, ... for use in R (#61).
  attr(nodes, "headings") <- stats::setNames(names(nodes), paste0("level", seq_along(nodes)))
  names(nodes) <- paste0("level", seq_along(nodes))
  summary <- list("Cophenetic" = coph_corr, "Levels" = npart,
                  "Clusters requested" = NA_integer_)
  # `Cluster` and `Clusters requested` are always there, missing when k is not
  # given (SPEC addendum, 23 Sep 2026, item 5: arguments do not change which
  # columns exist).
  nodes$Cluster <- NA_integer_
  if (!is.null(k)) {
    k <- as.integer(k)
    if (is.na(k) || k < 1L || k > n) {
      stop("k must be between 1 and ", n, " (the number of items).", call. = FALSE)
    }
    nodes$Cluster <- unname(stats::cutree(hc, k = k))
    summary[["Clusters requested"]] <- k
    if (!k %in% nclus) {
      assumptions <- c(assumptions, sprintf(
        "No merge level has exactly %d clusters (tied merges); Cluster cuts the tree between levels.", k))
    }
  }

  method_label <- c(average = "WTD_AVERAGE (average between all pairs)",
                    single = "SINGLE_LINK (minimum)",
                    complete = "COMPLETE_LINK (maximum)")[[method]]
  diagram <- format_uci_dendrogram(part, level_lab, ids, labels)

  out <- new_xucinet_output(
    "Johnson's hierarchical clustering", px$net,
    nodes = nodes, summary = summary,
    matrices = list("Measures of cluster adequacy" = moca,
                    "Cluster sizes (proportion of items)" = sizes),
    assumptions = assumptions,
    fields = c("Method:" = method_label, "Type of Data:" = type_label(type)),
    preamble = diagram,
    nodes_title = "Partition indicator matrix",
    # UCINET saves the partition matrix and does not print it (Steve, 23 Sep).
    print_nodes = FALSE,
    show_summary = c("Cophenetic", "Levels", if (!is.null(k)) "Clusters requested"),
    stats_block = FALSE,
    subclass = "xhclust", call = match.call())
  out$hclust <- hc
  out$levels <- levels
  out$max_similarity <- mx
  out$type <- type
  out$method <- method
  if (isTRUE(plot)) {
    old <- graphics::par(mar = c(5, 4, 4, 2) + 0.1)
    on.exit(graphics::par(old), add = TRUE)
    plot(out)
  }
  if (isTRUE(plot)) invisible(out) else out
}

#' Plot the dendrogram of a hierarchical clustering
#'
#' Draws the dendrogram of an [xhclust()] result with base graphics, its
#' vertical axis in the units of the input. For dissimilarity input the axis is
#' the merge level. For similarity input the tree is drawn on the
#' dissimilarities used for clustering, so the leaves sit at the largest
#' similarity and the axis, labelled `Similarity`, runs downwards from there.
#' `xhclust(plot = TRUE)` calls this; call it yourself to redraw, to drop the
#' title or to change the labels.
#'
#' @param x An `xhclust` result.
#' @param main Title. `""` for none.
#' @param ylab Axis label; `"Level"` for dissimilarities and `"Similarity"`
#'   for similarities when not given.
#' @param labels Leaf labels, in the original order of the items; the row
#'   names of the input when not given.
#' @param ... Passed to [stats::plot.hclust()], e.g. `cex`.
#' @return `x`, invisibly.
#' @examples
#' res <- xhclust(cities, type = "d", method = "single", plot = FALSE)
#' plot(res, main = "")
#' @export
plot.xhclust <- function(x, main = "Hierarchical Clustering Dendrogram",
                         ylab = NULL, labels = NULL, ...) {
  hc <- x$hclust
  mx <- x$max_similarity
  if (is.null(labels)) labels <- hc$labels
  sim <- !is.null(mx) && !is.na(mx)
  if (is.null(ylab)) ylab <- if (sim) "Similarity" else "Level"
  graphics::plot(hc, labels = labels, hang = -1, main = main,
                 xlab = "", sub = "", ylab = ylab, axes = !sim, ...)
  if (sim) {
    # Ticks at round similarity values, placed at height mx - s.
    top <- max(hc$height)
    tol <- 1e-9 * max(1, abs(mx))
    s <- pretty(mx - c(0, top))
    s <- s[s <= mx + tol & s >= mx - top - tol]
    graphics::axis(2, at = mx - s, labels = format(s))
  }
  invisible(x)
}

# Walk hclust's merges and record a partition whenever the merge distance
# changes, as Johnson2 does (`if dist <> lastd then inc(npart)`). Two id
# schemes come back: `part` renumbered 1..k in order of first appearance (what
# UCINET saves and prints), and `ids` where each cluster is labelled by its
# largest original index, which is what Johnson2's own `part` vector holds when
# GetBestPerm sorts the items for the diagram. Sorting on the renumbered ids
# would give a different item order from UCINET's.
collapse_levels <- function(hc, n) {
  memb <- seq_len(n)                    # cluster id = largest member index
  parts <- list(); ids <- list(); levels <- numeric()
  h <- hc$height
  for (step in seq_len(n - 1L)) {
    a <- hc$merge[step, 1]; b <- hc$merge[step, 2]
    members <- c(if (a < 0) -a else which(memb == memb[hc_first_member(hc, a)]),
                 if (b < 0) -b else which(memb == memb[hc_first_member(hc, b)]))
    memb[members] <- max(members)
    last_of_level <- step == n - 1L ||
      abs(h[step + 1L] - h[step]) > 1e-9 * max(1, abs(h[step]))
    if (last_of_level) {
      ids[[length(ids) + 1L]] <- memb
      parts[[length(parts) + 1L]] <- renumber(memb)
      levels <- c(levels, h[step])
    }
  }
  list(part = do.call(cbind, parts), ids = do.call(cbind, ids), levels = levels)
}

# One original item belonging to cluster `cl` of an hclust merge tree.
hc_first_member <- function(hc, cl) {
  a <- hc$merge[cl, 1]
  if (a < 0) -a else hc_first_member(hc, a)
}

# UCINET's renumber(): cluster ids 1..k in order of first appearance.
renumber <- function(v) {
  match(v, unique(v))
}

# getdd() in XCluster.pas: decimals for the level labels from the smallest
# level, none when every level is a whole number.
hclust_decimals <- function(levels) {
  if (all(abs(levels - round(levels)) < 1e-6)) return(0L)
  mn <- min(levels)
  if (mn < 1) 4L else if (mn < 10) 3L else if (mn < 100) 2L else if (mn < 1000) 1L else 0L
}

# Measures of cluster adequacy, measures by level as UCINET lays them out.
#   Corr        cor(proximity, same-cluster) over unordered pairs, signed so
#               that higher is better (bmoca negates for dissimilarities).
#   Modularity  Newman's Q on the similarity matrix, calcmoca() in umoca.pas:
#               Q = sum over clusters of (w_b / o - ((r_b + w_b) / o)^2).
#   Silhouette  mean silhouette width on the dissimilarities; singletons score 0.
# Corr and Modularity are undefined for one cluster; Silhouette also for n.
# Every measure is built from sums by cluster, one rowsum() per level, rather
# than cluster by cluster: the numbers are the same (to rounding), and the
# 285 levels of the Terro clique co-membership (4275 nodes) take seconds
# rather than hours (#45).
moca_table <- function(d, sim, part) {
  n <- nrow(d); npart <- ncol(part)
  out <- matrix(NA_real_, 3L, npart,
                dimnames = list(c("Corr", "Modularity", "Silhouette"), NULL))
  lower <- lower.tri(d)
  d_lower <- d[lower]
  npairs <- length(d_lower)
  sd_mean <- mean(d_lower)
  var_d <- mean((d_lower - sd_mean)^2)
  dd <- diag(d)
  o <- sum(sim)
  deg <- rowSums(sim)
  ds <- diag(sim)
  idx <- cbind(0L, seq_len(n))
  for (p in seq_len(npart)) {
    v <- part[, p]
    nb <- max(v)
    if (nb < 2L) next
    size <- tabulate(v, nb)
    idx[, 1] <- v
    # Column sums of d by cluster: dsum[b, i] = sum of d[j, i] over j in b.
    dsum <- rowsum(d, v, reorder = TRUE)
    own <- dsum[idx]                          # sum of d[i, j] over i's cluster, j = i included
    # Corr: the correlation, over unordered pairs, of d with "same cluster",
    # negated so that higher is better, from sums by cluster.
    pw <- sum(size * (size - 1)) / 2
    ps <- pw / npairs
    var_s <- ps - ps^2
    if (var_s > 0 && var_d > 0) {
      within <- (sum(own) - sum(dd)) / 2
      cov <- within / npairs - sd_mean * ps
      out["Corr", p] <- -cov / sqrt(var_d * var_s)
    }
    # Modularity, calcmoca() in umoca.pas: Q = sum_b (w_b/o - (k_b/o)^2).
    if (o > 0) {
      ssum <- rowsum(sim, v, reorder = TRUE)
      w <- tapply(ssum[idx], v, sum)
      kb <- tapply(deg, v, sum)
      out["Modularity", p] <- sum(w / o - (kb / o)^2)
    }
    # Silhouette: a = mean distance to the rest of i's cluster, b = smallest
    # mean distance to another cluster; singletons score 0.
    if (nb < n) {
      mean_to <- dsum / size                  # nb x n
      mean_to[idx] <- Inf
      b <- vapply(seq_len(n), function(i) min(mean_to[, i]), numeric(1))
      a <- (own - dd) / (size[v] - 1)
      mx <- pmax(a, b)
      s <- ifelse(size[v] == 1L, 0, ifelse(mx > 0, (b - a) / mx, 0))
      out["Silhouette", p] <- mean(s)
    }
  }
  out
}

# handlesizes() in XCluster.pas: rows CL1.., columns levels, cells the share of
# items in that cluster, NA where the level has fewer clusters.
cluster_sizes <- function(part, nclus) {
  n <- nrow(part)
  out <- matrix(NA_real_, max(nclus), ncol(part),
                dimnames = list(paste0("CL", seq_len(max(nclus))), NULL))
  for (p in seq_len(ncol(part))) {
    tab <- tabulate(part[, p], nbins = nclus[p])
    out[seq_len(nclus[p]), p] <- tab / n
  }
  out
}
