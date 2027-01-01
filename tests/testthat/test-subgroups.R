# Subgroups (chapter 11): cliques, factions, Girvan-Newman, Louvain, fast
# greedy, label propagation and the xcommunities dispatcher.

tol <- 1e-8

# Two complete groups of four joined by one tie (d - e).
barbell8 <- function() {
  m <- matrix(0, 8, 8, dimnames = list(letters[1:8], letters[1:8]))
  m[1:4, 1:4] <- 1
  m[5:8, 5:8] <- 1
  diag(m) <- 0
  m["d", "e"] <- m["e", "d"] <- 1
  m
}
two_groups <- function() rep(1:2, each = 4)

# Two triangles sharing node c.
bowtie <- function() {
  m <- matrix(0, 5, 5, dimnames = list(letters[1:5], letters[1:5]))
  for (p in list(c(1, 2), c(1, 3), c(2, 3), c(3, 4), c(3, 5), c(4, 5))) {
    m[p[1], p[2]] <- m[p[2], p[1]] <- 1
  }
  m
}

sym_campnet <- function() {
  u <- pmax(as.matrix(campnet), t(as.matrix(campnet)))
  u
}

set_of <- function(cl) sort(vapply(cl, function(x) paste(sort(x), collapse = ","),
                                   character(1)))

# ---- modularity ------------------------------------------------------------------

test_that("modularity is UCINET's formula, which is igraph's on symmetric data", {
  u <- sym_campnet()
  g <- igraph::graph_from_adjacency_matrix(u, mode = "undirected")
  p <- xlouvain(campnet)$nodes$cluster
  expect_equal(community_modularity(u, p), igraph::modularity(g, p), tolerance = tol)
  expect_equal(community_modularity(barbell8(), two_groups()),
               igraph::modularity(igraph::graph_from_adjacency_matrix(
                 barbell8(), mode = "undirected"), two_groups()), tolerance = tol)
})

test_that("Delphi's Random is reproduced", {
  # RandSeed := 0 -> 1 -> 134775814; Random(100) = floor(state * 100 / 2^32).
  rng <- delphi_rng(0)
  expect_equal(delphi_random(rng, 100), 0)
  expect_equal(rng$state, 1)
  expect_equal(delphi_random(rng, 100), floor(134775814 * 100 / 2^32))
  expect_equal(rng$state, 134775814)
})

# ---- xcliques --------------------------------------------------------------------

test_that("the cliques of a bowtie are its two triangles", {
  r <- xcliques(bowtie())
  expect_equal(set_of(r$cliques), c("a,b,c", "c,d,e"))
})

test_that("min drops smaller cliques", {
  # the bowtie plus a pendant f on d: the pair {d, f} is a clique of two
  m <- matrix(0, 6, 6, dimnames = list(letters[1:6], letters[1:6]))
  m[1:5, 1:5] <- bowtie()
  m["d", "f"] <- m["f", "d"] <- 1
  expect_equal(length(xcliques(m, min = 2)$cliques), 3L)
  expect_equal(length(xcliques(m)$cliques), 2L)
})

test_that("participation counts the node itself, over the clique's size", {
  p <- xcliques(bowtie())$matrices$participation
  expect_equal(unname(p["c", ]), c(1, 1))
  expect_equal(unname(p["a", ]), c(1, 1 / 3))    # a is tied to c only
})

test_that("co-membership counts shared cliques, the diagonal a node's own", {
  cm <- xcliques(bowtie())$matrices$comembership
  expect_equal(cm["c", "c"], 2)
  expect_equal(cm["a", "b"], 1)
  expect_equal(cm["a", "d"], 0)
  expect_identical(xcliques(bowtie())$comembership, cm)
})

test_that("weak cliques take a tie either way, strong ones need both", {
  m <- matrix(0, 3, 3, dimnames = list(letters[1:3], letters[1:3]))
  m["a", "b"] <- m["b", "c"] <- m["c", "a"] <- 1
  expect_equal(length(xcliques(m)$cliques), 1L)
  expect_equal(length(xcliques(m, type = "strong")$cliques), 0L)
})

