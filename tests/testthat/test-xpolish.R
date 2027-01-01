# xpolish: UCINET's Polish (via Label Propagation) (#83), and factions without
# the step that moved nodes with one tie (#81).

net_of <- function(pairs, nodes = sort(unique(unlist(strsplit(pairs, "")))), both = TRUE) {
  m <- matrix(0, length(nodes), length(nodes), dimnames = list(nodes, nodes))
  for (p in strsplit(pairs, "")) {
    m[p[1], p[2]] <- 1
    if (both) m[p[2], p[1]] <- 1
  }
  m
}
# Two triangles abc, def joined by c - d; p hangs on a.
tri <- net_of(c("ab", "ac", "bc", "de", "df", "ef", "cd", "ap"))
cl <- function(r) stats::setNames(r$nodes$cluster, rownames(r$nodes))

# ---- xpolish, by hand --------------------------------------------------------------

test_that("a node moves to the group with most of its ties, from every seed", {
  for (s in 1:10) {
    r <- xpolish(tri, c(a = 1, b = 1, c = 1, d = 2, e = 2, f = 2, p = 2), seed = s)
    expect_equal(cl(r), c(a = 1, b = 1, c = 1, d = 2, e = 2, f = 2, p = 1))
    expect_equal(r$nodes$start, c(1, 1, 1, 2, 2, 2, 2))
    expect_equal(r$summary$`Nodes moved`, 1)
    expect_equal(r$summary$Iterations, 2)   # the second finds nothing to move
  }
  # 8 ties; before: 6 inside, degrees 8 and 8; after: 7 inside, degrees 9 and 7.
  expect_equal(r$summary$`Modularity before`, 6 / 8 - 2 * (8 / 16)^2)
  expect_equal(r$summary$`Modularity after`, 7 / 8 - (9^2 + 7^2) / 16^2)
})

test_that("equal counts stay, and ties among other groups go to the lowest number", {
  path <- net_of(c("ab", "bc"))
  expect_equal(cl(xpolish(path, c(1, 1, 1), seed = 1)), c(a = 1, b = 1, c = 1))
  # x has one tie to its own group and one to the other.
  m <- net_of(c("xa", "xb", "ac", "bd"))
  for (s in 1:5) {
    expect_equal(cl(xpolish(m, c(a = 1, b = 2, c = 1, d = 2, x = 2), seed = s))[["x"]], 2)
  }
  # x is with a stranger, and has one tie to each of groups 2 and 3.
  m <- net_of(c("xa", "xb", "ac", "bd", "yz"))
  p <- c(a = 3, b = 2, c = 3, d = 2, x = 1, y = 1, z = 1)
  for (s in 1:5) expect_equal(cl(xpolish(m, p, seed = s))[["x"]], 2)
})

test_that("the last member stays unless collapse = TRUE", {
  p <- c(a = 1, b = 1, c = 1, d = 2, e = 2, f = 2, p = 3)
  expect_equal(cl(xpolish(tri, p, seed = 1)), p)
  r <- xpolish(tri, p, collapse = TRUE, seed = 1)
  expect_equal(cl(r)[["p"]], 1)
  expect_equal(r$summary$Clusters, 2)
})

test_that("values, self-ties and missing ties are not counted; outgoing ties are", {
  m <- tri
  m["p", "a"] <- m["a", "p"] <- 0.2
  m["p", "p"] <- 9
  m["p", "d"] <- NA
  p <- c(a = 1, b = 1, c = 1, d = 2, e = 2, f = 2, p = 2)
  r <- xpolish(m, p, seed = 1)
  expect_equal(cl(r)[["p"]], 1)
  expect_match(r$assumptions, "Values of ties ignored", all = FALSE)
  expect_match(r$assumptions, "Missing ties", all = FALSE)
  # x sends to a, and receives from b and d: it goes with a.
  d <- net_of(c("xa", "bx", "dx", "bd", "db", "ac", "ca"), both = FALSE)
  r <- xpolish(d, c(a = 1, b = 2, c = 1, d = 2, x = 2), seed = 1)
  expect_equal(cl(r)[["x"]], 1)
  expect_match(r$assumptions, "outgoing ties", all = FALSE)
})

