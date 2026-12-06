# xplot(curved = TRUE): each direction of a reciprocated pair is its own line
# (ch07 round 2, A1). A three-node directed valued network with one mutual pair
# (A <-> B, values 3 and 1) and one asymmetric tie (A -> C, value 2).

tri <- function() {
  m <- matrix(0, 3, 3, dimnames = list(c("A", "B", "C"), c("A", "B", "C")))
  m["A", "B"] <- 3; m["B", "A"] <- 1; m["A", "C"] <- 2
  m
}

edges_of <- function(...) {
  f <- tempfile(fileext = ".png")
  on.exit(unlink(f))
  xy <- xplot(tri(), layout = "circle", file = f, ...)
  attr(xy, "edges")
}

test_that("curved = FALSE draws a mutual pair as one line", {
  e <- edges_of()
  expect_equal(nrow(e), 2)
  expect_false(any(e$curved))
})

test_that("curved = TRUE draws each direction as its own arc, with its own width", {
  e <- edges_of(curved = TRUE)
  expect_equal(nrow(e), 3)
  expect_true(all(e$curved))
  key <- paste(e$from, e$to)
  expect_setequal(key, c("A B", "B A", "A C"))
  # default widths follow the values, per direction: 3 widest, 1 narrowest
  w <- setNames(e$width, key)
  expect_gt(w[["A B"]], w[["A C"]])
  expect_gt(w[["A C"]], w[["B A"]])
})

test_that("edgecolor, edgewidth and arrowsize matrices apply per direction", {
  wm <- matrix(0, 3, 3); wm[1, 2] <- 5; wm[2, 1] <- 1; wm[1, 3] <- 2
  am <- matrix(1, 3, 3); am[2, 1] <- 2
  e <- edges_of(curved = TRUE, edgewidth = wm, arrowsize = am, edgecolor = "red")
  w <- setNames(e$width, paste(e$from, e$to))
  a <- setNames(e$arrowsize, paste(e$from, e$to))
  expect_equal(unname(w[c("A B", "B A", "A C")]), c(5, 1, 2))
  expect_equal(unname(a[c("A B", "B A", "A C")]), c(1, 2, 1))
  expect_true(all(e$color == "red"))
  e2 <- edges_of(curved = TRUE, arrowsize = TRUE)
  a2 <- setNames(e2$arrowsize, paste(e2$from, e2$to))
  expect_gt(a2[["A B"]], a2[["B A"]])
})

test_that("curved has no effect on an undirected drawing", {
  m <- tri(); m <- pmax(m, t(m))
  f <- tempfile(fileext = ".png"); on.exit(unlink(f))
  e <- attr(xplot(m, layout = "circle", file = f, curved = TRUE), "edges")
  expect_equal(nrow(e), 2)
  expect_false(any(e$curved))
  expect_true(all(is.na(e$arrowsize)))
})

test_that("the edge table of a curved drawing", {
  e <- edges_of(curved = TRUE)
  e <- e[order(e$from, e$to), ]
  e$width <- round(e$width, 3)
  rownames(e) <- NULL
  expect_snapshot(print(e))
})

test_that("labels of different sizes are measured at their own size and clear their nodes", {
  f <- tempfile(fileext = ".png"); on.exit(unlink(f))
  pm <- as.matrix(padgett, relation = "Marriage")
  xy <- xplot(padgett, relation = "Marriage", labelsize = rowSums(pm), file = f)
  lb <- attr(xy, "labels")
  expect_equal(nrow(lb), 16)
  # MEDICI (degree 6) is drawn larger than PUCCI (degree 0), and measured so
  expect_gt(lb$height[lb$node == "MEDICI"], 1.5 * lb$height[lb$node == "PUCCI"])
  clear <- abs(lb$dx) >= lb$radius + lb$width / 2 - 1e-9 |
           abs(lb$dy) >= lb$radius + lb$height / 2 - 1e-9
  expect_true(all(clear), info = paste(lb$node[!clear], collapse = ", "))
})