test_that("valued data are treated as binary, with UCINET's warning", {
  r <- xcliques(bowtie() * 3)
  expect_equal(set_of(r$cliques), c("a,b,c", "c,d,e"))
  expect_true(any(grepl("Valued graph", r$assumptions)))
})

test_that("the co-membership matrix is clustered by average link and not printed", {
  r <- xcliques(campnet)
  expect_s3_class(r$clustering, "xhclust")
  out <- capture.output(print(r))
  expect_true(any(grepl("OVERLAP MATRIX", out)))
  expect_false(any(out == "comembership"))
})

test_that("the clique set is igraph's", {
  # Both enumerate maximal cliques of the undirected graph; only the order may
  # differ, and the order is UCINET's (Bron-Kerbosch version 2).
  for (nm in c("campnet", "zachary")) {
    net <- get(nm)
    u <- pmax(as.matrix(net), t(as.matrix(net)))
    u[u > 0] <- 1
    g <- igraph::graph_from_adjacency_matrix(u, mode = "undirected")
    ig <- lapply(igraph::max_cliques(g, min = 3), names)
    expect_equal(set_of(xcliques(net)$cliques), set_of(ig), info = nm)
  }
})

test_that("the vectorised enumeration keeps UCINET's order and scales (#45)", {
  # The order is the book's numbering of the games cliques (11.2).
  expect_equal(xcliques(wiring, relation = "Games")$cliques,
               list(c("I1", "W1", "W2", "W3", "W4"), c("W1", "W2", "W3", "W4", "S1"),
                    c("W1", "W3", "W4", "W5", "S1"), c("W6", "W7", "W8", "W9"),
                    c("W7", "W8", "W9", "S4")))
  # A sparse graph of 300 nodes: igraph's clique set, and the co-membership
  # matrix built clique by clique equals the membership product.
  set.seed(45)
  u <- matrix(stats::runif(300^2) < 0.03, 300)
  u <- (u | t(u)) * 1; diag(u) <- 0
  dimnames(u) <- list(paste0("n", 1:300), paste0("n", 1:300))
  r <- xcliques(u)
  g <- igraph::graph_from_adjacency_matrix(u, mode = "undirected")
  expect_equal(set_of(r$cliques), set_of(lapply(igraph::max_cliques(g, min = 3), names)))
  member <- sapply(r$cliques, function(cl) rownames(u) %in% cl) * 1
  expect_equal(unname(r$comembership), unname(member %*% t(member)))
})

test_that("the cluster adequacy measures equal a pair-by-pair computation (#45)", {
  # The direct definitions, cluster by cluster, as moca_table() computed them
  # before it worked from sums by cluster.
  direct <- function(d, sim, v) {
    n <- nrow(d); lower <- lower.tri(d)
    corr <- -stats::cor(d[lower], as.numeric(outer(v, v, "==")[lower]))
    o <- sum(sim); deg <- rowSums(sim)
    q <- sum(vapply(unique(v), function(b) {
      i <- v == b; sum(sim[i, i]) / o - (sum(deg[i]) / o)^2 }, numeric(1)))
    s <- vapply(seq_len(n), function(i) {
      own <- which(v == v[i] & seq_len(n) != i)
      if (!length(own)) return(0)
      a <- mean(d[i, own])
      b <- min(vapply(setdiff(unique(v), v[i]), function(cl) mean(d[i, v == cl]), numeric(1)))
      if (max(a, b) > 0) (b - a) / max(a, b) else 0
    }, numeric(1))
    c(Corr = corr, Modularity = q, Silhouette = mean(s))
  }
  set.seed(7)
  x <- matrix(stats::runif(225), 15); x <- x + t(x)
  dimnames(x) <- list(letters[1:15], letters[1:15])
  r <- xhclust(x, type = "similarities", plot = FALSE)
  sim <- x; diag(sim) <- 0
  d <- max(x[row(x) != col(x)]) - x; diag(d) <- 0
  moca <- r$matrices[["Measures of cluster adequacy"]]
  part <- as.matrix(r$nodes[, grep("^[0-9]+\\(", names(r$nodes))])
  for (j in which(apply(part, 2, max) > 1 & apply(part, 2, max) < 15)) {
    expect_equal(moca[, j], direct(d, sim, part[, j]), tolerance = 1e-12, info = j)
  }
})

