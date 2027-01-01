# The measures of the quality of a partition, written once.
#
# xmoca() reports them, and xhclust() (moca_table()), xhomophily(), xfactions()
# and every community routine (modularity_uci()) call the same functions, so the
# same partition gets the same figure wherever it is reported (#79). Everything
# is built from sums by group, one rowsum() per partition, which is what keeps
# the 285 levels of the Terro clique co-membership (4275 nodes) to seconds (#45).

# What does not depend on the partition: the cells in use (`w`, 0 elsewhere),
# which they are (`use`, NULL when every cell off the diagonal is), and their
# number, mean, variance and sums. Missing cells are left out of the pairs.
partition_cells <- function(m, diagonal = FALSE) {
  use <- !is.na(m)
  if (!diagonal) diag(use) <- FALSE
  x <- m[use]
  w <- m
  w[!use] <- 0
  n <- nrow(m)
  complete <- !diagonal && length(x) == n * (n - 1)
  mu <- if (length(x)) mean(x) else NA_real_
  list(w = w, use = if (complete) NULL else use, n = n, pairs = length(x),
       mean = mu, var = if (length(x)) mean((x - mu)^2) else 0,
       total = sum(w), out = rowSums(w), into = colSums(w))
}

# The sums one partition needs. `g` is 1..k, with no missing values and no
# empty group. by[b, i] is the sum of cells [j, i] over j in group b; own[i] is
# that sum for i's own group; `within` is the total inside each group, and
# `pairs_within` the number of cells in use inside groups.
partition_sums <- function(cells, g) {
  size <- tabulate(g)
  idx <- cbind(g, seq_along(g))
  by <- rowsum(cells$w, g, reorder = TRUE)
  own <- by[idx]
  by_group <- function(v) as.vector(rowsum(v, g, reorder = TRUE))
  list(size = size, idx = idx, by = by, own = own, within = by_group(own),
       out = by_group(cells$out), into = by_group(cells$into),
       pairs_within = if (is.null(cells$use)) sum(size * (size - 1))
                      else sum(rowsum(cells$use * 1, g, reorder = TRUE)[idx]))
}

# The correlation, over the pairs, of the cell values with "same group".
# Undefined when either does not vary.
partition_corr <- function(cells, sums) {
  if (!cells$pairs) return(NA_real_)
  ps <- sums$pairs_within / cells$pairs
  var_s <- ps - ps^2
  if (!(var_s > 0 && cells$var > 0)) return(NA_real_)
  (sum(sums$within) / cells$pairs - cells$mean * ps) / sqrt(cells$var * var_s)
}

# The share of the ties (or tie strength) that falls within groups: h.
partition_within <- function(within, total) {
  if (total > 0) within / total else NA_real_
}

# Newman's Q, calcmoca() in G1Tools/umoca.pas and umodularity3.pas:
#   Q = sum over groups b of  W_b / o  -  (out_b / o) (in_b / o)
# with W_b the total inside b, out_b and in_b the totals of its rows and
# columns, and o the total of the matrix. On symmetric data out_b = in_b.
partition_q <- function(within, out, into, total) {
  sum(within / total - (out / total) * (into / total))
}

# The number of pairs that differ from the ideal network, tied inside groups and
# not between them: pairs inside groups without a tie, and ties between groups.
partition_mismatches <- function(pairs_within, ties_within, ties) {
  pairs_within + ties - 2 * ties_within
}

# The mean silhouette width on a complete symmetric matrix of dissimilarities:
# a = mean distance to the rest of i's group, b = smallest mean distance to
# another group; singletons score 0. Undefined for one group and for n.
partition_silhouette <- function(sums) {
  size <- sums$size
  n <- length(sums$own)
  if (length(size) < 2L || length(size) >= n) return(NA_real_)
  g <- sums$idx[, 1]
  mean_to <- sums$by / size
  mean_to[sums$idx] <- Inf
  b <- vapply(seq_len(n), function(i) min(mean_to[, i]), numeric(1))
  a <- sums$own / (size[g] - 1)
  mx <- pmax(a, b)
  mean(ifelse(size[g] == 1L, 0, ifelse(mx > 0, (b - a) / mx, 0)))
}
