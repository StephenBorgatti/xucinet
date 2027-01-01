# xmoca: measures of the quality of a partition (ASN 2e 11.4; #79), and the fit
# xfactions() reports (#80).

tol <- 1e-10

# Two triangles {a,b,c}, {d,e,f} joined by c - d; g is an isolate.
bridge7 <- function() {
  m <- matrix(0, 7, 7, dimnames = list(letters[1:7], letters[1:7]))
  for (p in c("ab", "ac", "bc", "de", "df", "ef", "cd")) {
    i <- substr(p, 1, 1); j <- substr(p, 2, 2)
    m[i, j] <- m[j, i] <- 1
  }
  m
}
bridge_part <- c(1, 1, 1, 2, 2, 2, 3)
# Q with the row totals squared, as the factions search scores directed data.
modularity_uci_rows <- function(m, p) {
  sum(vapply(unique(p), function(b) sum(m[p == b, p == b]) / sum(m) -
               (sum(m[p == b, ]) / sum(m))^2, numeric(1)))
}
row1 <- function(r) unlist(r$summary[1, ])

# ---- by hand -----------------------------------------------------------------------

test_that("the measures are their definitions on a small network", {
  r <- row1(xmoca(bridge7(), bridge_part))
  # 21 pairs, 6 of them within groups, all tied; 7 ties, one between groups.
  expect_equal(r[["Clusters"]], 3)
  expect_equal(r[["Match"]], 20 / 21, tolerance = tol)
  expect_equal(r[["Within"]], 6 / 7, tolerance = tol)
  # phi of the 2 x 2 table 6, 0 / 1, 14
  expect_equal(r[["Corr"]], (6 * 14 - 0) / sqrt(6 * 15 * 7 * 14), tolerance = tol)
  # each triangle has 6 of the 14 tie ends inside and 7 in all
  expect_equal(r[["Modularity"]], 2 * (6 / 14 - (7 / 14)^2), tolerance = tol)
  expect_true(is.na(r[["Silhouette"]]))
})

test_that("directed data use all ordered pairs and the directed Q", {
  m <- matrix(0, 4, 4, dimnames = list(letters[1:4], letters[1:4]))
  m["a", "b"] <- m["b", "a"] <- m["c", "d"] <- m["a", "c"] <- 1
  r <- xmoca(m, c(1, 1, 2, 2))
  expect_equal(r$summary$Match, 10 / 12, tolerance = tol)
  expect_equal(r$summary$Within, 3 / 4, tolerance = tol)
  # out totals 3 and 1, in totals 2 and 2, of 4
  expect_equal(r$summary$Modularity, 3 / 4 - (3 * 2 + 1 * 2) / 16, tolerance = tol)
  expect_match(r$assumptions, "ordered pairs", all = FALSE)
  # without direction: ab, cd, ac
  u <- xmoca(m, c(1, 1, 2, 2), directed = FALSE)$summary
  expect_equal(u$Within, 2 / 3, tolerance = tol)
  expect_equal(u$Match, 5 / 6, tolerance = tol)
})

test_that("valued similarities have a silhouette and no Match", {
  m <- matrix(c(0, 5, 1, 1, 5, 0, 1, 1, 1, 1, 0, 3, 1, 1, 3, 0), 4,
              dimnames = list(letters[1:4], letters[1:4]))
  r <- row1(xmoca(m, c(1, 1, 2, 2)))
  expect_true(is.na(r[["Match"]]))
  expect_equal(r[["Within"]], 8 / 12, tolerance = tol)
  # max - x: a, b are 0 apart and 4 from the rest; c, d are 2 apart and 4 from it
  expect_equal(r[["Silhouette"]], mean(c(1, 1, 0.5, 0.5)), tolerance = tol)
})

