# Shipped networks carry their attributes; xmatch() attaches one table per
# mode; subsetting, xunpack() and xtranspose() keep them (#62, attributes plan
# step 4).

shipped <- list(
  callcenter = "callcenter_attr", camp92 = "camp92_attr", campnet = "camp92_attr",
  eies = "eies_attr", friendship_abc = "friendship_abc_attr",
  hightech = "hightech_attr", knecht = "knecht_attr", lazega = "lazega_attr",
  lexnet = "lexnet_attr", padgett = "padgett_attr", pv504 = "pv504_attr",
  wolfe_primates = "wolfe_primates_attr", zachary = "zachary_attr")

test_that("each shipped network carries its _attr table, row for row by label", {
  for (nm in names(shipped)) {
    net <- get(nm)
    expect_identical(xattributes(net), get(shipped[[nm]]), info = nm)
    expect_identical(rownames(xattributes(net)), rownames(as.matrix(net)), info = nm)
  }
  # Every _attr table is attached somewhere.
  all_attr <- grep("_attr$", utils::data(package = "xucinet")$results[, "Item"],
                   value = TRUE)
  expect_setequal(all_attr, c(unlist(shipped), "supremecourt_cases_attr",
                              "supremecourt_judges_attr"))
})

test_that("supremecourt carries both modes in one stacked table", {
  a <- xattributes(supremecourt)
  m <- as.matrix(supremecourt)
  expect_identical(rownames(a), c(rownames(m), colnames(m)))
  expect_identical(names(a), c("mode", "year", "majoritysize", "timesmajority",
                               paste0("timesmajority", 1995:2004)))
  expect_identical(a$mode, rep(c("row", "col"), dim(m)))
  cases <- a[a$mode == "row", names(supremecourt_cases_attr)]
  judges <- a[a$mode == "col", names(supremecourt_judges_attr)]
  expect_identical(as.data.frame(cases), as.data.frame(supremecourt_cases_attr))
  expect_identical(as.data.frame(judges), as.data.frame(supremecourt_judges_attr))
  expect_true(all(is.na(a$year[a$mode == "col"])))
  expect_true(all(is.na(a$timesmajority[a$mode == "row"])))
  # the old names still find the columns
  expect_identical(a$Year, a$year)
})

test_that("routines find a carried attribute without data =", {
  expect_identical(xhomophily(zachary, attribute = "club")$nodes,
                   xhomophily(zachary, attribute = "club", data = zachary_attr)$nodes)
  expect_no_error(xplot(zachary, nodecolor = "club"))
  expect_no_warning(xplot(supremecourt, nodecolor = "year"))
})

test_that("xmatch() attaches one table per mode and checks the labels", {
  m <- matrix(c(1, 0, 1, 1, 0, 1), 2, 3,
              dimnames = list(c("p1", "p2"), c("e1", "e2", "e3")))
  net <- as_xucinet(m, mode = "2-mode")
  people <- data.frame(age = c(30, 40), row.names = c("p2", "p1"))
  events <- data.frame(day = c("mon", "tue"), age = c(1, 2), row.names = c("e1", "e3"))
  expect_message(x <- xmatch(net, rows = people, cols = events, attach = TRUE),
                 "cols - 0 nodes dropped, 1 added")
  a <- xattributes(x)
  expect_identical(rownames(a), c("p1", "p2", "e1", "e2", "e3"))
  expect_identical(a$mode, c("row", "row", "col", "col", "col"))
  expect_identical(a$age, c(40, 30, 1, NA, 2))
  expect_identical(a$day, c(NA, NA, "mon", NA, "tue"))
  # only one mode
  y <- xmatch(net, rows = people, attach = TRUE)
  expect_identical(names(xattributes(y)), c("mode", "age"))
  # without attach, the network and the two matched tables
  l <- xmatch(net, rows = people, cols = events)
  expect_named(l, c("m", "rows", "cols"))
  expect_identical(rownames(l$rows), c("p1", "p2"))

  expect_error(xmatch(zachary, rows = zachary_attr, attach = TRUE), "1-mode")
  expect_error(xmatch(net, rows = events), "none of the labels of rows")
  dup <- as_xucinet(matrix(1, 2, 2, dimnames = list(c("a", "b"), c("b", "c"))),
                    mode = "2-mode")
  expect_error(xmatch(dup, rows = people), "share the label \"b\"")
  expect_error(xmatch(net, rows = data.frame(mode = 1:2, row.names = c("p1", "p2")),
                      attach = TRUE), "column called \"mode\"")
})

test_that("subsetting, xunpack() and the transformations keep the attributes", {
  s <- zachary[c(3, 1, 2)]
  expect_identical(rownames(xattributes(s)), rownames(as.matrix(s)))
  expect_identical(xattributes(s)$club, zachary_attr$club[c(3, 1, 2)])
  expect_identical(class(xattributes(s)), class(zachary_attr))

  parts <- xunpack(zachary)
  for (p in parts) expect_identical(xattributes(p), zachary_attr)
  expect_identical(xattributes(xsymmetrize(hightech)), hightech_attr)
  expect_identical(xattributes(xcombine(hightech)), hightech_attr)

  sc <- supremecourt[1:5, c("Scalia", "Thomas")]
  expect_identical(rownames(xattributes(sc)),
                   c(rownames(as.matrix(supremecourt))[1:5], "Scalia", "Thomas"))

  tr <- xtranspose(supremecourt)
  a <- xattributes(tr)
  expect_identical(rownames(a), c(colnames(as.matrix(supremecourt)),
                                  rownames(as.matrix(supremecourt))))
  expect_identical(a$mode, rep(c("row", "col"), c(9, 376)))
  expect_false(anyNA(a$timesmajority[a$mode == "row"]))

  # a projection keeps its own mode's rows, without the mode column
  aff <- suppressMessages(xaffiliations(supremecourt, mode = "cols"))
  expect_identical(rownames(xattributes(aff)), colnames(as.matrix(supremecourt)))
  expect_false("mode" %in% names(xattributes(aff)))

  b <- xbipartite(supremecourt)
  expect_identical(xattributes(b)$mode, rep(c("row", "col"), c(376, 9)))
  expect_identical(xattributes(b)$year[1:3], supremecourt_cases_attr$year[1:3])

  # aggregated nodes are groups, which the table does not describe
  expect_null(xattributes(xcombinenodes(campnet, "gender")))
})
