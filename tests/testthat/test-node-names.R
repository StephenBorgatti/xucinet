# Lowercase column names, UCINET headings for printing (#61, attributes plan
# step 3; SPEC addendum 25 Nov 2026).

test_that("node-table names are lowercase R names made from the headings", {
  expect_equal(r_name(c("Degree", "nDegree", "2StepReach", "2-Local", "Ln(Constraint)",
                        "Enterprise%", "HiEd#", "Majority Size", "H*", "Y-Hat", "1995")),
               c("degree", "ndegree", "twostepreach", "twolocal", "lnconstraint",
                 "enterprisepct", "hied", "majoritysize", "hstar", "yhat", "x1995"))
  cent <- xcentrality(zachary)
  expect_true(all(names(cent$nodes) == r_name(names(cent$nodes))))
  expect_true(all(make.names(names(cent$nodes)) == names(cent$nodes)))
  expect_equal(node_headings(cent$nodes)[names(cent$nodes) == "twostepreach"], "2StepReach")
})

test_that("the printed report still shows UCINET's headings", {
  out <- capture.output(print(xcentrality(zachary)))
  expect_true(any(grepl("2StepRe", out)))
  expect_true(any(grepl("Eigenve", out)))
  expect_false(any(grepl("twostep", out)))
  # sort= takes the name or the heading
  expect_identical(capture.output(print(xdegree(zachary), sort = "degree")),
                   capture.output(print(xdegree(zachary), sort = "Degree")))
})

test_that("a column is found by its name in any case or by its heading", {
  nd <- xcentrality(zachary)$nodes
  expect_identical(nd$Eigenvector, nd$eigenvector)
  expect_identical(nd[["2StepReach"]], nd$twostepreach)
  expect_identical(nd$`2StepReach`, nd$twostepreach)
  sub <- nd[1:3, c("Degree", "2StepReach")]
  expect_equal(names(sub), c("degree", "twostepreach"))
  expect_equal(node_headings(sub), c("Degree", "2StepReach"))
  expect_null(nd$nosuchcolumn)
})

test_that("formulas use the lowercase names", {
  cent <- xcentrality(zachary)
  fit <- stats::lm(betweenness ~ degree, data = cent)
  expect_equal(names(stats::coef(fit)), c("(Intercept)", "degree"))
  d <- cbind(as.data.frame(cent), club = xattributes(zachary)$club)
  expect_no_error(stats::lm(eigenvector ~ club, data = d))
})

test_that("the shipped attribute tables have lowercase names (Steve, 25 Nov)", {
  expect_equal(names(xattributes(zachary)), c("support", "supportstrength", "club"))
  expect_equal(names(xattributes(camp92)), c("gender", "role"))
  expect_false(any(c("degree", "closeness", "betweenness", "eigenvector") %in%
                     names(xattributes(pv504))))
  expect_true(all(c("hied", "emplclass", "enterprisepct") %in% names(xattributes(pv504))))
  expect_equal(names(sc_cases_attr()), c("year", "majoritysize"))
  expect_equal(names(sc_judges_attr()),
               c("timesmajority", paste0("timesmajority", 1995:2004)))
  # Every shipped table: valid lowercase names; the old names still find them.
  for (nm in c("camp92", "pv504", "eies", "knecht", "hightech", "padgett", "wolfe_primates",
                "zachary", "lazega", "friendship_abc", "lexnet", "callcenter", "supremecourt")) {
    d <- xattributes(get(nm))
    expect_identical(names(d), tolower(make.names(names(d))), info = nm)
  }
  expect_identical(xattributes(zachary)$Club, xattributes(zachary)$club)
  expect_identical(xattributes(zachary)$Strength, xattributes(zachary)$supportstrength)
  expect_identical(sc_cases_attr()[["Majority Size"]],
                   sc_cases_attr()$majoritysize)
})

test_that("xucinet's formula routines accept the old spellings", {
  d <- xattributes(callcenter)
  d$Indeg <- xdegree(callcenter)$nodes[rownames(d), "Indeg"]
  a <- xregression(Satisfaction ~ Age + Extraversion + Indeg, d, nperm = 0)
  b <- xregression(satisfaction ~ age + extraversion + Indeg, d, nperm = 0)
  expect_equal(unname(a$matrices[[1]]), unname(b$matrices[[1]]))
  expect_true("Age" %in% rownames(a$matrices[[1]]))
  p <- xattributes(padgett)
  p$Degree <- xdegree(padgett, relation = "Marriage")$nodes[rownames(p), "Degree"]
  skip_if_not_installed("sna")
  skip_if_not_installed("numDeriv")
  expect_no_error(xautoregression(padgett, Wealth ~ Degree, p, relation = "Marriage"))
})