test_that("self-ties are ignored, and missing ties are left out", {
  m <- bridge7()
  s <- m
  diag(s) <- 1
  expect_equal(xmoca(s, bridge_part)$summary, xmoca(m, bridge_part)$summary)
  m["a", "g"] <- m["g", "a"] <- NA
  r <- xmoca(m, bridge_part)
  expect_equal(r$summary$Match, 19 / 20, tolerance = tol)
  expect_equal(r$summary$Within, 6 / 7, tolerance = tol)
  expect_match(r$assumptions, "Missing ties", all = FALSE)
})

test_that("a single cluster has Match and Within only", {
  r <- row1(xmoca(bridge7(), rep(1, 7)))
  expect_equal(r[c("Clusters", "Match", "Within")],
               c(Clusters = 1, Match = 7 / 21, Within = 1), tolerance = tol)
  expect_true(all(is.na(r[c("Corr", "Modularity", "Silhouette")])))
  # an empty network has nothing to share out
  e <- row1(xmoca(bridge7() * 0, bridge_part))
  expect_true(all(is.na(e[c("Corr", "Within", "Modularity")])))
})

# ---- the book's numbers ------------------------------------------------------------

test_that("the karate club, campnet and cities give the known values", {
  near <- function(r, want) expect_lt(max(abs(unlist(r[names(want)]) - want)), 5.1e-5)
  near(xmoca(zachary, "club")$summary,
       c(Match = 0.6150, Corr = 0.3008, Within = 0.8590, Modularity = 0.3582))
  f <- xfactions(zachary, k = 2, seed = 1)
  expect_equal(as.vector(table(f$nodes$cluster)), c(17, 17))
  near(xmoca(zachary, f)$summary,
       c(Match = 0.6185, Corr = 0.3111, Within = 0.8718, Modularity = 0.3718))
  gn <- xmoca(zachary, xgirvannewman(zachary))$summary
  near(gn["C2", ], c(Modularity = 0.3600))
  near(gn["C5", ], c(Modularity = 0.4013))
  near(xmoca(campnet, "gender")$summary, c(Corr = 0.3301, Modularity = 0.3292))
  hc <- xhclust(cities, type = "d", method = "single", plot = FALSE)
  ct <- xmoca(cities, hc, type = "d")$summary["5(4)808", ]
  expect_equal(round(unlist(ct), 3), c(Clusters = 4, Match = NA, Corr = 0.711, Within = NA,
                                       Modularity = 0.151, Silhouette = 0.352))
})

# ---- the same figures as the routines that share the formulas ----------------------

test_that("Corr, Modularity and Silhouette are those of xhclust()", {
  same <- function(x, type, ...) {
    hc <- xhclust(x, type = type, plot = FALSE, ...)
    a <- t(hc$matrices$`Measures of cluster adequacy`)
    b <- as.matrix(xmoca(x, hc, type = type)$summary[, colnames(a)])
    expect_equal(nrow(b), nrow(a))          # the empty cluster column is dropped
    expect_equal(unname(b), unname(a), tolerance = tol)
  }
  same(cities, "dissimilarities", method = "average")
  same(cities, "d", method = "complete")
  z <- as.matrix(zachary, relation = "Strength")
  expect_true(isSymmetric(unname(z)))
  same(z, "similarities")
})

test_that("modularity is that of the community routines on undirected networks", {
  r <- xcommunities(zachary, seed = 1)
  s <- xmoca(zachary, r)$summary
  expect_equal(rownames(s), rownames(r$summary))
  expect_equal(s$Modularity, r$summary$Modularity, tolerance = tol)
  expect_equal(s$Clusters, r$summary$Clusters)
  # directed: the same once direction is ignored
  d <- xcommunities(campnet, seed = 1)
  expect_equal(xmoca(campnet, d, directed = FALSE)$summary$Modularity,
               d$summary$Modularity, tolerance = tol)
  gn <- xgirvannewman(zachary)
  m <- xmoca(zachary, gn)$summary
  expect_equal(rownames(m), colnames(gn$matrices$Partitions))
  expect_equal(m$Modularity[-1], unname(gn$matrices$Modularity[1, -1]), tolerance = tol)
})