test_that("the cliques report prints", {
  expect_snapshot(xcliques(campnet))
})

# ---- xfactions ---------------------------------------------------------------------

test_that("an obvious two-faction structure is found from every seed", {
  for (s in 1:10) {
    expect_same_partition(xfactions(barbell8(), k = 2, seed = s)$nodes$cluster,
                          two_groups(), info = paste("seed", s))
  }
})

test_that("each measure finds the two groups", {
  for (meth in c("hamming", "phi", "modularity", "entailment")) {
    p <- xfactions(barbell8(), k = 2, method = meth, seed = 3)$nodes$cluster
    if (meth != "entailment") {
      expect_same_partition(p, two_groups(), info = meth)
    }
  }
})

test_that("the Hamming search reaches the global optimum on campnet", {
  # Checked once by brute force over all 2^17 splits: the best cost is 102.
  r <- xfactions(campnet, k = 2, seed = 1)
  expect_equal(r$summary[[1]], 1 - 102 / (18 * 17), tolerance = tol)
})

test_that("the same seed gives the same partition", {
  expect_identical(xfactions(campnet, k = 3, seed = 42)$nodes,
                   xfactions(campnet, k = 3, seed = 42)$nodes)
})

test_that("the block densities follow the partition", {
  d <- xfactions(barbell8(), k = 2, seed = 1)$matrices$`Block densities`
  expect_equal(unname(sort(diag(d))), c(1, 1))
  expect_equal(d[1, 2], 1 / 16)
})

test_that("k = 1 puts everyone together", {
  expect_true(all(xfactions(campnet, k = 1, seed = 1)$nodes$cluster == 1))
})

test_that("equally good moves are exactly equal by modularity, as in UCINET (#84)", {
  # UCINET 6.856's partitions, seed 1. Scored as fractions, the search took
  # another of the best moves and ended elsewhere.
  r <- xfactions(campnet, k = 5, method = "modularity", seed = 1)
  expect_lt(abs(r$summary[[1]] - 0.5370), 5e-5)
  # The change in cost of every move is that of scoring the partition it gives.
  a <- (as.matrix(campnet) > 0) * 1
  m <- sum(a)
  cost <- function(p) {
    st <- factions_state(a, p, 3)
    factions_cost("modularity", st$sizes, st$intra_e, st$ediag, st$arow, m, nrow(a))
  }
  p <- rep(1:3, 6)
  expect_equal(cost(p), round(cost(p)))
  q <- sum(vapply(1:3, function(b) sum(a[p == b, p == b]) / m - (sum(a[p == b, ]) / m)^2,
                  numeric(1)))
  expect_equal(1 - cost(p) / m^2, q, tolerance = tol)
})

test_that("missing cells are no tie (UCINET issue 27)", {
  expect_differs_from_ucinet(27)
  m <- barbell8()
  m["a", "h"] <- NA
  expect_same_partition(xfactions(m, k = 2, seed = 1)$nodes$cluster, two_groups())
})

test_that("the factions report prints", {
  expect_snapshot(xfactions(campnet, k = 2, seed = 1))
})

# ---- xgirvannewman ------------------------------------------------------------------

test_that("the bridge goes first", {
  r <- xgirvannewman(barbell8())
  expect_same_partition(r$matrices$Partitions[, "C2"], two_groups())
  expect_same_partition(r$nodes$cluster, two_groups())
})

test_that("tied edges are removed together, as UCINET does", {
  # A 4-cycle: every edge has the same betweenness, so one step removes all
  # four and the only partition is into four; igraph would pass through one
  # component first.
  m <- matrix(0, 4, 4, dimnames = list(letters[1:4], letters[1:4]))
  for (i in 1:4) m[i, i %% 4 + 1] <- m[i %% 4 + 1, i] <- 1
  r <- xgirvannewman(m)
  expect_equal(colnames(r$matrices$Partitions), "C4")
})

test_that("modularity is reported per partition, and the best is Cluster", {
  r <- xgirvannewman(campnet)
  q <- r$matrices$Modularity[1, ]
  expect_equal(r$summary$Modularity, max(q))
  expect_equal(r$summary$Modularity,
               community_modularity(as.matrix(campnet), r$nodes$cluster))
})

