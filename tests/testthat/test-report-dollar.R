# Reports answer $ with their node columns (#60, attributes plan step 2).

test_that("$ gives the report's parts first, then its node columns", {
  cent <- xcentrality(zachary)
  expect_identical(cent$nodes, .subset2(cent, "nodes"))
  expect_identical(cent$summary, .subset2(cent, "summary"))
  # A node column, in any case, named by node label.
  v <- cent$eigenvector
  expect_equal(unname(v), cent$nodes$eigenvector)
  expect_equal(names(v), rownames(cent$nodes))
  expect_identical(cent$Eigenvector, v)
  # Neither: NULL, as for a list.
  expect_null(cent$nosuchthing)
  # A report without a node table.
  d <- xdensity(zachary)
  expect_null(d$nodes)
  expect_null(d$eigenvector)
  expect_false(is.null(d$summary))
})

test_that("tab completion offers the parts and the node columns", {
  cent <- xcentrality(zachary)
  nm <- utils::.DollarNames(cent, "")
  expect_true(all(c("nodes", "summary", "eigenvector") %in% nm))
  expect_equal(utils::.DollarNames(cent, "^eig"), "eigenvector")
})

test_that("data = takes a report, and names match ignoring case", {
  cent <- xcentrality(zachary)
  labs <- rownames(as.matrix(zachary))
  r <- resolve_attribute("eigenvector", zachary, cent, "")
  expect_equal(r$values, cent$nodes$eigenvector)
  expect_equal(r$labels, rownames(cent$nodes))
  expect_equal(resolve_attribute("club", zachary, xattributes(zachary), "")$values,
               xattributes(zachary)$Club)
  pdf(NULL); on.exit(grDevices::dev.off())
  expect_no_error(xplot(zachary, nodesize = "eigenvector", data = cent))
  expect_no_error(xplot(zachary, nodesize = cent$eigenvector))
  expect_equal(xhomophily(zachary, attribute = "club", data = xattributes(zachary))$summary,
               xhomophily(zachary, attribute = "Club", data = xattributes(zachary))$summary)
})

test_that("data = takes a list of tables, one per mode of a 2-mode network", {
  ca <- sc_cases_attr()
  ja <- sc_judges_attr()
  r <- resolve_attribute("Year", supremecourt, list(ca, ja), "")
  expect_equal(r$labels, rownames(ca))
  r <- resolve_attribute("NoTimesMajority", supremecourt, list(ca, ja), "")
  expect_equal(r$labels, rownames(ja))
  pdf(NULL); on.exit(grDevices::dev.off())
  expect_no_warning(xplot(supremecourt, nodecolor = "year",
                          nodesize = "notimesmajority", data = list(ca, ja)))
  # A column in two tables is stacked when their labels differ ...
  a <- data.frame(v = 1:2, row.names = c("p", "q"))
  b <- data.frame(v = 3, row.names = "r")
  expect_equal(resolve_attribute("v", NULL, list(a, b), "")$values, 1:3)
  # ... and is an error when a label repeats.
  expect_error(resolve_attribute("v", NULL, list(a, a), ""), "more than one")
  # An error lists every table's columns.
  expect_error(resolve_attribute("nope", NULL, list(ca, ja), ""),
               "In data: year, majoritysize, timesmajority, timesmajority1995")
})