test_that("maxit stops the rounds, and the report says so", {
  r <- xpolish(tri, c(1, 1, 1, 2, 2, 2, 2), maxit = 1, seed = 1)
  expect_equal(r$summary$Iterations, 1)
  expect_match(r$assumptions, "Stopped after 1 iteration with", all = FALSE)
})

test_that("a node placed by the lower group number is named", {
  f <- xfactions(zachary, k = 4, seed = 1)
  said <- function(r) grep("equally many", r$assumptions, value = TRUE)
  r <- xpolish(zachary, f, seed = 1)
  g <- cl(r)
  # A10 has one tie to A03's group and one to A34's, and none to its own.
  expect_equal(said(r), sprintf(paste("A10 had equally many ties to groups %d and %d, and",
                                      "was put in the lower-numbered one."), g[["A03"]], g[["A34"]]))
  expect_equal(g[["A10"]], g[["A03"]])
  # Printed once, after the nodes moved.
  out <- utils::capture.output(print(r))
  expect_length(grep("equally many", out), 1)
  expect_gt(grep("equally many", out), grep("Nodes moved:", out))

  # With A34's group numbered below A03's, A10 goes there.
  p <- f$nodes$cluster
  s <- replace(replace(p, p == g[["A03"]], g[["A34"]]), p == g[["A34"]], g[["A03"]])
  r <- xpolish(zachary, s, seed = 1)
  expect_equal(cl(r)[["A10"]], cl(r)[["A34"]])
  expect_match(said(r), "^A10 had equally many ties to groups 1 and 3")

  expect_length(said(xpolish(zachary, xlouvain(zachary), seed = 1)), 0)
  # Three groups.
  m <- net_of(c("xa", "xb", "xc", "ad", "be", "cf", "yz"))
  r <- xpolish(m, c(a = 1, b = 2, c = 3, d = 1, e = 2, f = 3, x = 4, y = 4, z = 4), seed = 1)
  expect_equal(said(r), "x had equally many ties to groups 1, 2 and 3, and was put in the lowest-numbered one.")
})

test_that("only the last move counts", {
  # x is tied between 1 and 2 when it is visited before y moves to 2, and not after.
  m <- net_of(c("xy", "xa", "xb", "ac", "bd", "ya", "yb", "yd", "pq"))
  p <- c(a = 1, b = 2, c = 1, d = 2, p = 3, q = 3, x = 3, y = 3)
  for (s in 1:20) {
    r <- xpolish(m, p, seed = s)
    x <- cl(r)[["x"]]
    named <- any(grepl("^x had equally", r$assumptions))
    if (x == 2) expect_false(named)          # two ties to 2, one to 1
  }
})

# ---- the forms of `partition` -------------------------------------------------------

test_that("a result, its column and an attribute name all work", {
  f <- xfactions(zachary, k = 4, seed = 1)
  a <- xpolish(zachary, f, seed = 1)
  expect_equal(a$nodes, xpolish(zachary, f$nodes$cluster, seed = 1)$nodes)
  # Girvan-Newman's highest-modularity partition; a polished one continues.
  gn <- xgirvannewman(zachary)
  expect_equal(xpolish(zachary, gn, seed = 1)$nodes$start,
               match(gn$nodes$cluster, sort(unique(gn$nodes$cluster))))
  expect_equal(xpolish(zachary, a, seed = 1)$nodes$start, a$nodes$cluster)
  cc <- xcommunities(zachary, seed = 1)
  expect_error(xpolish(zachary, cc), "one partition at a time")
  expect_no_error(xpolish(zachary, cc$nodes$louvain, seed = 1))
  expect_match(xpolish(zachary, "club", seed = 1)$assumptions, "Groups numbered: 1 = ",
               all = FALSE)
  # xmoca() scores both.
  q <- xmoca(zachary, a)$summary
  expect_equal(rownames(q), c("Start", "Cluster"))
  expect_equal(q$Modularity, c(a$summary$`Modularity before`, a$summary$`Modularity after`))
})