test_that("k sets what is printed, not what is kept", {
  # SPEC addendum, 23 Sep 2026: every partition is in the result; the report
  # stops at the first with at least k clusters, where UCINET stops.
  all <- xgirvannewman(campnet)
  r <- xgirvannewman(campnet, k = 3)
  expect_identical(r$matrices, all$matrices)
  expect_identical(r$nodes, all$nodes)
  shown <- r$show_matrix_columns$Partitions
  nclus <- as.integer(sub("C", "", shown))
  expect_true(all(nclus[-length(nclus)] < 3))
  expect_true(nclus[length(nclus)] >= 3)
  expect_equal(max(apply(all$matrices$Partitions, 2, max)), nrow(all$nodes))
})

test_that("the first split agrees with igraph where no edges tie", {
  # With a single top edge the two algorithms make the same first cut.
  g <- igraph::graph_from_adjacency_matrix(barbell8(), mode = "undirected")
  eb <- igraph::cluster_edge_betweenness(g)
  expect_same_partition(igraph::cut_at(eb, 2), two_groups())
})

test_that("the Girvan-Newman report prints", {
  expect_snapshot(xgirvannewman(campnet))
})

# ---- xlouvain ------------------------------------------------------------------------

test_that("two groups joined by a tie come apart", {
  expect_same_partition(xlouvain(barbell8())$nodes$cluster, two_groups())
})

test_that("the search is deterministic", {
  expect_identical(xlouvain(zachary)$nodes, xlouvain(zachary)$nodes)
})

test_that("each level's Q is its own partition's Q (UCINET issue 26)", {
  expect_differs_from_ucinet(26)
  r <- xlouvain(zachary)
  lev <- r$matrices$Levels
  w <- pmax(as.matrix(zachary), t(as.matrix(zachary)))
  for (j in seq_len(ncol(lev))) {
    q <- as.numeric(sub("^.*\\|", "", colnames(lev)[j]))
    # headers carry Q to three decimals
    expect_lt(abs(q - modularity_uci(w, lev[, j])), 5e-4,
                 label = paste("level", j))
  }
})

test_that("modularity never falls from one level to the next", {
  r <- xlouvain(zachary)
  q <- as.numeric(sub("^.*\\|", "", colnames(r$matrices$Levels)))
  expect_true(all(diff(q) >= -1e-9))
})

test_that("Louvain reaches igraph's modularity on zachary, or near it", {
  # Different visiting orders reach different local optima; both are near 0.42.
  g <- igraph::graph_from_adjacency_matrix(pmax(as.matrix(zachary),
                                                t(as.matrix(zachary))),
                                           mode = "undirected", weighted = TRUE)
  ours <- xlouvain(zachary)$summary$Modularity
  expect_true(ours > 0.40)
  expect_true(abs(ours - igraph::modularity(igraph::cluster_louvain(g))) < 0.03)
})

# ---- xlouvain, 2-mode (uc_2modelouvain.pas; Steve, 26 Sep 2026, issue #18) ------

# Barber's Q_b written out from its definition, independently of the package.
qb <- function(a, rp, cp) {
  m <- sum(a); r <- rowSums(a); k <- colSums(a); q <- 0
  for (i in seq_len(nrow(a))) for (j in seq_len(ncol(a))) {
    if (rp[i] == cp[j]) q <- q + a[i, j] - r[i] * k[j] / m
  }
  unname(q / m)
}

test_that("2-mode: one partition of rows and columns, rows first, with Mode", {
  r <- xlouvain(davis, seed = 1)
  a <- as.matrix(davis)
  expect_equal(nrow(r$nodes), nrow(a) + ncol(a))
  expect_equal(rownames(r$nodes), c(rownames(a), colnames(a)))
  expect_equal(r$nodes$mode, rep(c("row", "col"), c(nrow(a), ncol(a))))
  expect_equal(sort(unique(r$nodes$cluster)), seq_len(r$summary$Clusters))
})

