# A dataset carries its node attributes (#62; A5, Steve 5 Dec 2026: the
# <dataset>_attr tables are no longer exported); xaddattributes() adds a table,
# one per mode for 2-mode data; subsetting, xunpack() and the transformations
# keep the table; $ finds a column; xread()/xsave() handle attribute tables.

carriers <- c("callcenter", "camp92", "campnet", "eies", "friendship_abc", "hightech",
              "knecht", "lazega", "lexnet", "padgett", "pv504", "wolfe_primates", "zachary")

test_that("each shipped network carries its attribute table, row for row by label", {
  for (nm in carriers) {
    net <- get(nm)
    expect_s3_class(xattributes(net), "data.frame")
    expect_identical(rownames(xattributes(net)), rownames(as.matrix(net)), info = nm)
  }
  expect_identical(xattributes(campnet), xattributes(camp92))
  # No _attr table is exported any more.
  expect_length(grep("_attr$", utils::data(package = "xucinet")$results[, "Item"],
                     value = TRUE), 0)
})

test_that("supremecourt carries both modes in one stacked table", {
  a <- xattributes(supremecourt)
  m <- as.matrix(supremecourt)
  expect_identical(rownames(a), c(rownames(m), colnames(m)))
  expect_identical(names(a), c("mode", "year", "majoritysize", "timesmajority",
                               paste0("timesmajority", 1995:2004)))
  expect_identical(a$mode, rep(c("row", "col"), dim(m)))
  expect_true(all(is.na(a$year[a$mode == "col"])))
  expect_true(all(is.na(a$timesmajority[a$mode == "row"])))
  # the old names still find the columns
  expect_identical(a$Year, a$year)
})

test_that("routines find a carried attribute without data =", {
  expect_identical(xhomophily(zachary, attribute = "club")$nodes,
                   xhomophily(zachary, attribute = "club", data = xattributes(zachary))$nodes)
  expect_no_error(xplot(zachary, nodecolor = "club"))
  expect_no_warning(xplot(supremecourt, nodecolor = "year"))
})

test_that("$ on a network gives an attribute column to the user, the slot to the package", {
  # Evaluated as user code (outside the package's namespace).
  e <- new.env(parent = globalenv())
  user <- function(expr) eval(substitute(expr), e)
  e$z <- zachary
  e$sc <- supremecourt
  expect_identical(user(z$club), stats::setNames(xattributes(zachary)$club, rownames(as.matrix(zachary))))
  expect_identical(user(z$Club), user(z$club))
  expect_identical(user(z$title), "zachary")                 # no column of that name
  expect_null(user(z$nosuchthing))
  expect_identical(unname(user(sc$mode)), xattributes(supremecourt)$mode)   # the column wins
  expect_identical(.subset2(supremecourt, "mode"), "2-mode")
  # package code still gets the slot: routines that read net$mode work on it
  expect_equal(nrow(xdensity(supremecourt)$summary), 1L)
})

test_that("xaddattributes() adds, replaces and says so; xremoveattributes() drops", {
  m <- matrix(0, 3, 3, dimnames = list(c("a", "b", "c"), c("a", "b", "c")))
  net <- as_xucinet(m)
  expect_message(net <- xaddattributes(net, data.frame(age = c(3, 1), row.names = c("c", "a"))),
                 "added age")
  expect_identical(xattributes(net)$age, c(1, NA, 3))
  expect_message(net <- xaddattributes(net, data.frame(AGE = 7:9, sex = 1:3, row.names = c("a", "b", "c"))),
                 "added sex; replaced AGE")
  expect_identical(names(xattributes(net)), c("AGE", "sex"))
  expect_error(xaddattributes(net, data.frame(x = 1, row.names = "zz")), "none of the table's labels")
  expect_message(net2 <- xaddattributes(campnet, xcentrality(campnet)), "added")
  expect_true(all(c("gender", "role", "indegree") %in% names(xattributes(net2))))
  expect_message(net3 <- xremoveattributes(net2, c("indegree", "Role")), "removed indegree, role")
  expect_false(any(c("indegree", "role") %in% names(xattributes(net3))))
  expect_error(xremoveattributes(net3, "nope"), "no attribute called")
})