test_that("modularity is igraph's, undirected and directed", {
  # igraph's directed Q has the same null model, out-degree times in-degree.
  skip_if_not_installed("igraph")
  m <- as.matrix(campnet)
  g <- as.integer(factor(campnet$gender))
  ig <- igraph::graph_from_adjacency_matrix(m, mode = "directed")
  expect_equal(xmoca(campnet, "gender")$summary$Modularity,
               igraph::modularity(ig, g, directed = TRUE), tolerance = tol)
  u <- as.matrix(zachary)
  p <- xlouvain(zachary)
  expect_equal(xmoca(zachary, p)$summary$Modularity,
               igraph::modularity(igraph::graph_from_adjacency_matrix(u, "undirected"),
                                  p$nodes$cluster), tolerance = tol)
})

test_that("Corr, Within and Modularity are xhomophily()'s on a directed network", {
  check <- function(net, attribute, ...) {
    h <- xhomophily(net, attribute, ...)$summary
    m <- xmoca(net, attribute, ...)$summary
    expect_equal(unlist(m[c("Corr", "Within", "Modularity")], use.names = FALSE),
                 unlist(h[c("Corr", "h", "Modul Q")], use.names = FALSE), tolerance = tol)
  }
  check(campnet, "gender")
  check(campnet, "gender", directed = FALSE)
  check(hightech, "department", relation = "Friendship")
  g <- campnet$gender
  g[3] <- NA
  check(campnet, g)
})

test_that("the reported fit of factions is that of the partition returned (#80)", {
  measure <- c(hamming = "Match", phi = "Corr", modularity = "Modularity",
               entailment = "Within")
  for (net in list(zachary, campnet)) for (meth in names(measure)) for (k in 2:4) {
    f <- xfactions(net, k = k, method = meth, seed = 1)
    want <- xmoca(net, f)$summary[[measure[[meth]]]]
    # The factions modularity uses row totals only; the same on symmetric data.
    if (meth == "modularity" && !isSymmetric(unname(as.matrix(net)))) {
      want <- modularity_uci_rows(as.matrix(net), f$nodes$cluster)
    }
    if (is.na(want)) want <- 0              # one group: no correlation, no modularity
    expect_equal(f$summary[[1]], want, tolerance = tol, info = paste(meth, k))
  }
  expect_differs_from_ucinet(57)
  r <- xfactions(zachary, k = 4, seed = 1)$summary[[1]]
  expect_lt(abs(r - 0.8146), 5e-5)          # UCINET's figure would be 0.8182
  expect_equal(xfactions(zachary, k = 2, method = "entailment", seed = 1)$summary[[1]], 1)
})

# ---- the forms of `partition` ------------------------------------------------------

test_that("values are matched to the nodes by name", {
  v <- stats::setNames(bridge_part, letters[1:7])
  want <- xmoca(bridge7(), bridge_part)$summary
  expect_equal(xmoca(bridge7(), rev(v))$summary, want, ignore_attr = TRUE)
  p <- cbind(one = rev(v), two = rev(v) > 1)
  r <- xmoca(bridge7(), p)$summary
  expect_equal(rownames(r), c("one", "two"))
  expect_equal(r["one", ], want, ignore_attr = TRUE)
  expect_equal(xmoca(bridge7(), as.data.frame(p))$summary, r)
  # a data frame without row names is in node order
  expect_equal(xmoca(bridge7(), data.frame(g = bridge_part))$summary, want, ignore_attr = TRUE)
  expect_error(xmoca(bridge7(), stats::setNames(bridge_part, LETTERS[1:7])), "do not match")
  expect_error(xmoca(bridge7(), 1:5), "5 values but the network has 7")
  expect_error(xmoca(bridge7(), stats::setNames(bridge_part, rep("a", 7))), "more than one value")
})

test_that("an attribute is looked up in data first, then on the network", {
  tab <- data.frame(gender = rep(1:2, 9), row.names = rownames(as.matrix(campnet)))
  expect_equal(xmoca(campnet, "gender", data = tab)$summary,
               xmoca(campnet, tab)$summary)
  a <- xmoca(campnet, "gender")$summary
  expect_equal(rownames(a), "gender")
  expect_equal(xmoca(campnet, campnet$gender)$summary, a)
  expect_error(xmoca(campnet, "nosuch"), "no attribute called")
})