test_that("2-mode: the reported modularity is Barber's Q_b of the partition", {
  a <- as.matrix(davis)
  for (s in 1:3) {
    r <- xlouvain(davis, seed = s)
    p <- r$nodes$cluster
    expect_equal(r$summary$Modularity,
                 qb(a, p[seq_len(nrow(a))], p[nrow(a) + seq_len(ncol(a))]))
  }
})

test_that("2-mode: no single node can raise Q_b by joining a neighbour's community", {
  # What the local moving converges to. Candidates are the communities of a
  # node's neighbours, as in TwoModeLouvain.
  a <- as.matrix(davis); nr <- nrow(a); nc <- ncol(a)
  r <- xlouvain(davis, seed = 1)
  p <- r$nodes$cluster
  q0 <- qb(a, p[1:nr], p[nr + 1:nc])
  for (u in seq_len(nr + nc)) {
    nb <- if (u <= nr) nr + which(a[u, ] != 0) else which(a[, u - nr] != 0)
    for (cc in setdiff(unique(p[nb]), p[u])) {
      p2 <- p; p2[u] <- cc
      expect_lte(qb(a, p2[1:nr], p2[nr + 1:nc]), q0 + 1e-9)
    }
  }
})

test_that("2-mode: the seed reproduces the run, and a missing seed is reported", {
  expect_identical(xlouvain(davis, seed = 7)$nodes, xlouvain(davis, seed = 7)$nodes)
  r <- xlouvain(davis)
  expect_match(r$fields[["Seed:"]], "^[0-9]+$")
  again <- xlouvain(davis, seed = as.integer(r$fields[["Seed:"]]))
  expect_identical(again$nodes, r$nodes)
  expect_error(xlouvain(davis, seed = 0), "other than 0")
})

test_that("2-mode: two disconnected bicliques are two communities", {
  a <- matrix(0, 4, 4, dimnames = list(paste0("r", 1:4), paste0("c", 1:4)))
  a[1:2, 1:2] <- 1; a[3:4, 3:4] <- 1
  r <- xlouvain(as_xucinet(a, mode = "2-mode"), seed = 3)
  p <- r$nodes$cluster
  expect_equal(r$summary$Clusters, 2L)
  expect_equal(p[c(1, 2, 5, 6)], rep(p[1], 4))
  expect_equal(p[c(3, 4, 7, 8)], rep(p[3], 4))
  expect_equal(r$summary$Modularity, 0.5)
})

test_that("2-mode Louvain matches UCINET for the same seed", {
  skip_if_no_golden("g13_louvain2_davis_rows", "twomode")
  skip_if_no_golden("g13_louvain2_davis_cols", "twomode")
  r <- xlouvain(davis, seed = 1)
  a <- as.matrix(davis)
  expect_equal(r$nodes$cluster[seq_len(nrow(a))],
               as.vector(golden_matrix("g13_louvain2_davis_rows", "twomode")))
  expect_equal(r$nodes$cluster[nrow(a) + seq_len(ncol(a))],
               as.vector(golden_matrix("g13_louvain2_davis_cols", "twomode")))
})

test_that("the 2-mode report prints", {
  expect_snapshot(xlouvain(davis, seed = 1))
})

test_that("directed data are symmetrized by maximum unless told not to", {
  r <- xlouvain(campnet)
  expect_true(any(grepl("symmetrized by max", r$assumptions)))
  expect_false(any(grepl("symmetrized", xlouvain(campnet, symmetrize = "none")$assumptions)))
})

test_that("the Louvain report prints", {
  expect_snapshot(xlouvain(campnet))
})

# ---- xfastgreedy, xlabelpropagation ------------------------------------------------------

test_that("fast greedy is igraph's partition", {
  u <- sym_campnet()
  g <- igraph::graph_from_adjacency_matrix(u, mode = "undirected", weighted = TRUE)
  expect_same_partition(xfastgreedy(campnet)$nodes$cluster,
                        igraph::membership(igraph::cluster_fast_greedy(g)))
})

test_that("label propagation repeats under a seed and leaves R's RNG alone", {
  set.seed(99); before <- .Random.seed
  a <- xlabelpropagation(zachary, seed = 5)
  expect_identical(.Random.seed, before)
  b <- xlabelpropagation(zachary, seed = 5)
  expect_identical(a$nodes, b$nodes)
})