test_that("xaddattributes() puts one table per mode on a 2-mode network", {
  m <- matrix(c(1, 0, 1, 1, 0, 1), 2, 3,
              dimnames = list(c("p1", "p2"), c("e1", "e2", "e3")))
  net <- as_xucinet(m, mode = "2-mode")
  people <- data.frame(age = c(30, 40), row.names = c("p2", "p1"))
  events <- data.frame(day = c("mon", "tue"), age = c(1, 2), row.names = c("e1", "e3"))
  x <- suppressMessages(xaddattributes(net, rows = people, cols = events))
  a <- xattributes(x)
  expect_identical(rownames(a), c("p1", "p2", "e1", "e2", "e3"))
  expect_identical(a$mode, c("row", "row", "col", "col", "col"))
  expect_identical(a$age, c(40, 30, 1, NA, 2))
  expect_identical(a$day, c(NA, NA, "mon", NA, "tue"))
  y <- suppressMessages(xaddattributes(net, rows = people))
  expect_identical(names(xattributes(y)), c("mode", "age"))
  # xmatch() still lines the tables up, and no longer attaches
  l <- xmatch(net, rows = people, cols = events)
  expect_named(l, c("m", "rows", "cols"))
  expect_error(xmatch(net, rows = people, attach = TRUE), "xaddattributes")
  expect_error(xaddattributes(zachary, rows = xattributes(zachary)), "2-mode network")
  expect_error(xmatch(net, rows = events), "none of the labels of rows")
  expect_error(suppressMessages(xaddattributes(net, rows = data.frame(mode = 1:2, row.names = c("p1", "p2")))),
               "column called \"mode\"")
})

test_that("subsetting, xunpack() and the transformations keep the attributes", {
  s <- zachary[c(3, 1, 2)]
  expect_identical(rownames(xattributes(s)), rownames(as.matrix(s)))
  expect_identical(xattributes(s)$club, xattributes(zachary)$club[c(3, 1, 2)])
  expect_identical(class(xattributes(s)), class(xattributes(zachary)))

  parts <- xunpack(zachary)
  for (p in parts) expect_identical(xattributes(p), xattributes(zachary))
  expect_identical(xattributes(xsymmetrize(hightech)), xattributes(hightech))
  expect_identical(xattributes(xcombine(hightech)), xattributes(hightech))

  sc <- supremecourt[1:5, c("Scalia", "Thomas")]
  expect_identical(rownames(xattributes(sc)),
                   c(rownames(as.matrix(supremecourt))[1:5], "Scalia", "Thomas"))

  tr <- xtranspose(supremecourt)
  a <- xattributes(tr)
  expect_identical(rownames(a), c(colnames(as.matrix(supremecourt)),
                                  rownames(as.matrix(supremecourt))))
  expect_identical(a$mode, rep(c("row", "col"), c(9, 376)))
  expect_false(anyNA(a$timesmajority[a$mode == "row"]))

  aff <- suppressMessages(xaffiliations(supremecourt, mode = "cols"))
  expect_identical(rownames(xattributes(aff)), colnames(as.matrix(supremecourt)))
  expect_false("mode" %in% names(xattributes(aff)))

  b <- xbipartite(supremecourt)
  expect_identical(xattributes(b)$mode, rep(c("row", "col"), c(376, 9)))
  expect_identical(xattributes(b)$year[1:3], sc_cases_attr()$year[1:3])

  expect_null(xattributes(xcombinenodes(campnet, "gender")))
})

test_that("an attribute table round-trips through xsave() and xread() (B, #68)", {
  a <- xattributes(eies)
  f <- tempfile(fileext = ".##h")
  expect_no_error(xsave(a, f))
  back <- xread(f)
  expect_equal(dim(as.matrix(back)), dim(a))                # nodes by variables, not 24 x 24
  expect_equal(unname(as.matrix(back)[, 1]), a[[1]])
  g <- tempfile(fileext = ".csv")
  xsave(a, g)
  expect_message(b <- xread(g), "attribute table")
  expect_s3_class(b, "data.frame")
  expect_identical(rownames(b), rownames(a))
  expect_equal(b[[1]], a[[1]])
  # a node-level result saves its node table
  h <- tempfile(fileext = ".csv")
  xsave(xdegree(campnet), h)
  expect_equal(suppressMessages(xread(h))$outdegree, xdegree(campnet)$outdegree, ignore_attr = TRUE)
  # a network that carries attributes, saved alone, says how to save them
  expect_message(xsave(camp92, tempfile(fileext = ".##h")), "xsave\\(xattributes")
})

test_that("xread() keeps text columns as text and tells a 2-mode network apart", {
  f <- tempfile(fileext = ".csv")
  writeLines(c(",club,age", "a,red,30", "b,blue,41", "c,red,25"), f)
  expect_message(d <- xread(f), "attribute table")
  expect_identical(d$club, c("red", "blue", "red"))
  g <- tempfile(fileext = ".csv")
  writeLines(c(",e1,e2,e3", "a,1,0,1", "b,0,1,0", "c,1,1,0"), g)
  expect_message(n <- xread(g), "2-mode network")
  expect_s3_class(n, "xucinet")
  expect_s3_class(xread(g, layout = "attributes"), "data.frame")
})

test_that("as_igraph() and as_network() carry the attributes across", {
  skip_if_not_installed("igraph")
  g <- as_igraph(zachary)
  expect_identical(igraph::vertex_attr(g, "club"), xattributes(zachary)$club)
  skip_if_not_installed("network")
  nw <- as_network(zachary)
  expect_identical(network::get.vertex.attribute(nw, "club"), xattributes(zachary)$club)
})
