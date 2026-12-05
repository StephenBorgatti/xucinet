# K-cores (Network | Regions | K-Core; chapter 7, 7.5.1).

# A 4-clique (a-d) with a tail d-e-f and an isolate g: coreness 3, 3, 3, 3, 1,
# 1, 0.
tailed <- function() {
  m <- matrix(0, 7, 7, dimnames = list(letters[1:7], letters[1:7]))
  for (p in list(c("a", "b"), c("a", "c"), c("a", "d"), c("b", "c"), c("b", "d"),
                 c("c", "d"), c("d", "e"), c("e", "f"))) {
    m[p[1], p[2]] <- m[p[2], p[1]] <- 1
  }
  m
}

test_that("coreness is the largest k whose k-core holds the node", {
  out <- xkcores(tailed())
  expect_equal(out$nodes$coreness, c(3, 3, 3, 3, 1, 1, 0))
  expect_equal(out$nodes$node, letters[1:7])
  expect_equal(out$summary[["Largest k"]], 3)
})

test_that("the summary table counts nodes, ties and components per k", {
  m <- tailed()
  # a second, separate triangle: the 2-core then has two components
  m <- rbind(cbind(m, matrix(0, 7, 3)), matrix(0, 3, 10))
  dimnames(m) <- list(letters[1:10], letters[1:10])
  m["h", "i"] <- m["i", "h"] <- m["i", "j"] <- m["j", "i"] <- m["h", "j"] <- m["j", "h"] <- 1
  cores <- xkcores(m)$matrices$Cores
  expect_equal(unname(cores[, "Nodes"]), c(9, 7, 4))
  expect_equal(unname(cores[, "Ties"]), c(11, 9, 6))
  expect_equal(unname(cores[, "Components"]), c(2, 2, 1))
})

test_that("valued and directed data are dichotomized and symmetrized, as the menu does", {
  m <- tailed() * 5
  m["e", "d"] <- 0                      # one direction only
  diag(m) <- 9                          # the diagonal is ignored
  out <- xkcores(m)
  expect_equal(out$nodes$coreness, c(3, 3, 3, 3, 1, 1, 0))
  expect_true(any(grepl("dichotomized", out$assumptions)))
  expect_true(any(grepl("symmetrized", out$assumptions)))
  expect_length(xkcores(tailed())$assumptions, 0)
})

test_that("the largest k is xcohesion's K-core index", {
  expect_equal(xkcores(campnet)$summary[["Largest k"]],
               as.matrix(xcohesion(campnet)$summary)["K-core index", 1])
})

test_that("coreness agrees with igraph on pv504 dichotomized at > 3", {
  skip_if_not_installed("igraph")
  d <- xdichotomize(pv504, cutoff = 3)
  m <- as.matrix(d); diag(m) <- 0
  g <- igraph::graph_from_adjacency_matrix(m, mode = "undirected")
  expect_equal(xkcores(d)$nodes$coreness, unname(igraph::coreness(g)))
})

test_that("pv504 dichotomized at > 3 matches UCINET's K-Core", {
  skip_if_no_golden("g7_kcore_pv504", "cohesion")
  expect_equal(xkcores(xdichotomize(pv504, cutoff = 3))$nodes$coreness,
               as.vector(golden_matrix("g7_kcore_pv504", "cohesion")))
})