test_that("text groups are numbered, and a node with no group is left out", {
  p <- c(a = "x", b = "x", c = "x", d = "y", e = "y", f = NA, p = "y")
  r <- xpolish(tri, p, seed = 1)
  expect_equal(cl(r), c(a = 1, b = 1, c = 1, d = 2, e = 2, f = NA, p = 1))
  expect_match(r$assumptions, "1 = x, 2 = y", all = FALSE)
  expect_match(r$assumptions, "1 node with no group", all = FALSE)
})

test_that("bad arguments are refused", {
  p <- rep(1:2, length.out = 7)
  expect_error(xpolish(tri, p, maxit = 0), "maxit")
  expect_error(xpolish(tri, p, seed = 1.5), "seed")
  expect_error(xpolish(tri, p, collapse = NA), "collapse")
  expect_error(xpolish(tri, p[-1]), "6 values")
})

# ---- UCINET ------------------------------------------------------------------------

test_that("the same seed gives UCINET's partition", {
  # polishpart() of UCINET 6.856 on campnet with Delphi's RandSeed set to 1, 2, 3
  # (ucinet Planning/tests/polish, which has 72 such runs, all identical).
  start <- c(1, 2, 3, 4, 2, 4, 1, 1, 4, 1, 3, 3, 4, 2, 1, 2, 3, 3)
  ucinet <- list(c(2, 3, 1, 4, 2, 4, 1, 4, 2, 2, 3, 2, 3, 2, 3, 3, 3, 3),
                 c(1, 3, 1, 4, 1, 4, 1, 4, 1, 1, 3, 1, 1, 1, 1, 2, 3, 3),
                 c(2, 3, 1, 1, 2, 4, 1, 1, 2, 2, 3, 2, 3, 2, 3, 3, 3, 3))
  for (s in 1:3) {
    expect_equal(xpolish(campnet, start, seed = s)$nodes$cluster, ucinet[[s]], info = s)
  }
})

test_that("the report prints", {
  expect_snapshot(xpolish(zachary, xfactions(zachary, k = 4, seed = 1), seed = 1))
})

# ---- factions: no pendant step, and the note ------------------------------------------

test_that("factions leaves a node with one tie where the search put it (#81)", {
  expect_differs_from_ucinet(57)
  f <- xfactions(zachary, k = 4, seed = 1)
  p <- stats::setNames(f$nodes$cluster, rownames(f$nodes))
  expect_false(p[["A12"]] == p[["A01"]])    # A01 is A12's only contact
  expect_match(f$assumptions, "A10 and A12 have no ties to other members of their group",
               fixed = TRUE, all = FALSE)
  # No group empties, whatever the measure.
  for (meth in c("hamming", "phi", "modularity", "entailment")) for (k in 2:4) {
    r <- xfactions(zachary, k = k, method = meth, seed = 1)
    expect_equal(length(unique(r$nodes$cluster)), k, info = paste(meth, k))
  }
})

test_that("the note names nodes with ties but none to their group", {
  lab <- letters[1:5]
  m <- net_of(c("ab", "cd"), lab)            # e is an isolate
  expect_null(factions_strangers(m, c(1, 1, 2, 2, 1), lab))
  expect_equal(factions_strangers(m, c(1, 2, 3, 3, 1), lab),
               "a and b have no ties to other members of their group; see xpolish().")
  one <- net_of(c("ab", "bc"), both = FALSE)
  expect_equal(factions_strangers(one, c(1, 1, 2), letters[1:3]),
               "c has no ties to other members of its group; see xpolish().")
  many <- net_of(paste0(letters[1:12], letters[13:24]))
  expect_match(factions_strangers(many, rep(1:2, each = 12), letters[1:24]),
               "j and 14 more have no ties")
})