test_that("results carry their partitions, and empty columns are dropped", {
  hc <- xhclust(cities, type = "d", plot = FALSE)
  expect_false("Cluster" %in% rownames(xmoca(cities, hc, type = "d")$summary))
  hk <- xhclust(cities, type = "d", k = 3, plot = FALSE)
  expect_true("Cluster" %in% rownames(xmoca(cities, hk, type = "d")$summary))
  for (f in list(xlouvain, xleiden, xfastgreedy, xlabelpropagation)) {
    r <- f(zachary)
    expect_equal(xmoca(zachary, r)$summary$Modularity[1], r$summary$Modularity, tolerance = tol)
  }
  expect_error(xmoca(campnet, xdegree(campnet)), "not a set of partitions")
  expect_error(xmoca(campnet, campnet), "partition is a network")
  expect_error(xmoca(bridge7(), rep(NA, 7)), "every node's group is missing")
})

test_that("nodes with a missing group are left out, and the report says so", {
  m <- bridge7()
  p <- replace(bridge_part, 7, NA)
  r <- xmoca(m, p)
  expect_equal(r$summary, xmoca(m[-7, -7], p[-7])$summary, ignore_attr = TRUE)
  expect_match(r$assumptions, "1 node with no group left out", all = FALSE)
})

test_that("type, relation and mode are checked", {
  hc <- xhclust(cities, type = "d", k = 3, plot = FALSE)$nodes$cluster
  expect_equal(xmoca(cities, hc, type = "d")$summary,
               xmoca(cities, hc, type = "dissimilarities")$summary)
  expect_error(xmoca(cities, hc, type = "x"), "not recognised")
  expect_error(xmoca(davis, rep(1, 18)), "1-mode")
  r <- xmoca(hightech, "department", relation = "friendship")
  expect_match(r$assumptions, "Relation: Friendship", all = FALSE)
  expect_false(isTRUE(all.equal(r$summary, xmoca(hightech, "department")$summary)))
})

test_that("the report prints", {
  expect_snapshot(xmoca(zachary, xcommunities(zachary, seed = 1)))
  expect_snapshot(xmoca(campnet, "gender"))
})

# ---- goldens -----------------------------------------------------------------------

test_that("Corr and Q match UCINET's MOCA", {
  skip_if_no_golden("g11_moca_zachary", "subgroups")
  skip_if_no_golden("g11_moca_campnet", "subgroups")
  skip_if_no_golden("g11_moca_cities", "subgroups")
  # Symmetric: both measures, for every Girvan-Newman partition UCINET saved.
  g <- golden_matrix("g11_moca_zachary", "subgroups")
  s <- xmoca(zachary, xgirvannewman(zachary))$summary
  for (p in intersect(rownames(g), rownames(s))) {
    if (s[p, "Clusters"] < 2) next
    expect_equal(s[p, "Corr"], g[p, "Corr"], tolerance = 1e-5, info = p)
    expect_equal(s[p, "Modularity"], g[p, "Q"], tolerance = 1e-5, info = p)
  }
  # Directed: Corr only, since UCINET's Q squares the row sums.
  expect_differs_from_ucinet(58)
  g <- golden_matrix("g11_moca_campnet", "subgroups")
  expect_equal(xmoca(campnet, "gender")$summary$Corr, g["Gender", "Corr"], tolerance = 1e-5)
  # Distances: UCINET's Corr has the opposite sign, and its Q is on the distances.
  g <- golden_matrix("g11_moca_cities", "subgroups")
  s <- xmoca(cities, xhclust(cities, type = "d", method = "single", plot = FALSE), type = "d")
  s <- s$summary[s$summary$Clusters > 1, ]
  g <- g[match(s$Clusters, g[, "Num Clusters"]), ]
  expect_equal(s$Corr, -unname(g[, "Corr"]), tolerance = 1e-5)
})