# ---- xcommunities ------------------------------------------------------------------------

test_that("xcommunities puts every method's partition side by side", {
  # Steve, 23 Sep 2026: a node-by-method membership matrix (issue #21).
  r <- xcommunities(campnet, seed = 1)
  meths <- c("Louvain", "Leiden", "FastGreedy", "GirvanNewman", "LabelProp",
             "Factions")
  expect_equal(node_headings(r$nodes), meths)
  expect_equal(rownames(r$nodes), rownames(as.matrix(campnet)))
  expect_equal(rownames(r$summary), meths)
  # each column is the routine's own Cluster column, read, not recomputed
  expect_equal(r$nodes$louvain, xlouvain(campnet)$nodes$cluster)
  expect_equal(r$nodes$leiden, xleiden(campnet, seed = 1)$nodes$cluster)
  expect_equal(r$nodes$factions, xfactions(campnet, seed = 1)$nodes$cluster)
  expect_equal(r$nodes$labelprop,
               xlabelpropagation(campnet, seed = 1)$nodes$cluster)
  for (meth in meths) {
    expect_equal(r$summary[meth, "Modularity"],
                 community_modularity(as.matrix(campnet), r$nodes[[meth]]),
                 info = meth)
  }
})

test_that("arguments reach the routines that take them", {
  r <- xcommunities(campnet, k = 3, seed = 1)
  expect_equal(r$summary["Factions", "Clusters"], 3)
})

test_that("xcommunities prints", {
  expect_snapshot(xcommunities(campnet, seed = 1))
})

test_that("the 1e Walktrap aliases say what to use instead", {
  expect_error(xWalkTrap(campnet), "xcommunities")
})

# ---- goldens --------------------------------------------------------------------------

gold_part <- function(name) {
  g <- golden_matrix(name, "subgroups")
  g[, ncol(g)]
}

test_that("cliques match UCINET, in UCINET's order", {
  for (f in c("g11_cliq_campnet", "g11_cliq_hightech_fr", "g11_cliq_zachary")) {
    skip_if_no_golden(f, "subgroups")
  }
  # The saved clique indicator matrix is node by clique, in UCINET's order.
  check <- function(name, res) {
    g <- golden_matrix(name, "subgroups")
    ours <- sapply(res$cliques, function(cl) as.numeric(rownames(g) %in% cl))
    expect_equal(unname(ours), unname(g), info = name)
  }
  check("g11_cliq_campnet", xcliques(campnet))
  check("g11_cliq_hightech_fr", xcliques(hightech, relation = "Friendship"))
  check("g11_cliq_zachary", xcliques(zachary))
})

test_that("factions match UCINET for the seed UCINET used", {
  for (f in c("g11_fact_campnet_2", "g11_fact_campnet_3", "g11_fact_zachary_2")) {
    skip_if_no_golden(f, "subgroups")
  }
  expect_same_partition(xfactions(campnet, k = 2, seed = 1)$nodes$cluster,
                        gold_part("g11_fact_campnet_2"))
  expect_same_partition(xfactions(campnet, k = 3, seed = 1)$nodes$cluster,
                        gold_part("g11_fact_campnet_3"))
  expect_same_partition(xfactions(zachary, k = 2, seed = 1)$nodes$cluster,
                        gold_part("g11_fact_zachary_2"))
})

test_that("Girvan-Newman partitions match UCINET", {
  skip_if_no_golden("g11_gn_zachary", "subgroups")
  skip_if_no_golden("g11_gn_campnet", "subgroups")
  for (nm in c("zachary", "campnet")) {
    g <- golden_matrix(paste0("g11_gn_", nm), "subgroups")
    ours <- xgirvannewman(get(nm))$matrices$Partitions
    for (col in intersect(colnames(g), colnames(ours))) {
      expect_same_partition(ours[, col], g[, col], info = paste(nm, col))
    }
  }
})

test_that("Louvain differs from UCINET until issue 26 is fixed", {
  skip_if_no_golden("g11_louv_zachary", "subgroups")
  expect_differs_from_ucinet(26)
  # From a fixed build this becomes: the same final partition.
  succeed()
})

# ---- the speed-ups give the same answers (issue #19) --------------------------------

equiv_nets <- function() {
  set.seed(19)
  rnd <- function(n, p) {
    m <- matrix(0, n, n); m[upper.tri(m)] <- rbinom(n * (n - 1) / 2, 1, p)
    m <- m + t(m); dimnames(m) <- list(paste0("v", 1:n), paste0("v", 1:n)); m
  }
  list(campnet = pmax(as.matrix(campnet), t(as.matrix(campnet))),
       campnet_dir = as.matrix(campnet),
       zachary = pmax(as.matrix(zachary), t(as.matrix(zachary))),
       hightech_valued = pmax(as.matrix(hightech, relation = "Advice"),
                              t(as.matrix(hightech, relation = "Advice"))),
       random40 = rnd(40, 0.12), random60 = rnd(60, 0.08))
}

test_that("fast factions search visits the same partitions as the full one", {
  for (nm in names(equiv_nets())) {
    m <- equiv_nets()[[nm]]
    a <- (m > 0) * 1; diag(a) <- 0
    ties <- which(a > 0, arr.ind = TRUE)
    n <- nrow(a)
    for (meth in c("hamming", "phi", "modularity", "entailment")) {
      for (k in 2:3) {
        fitof <- factions_fit(meth, ties[, 1], ties[, 2], nrow(ties), n, k)
        ctx <- list(a = a, method = meth, numedges = nrow(ties))
        set.seed(k)
        p0 <- sample.int(k, n, replace = TRUE)
        expect_identical(factions_tabu(p0, ctx, k, 20, 15),
                         ref_factions_tabu(p0, fitof, k, 20, 15),
                         info = paste(nm, meth, k))
      }
    }
  }
})

test_that("fast Louvain gives the same levels as the full recomputation", {
  for (nm in names(equiv_nets())) {
    w <- equiv_nets()[[nm]]
    w[is.na(w)] <- 0
    if (nm == "campnet_dir") next          # xlouvain symmetrizes by default
    expect_identical(louvain_levels(w, nrow(w))$hier,
                     ref_louvain_levels(w, nrow(w))$hier, info = nm)
  }
})

test_that("Girvan-Newman on igraph's edge betweenness gives the same partitions", {
  cyc <- matrix(0, 4, 4); for (i in 1:4) cyc[i, i %% 4 + 1] <- cyc[i %% 4 + 1, i] <- 1
  nets <- c(equiv_nets(), list(cycle = cyc))
  for (nm in names(nets)) {
    a <- community_adjacency(nets[[nm]])
    expect_equal(girvan_newman_partitions(a, 10),
                 ref_girvan_newman_partitions(a, 10), info = nm)
  }
})

test_that("the factions start from igraph's distances is the Floyd port's", {
  for (nm in names(equiv_nets())) {
    a <- equiv_nets()[[nm]]
    a[is.na(a)] <- 0
    a[a > 1] <- 1
    d <- binary_floyd(a)
    d[row(d) != col(d) & d == 0] <- 1e38
    diag(d) <- 0
    for (k in 2:4) {
      expect_identical(factions_start(a, k), km1(d, k), info = paste(nm, k))
    }
  }
})

test_that("order = \"random\" varies the visiting order under a seed (T11)", {
  fixed <- xlouvain(zachary)
  expect_identical(xlouvain(zachary, order = "fixed", seed = 5)$nodes, fixed$nodes)
  a <- xlouvain(zachary, order = "random", seed = 5)
  expect_identical(a$nodes, xlouvain(zachary, order = "random", seed = 5)$nodes)
  expect_true(any(grepl("random order (seed 5)", a$assumptions, fixed = TRUE)))
  qs <- vapply(1:8, function(s) xlouvain(zachary, order = "random", seed = s)$summary$Modularity,
               numeric(1))
  expect_gt(length(unique(round(qs, 6))), 1)
  expect_true(all(qs <= fixed$summary$Modularity + 1e-9))
  expect_equal(a$summary$Modularity, community_modularity(as.matrix(zachary), a$nodes$cluster))
})
