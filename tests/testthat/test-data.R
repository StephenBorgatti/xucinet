# The shipped datasets are built from the UCINET ##h files by
# data-raw/make-datasets.R. These tests check the build came out right, since a
# silent transposition or a lost label would poison every book example.

networks <- c("baker_journals", "bkham", "camp92", "campnet", "pv504", "pv960",
              "burkhardt", "davis", "eies", "doctorates", "wiring", "cities",
              "polarstation", "kaptail", "knecht", "hightech", "mainas_terro",
              "newfrat", "padgett", "pane_training", "sampson", "trade_pre29",
              "papuan_village", "wolfe_primates", "zachary",
              "lazega", "newguinea", "supremecourt", "friendship_abc", "callcenter",
              "lexnet", "workshop")
attributes <- c("camp92_attr", "pv504_attr", "eies_attr", "knecht_attr",
                "hightech_attr", "padgett_attr", "wolfe_primates_attr",
                "zachary_attr", "lazega_attr",
                "supremecourt_cases_attr", "supremecourt_judges_attr",
                "friendship_abc_attr", "classrooms", "teams",
                "callcenter_attr", "lexnet_attr")

get_data <- function(name) {
  env <- new.env(parent = emptyenv())
  utils::data(list = name, package = "xucinet", envir = env)
  get(name, envir = env, inherits = FALSE)
}

test_that("every dataset in the manifest is shipped and listed", {
  shipped <- utils::data(package = "xucinet")$results[, "Item"]
  expect_setequal(shipped, c(networks, attributes))
})

test_that("every network is an xucinet object with labels on both margins", {
  for (nm in networks) {
    net <- get_data(nm)
    expect_s3_class(net, "xucinet")
    m <- as.matrix(net)
    expect_false(is.null(rownames(m)), info = nm)
    expect_false(is.null(colnames(m)), info = nm)
    expect_true(all(nzchar(rownames(m))), info = nm)
    expect_equal(net$title, nm, info = nm)
  }
})

test_that("every attribute table is a data frame keyed by node label", {
  for (nm in attributes) {
    df <- get_data(nm)
    expect_s3_class(df, "data.frame")
    expect_false(is.null(rownames(df)), info = nm)
    expect_true(all(vapply(df, is.numeric, logical(1))), info = nm)
  }
})

test_that("attribute tables line up with their network, node for node", {
  pairs <- list(c("camp92", "camp92_attr"), c("pv504", "pv504_attr"),
                c("eies", "eies_attr"), c("knecht", "knecht_attr"),
                c("hightech", "hightech_attr"), c("padgett", "padgett_attr"),
                c("wolfe_primates", "wolfe_primates_attr"),
                c("zachary", "zachary_attr"), c("lazega", "lazega_attr"),
                c("friendship_abc", "friendship_abc_attr"),
                c("lexnet", "lexnet_attr"))
  for (p in pairs) {
    net <- get_data(p[1]); df <- get_data(p[2])
    expect_identical(rownames(as.matrix(net)), rownames(df), info = p[1])
  }
})

test_that("campnet borrows camp92's attribute table", {
  # There is no campnet_attr: same 18 people, so camp92_attr keys both.
  expect_identical(rownames(as.matrix(get_data("campnet"))),
                   rownames(get_data("camp92_attr")))
  expect_false("campnet_attr" %in% utils::data(package = "xucinet")$results[, "Item"])
})

test_that("supremecourt has one attribute table per mode", {
  m <- as.matrix(get_data("supremecourt"))
  expect_identical(rownames(m), rownames(get_data("supremecourt_cases_attr")))
  expect_identical(colnames(m), rownames(get_data("supremecourt_judges_attr")))
})

# ---- shapes and labels that a transposition would break ---------------------

test_that("2-mode datasets keep rows and columns the right way round", {
  davis <- get_data("davis")
  expect_equal(dim(davis), c(18, 14))          # 18 women, 14 events
  expect_equal(davis$mode, "2-mode")
  expect_equal(rownames(as.matrix(davis))[1], "EVELYN")
  expect_equal(colnames(as.matrix(davis))[1], "E1")
  expect_equal(sum(as.matrix(davis)), 89)      # the published attendance total

  doc <- get_data("doctorates")
  expect_equal(dim(doc), c(12, 8))             # 12 fields by 8 years
  expect_equal(rownames(as.matrix(doc))[1], "Engineering")
  expect_equal(colnames(as.matrix(doc))[1], "1960")
})

test_that("multi-relation datasets keep their relation names", {
  expect_equal(xrelations(get_data("hightech")),
               c("Advice", "Friendship", "ReportTo"))
  expect_equal(xrelations(get_data("padgett")), c("Marriage", "Business"))
  expect_equal(xrelations(get_data("zachary")), c("Connection", "Strength"))
  expect_equal(xnrelations(get_data("sampson")), 10)
  expect_equal(xnrelations(get_data("newfrat")), 15)   # week 9 is missing
  expect_equal(xnrelations(get_data("wiring")), 6)
})

test_that("node labels are the ones UCINET uses", {
  expect_equal(rownames(as.matrix(get_data("campnet")))[1:2], c("HOLLY", "BRAZEY"))
  expect_equal(rownames(as.matrix(get_data("padgett")))[1], "ACCIAIUOLI")
  expect_equal(rownames(as.matrix(get_data("sampson")))[1], "ROMUALD")
  expect_equal(rownames(as.matrix(get_data("cities")))[1], "BOSTON")
  expect_equal(rownames(as.matrix(get_data("trade_pre29")))[1:2], c("UK", "US"))
})

test_that("directedness matches what the data actually are", {
  expect_true(get_data("campnet")$directed)
  expect_false(get_data("padgett")$directed)   # marriage and business symmetric
  expect_false(get_data("cities")$directed)    # a distance matrix
  expect_true(is.na(get_data("davis")$directed))  # 2-mode
})

test_that("the big ones are the size they should be", {
  expect_equal(dim(get_data("pv960")), c(960, 960))
  expect_equal(dim(get_data("pv504")), c(504, 504))
  expect_equal(dim(get_data("mainas_terro")), c(4275, 4275))
})

# ---- filename-as-net convenience --------------------------------------------

test_that("a dataset name works anywhere a network is expected", {
  expect_equal(dim(as_xucinet("campnet")), c(18, 18))
  expect_equal(as_xucinet("campnet")$title, "campnet")
  expect_identical(as.matrix(as_xucinet("campnet")),
                   as.matrix(get_data("campnet")))
  expect_equal(xdensity("campnet")$summary$Density,
               xdensity(get_data("campnet"))$summary$Density)
})

test_that("the report names the dataset, not the expression", {
  expect_output(print(xdensity("campnet")), "campnet")
})

test_that("a real file beats a dataset of the same name", {
  d <- file.path(tempdir(), paste0("shadow", sample.int(1e6, 1)))
  dir.create(d)
  on.exit(unlink(d, recursive = TRUE), add = TRUE)
  old <- setwd(d); on.exit(setwd(old), add = TRUE)
  # a 3x3 file called campnet, which must win over the 18x18 dataset
  xsaveucinet(matrix(0, 3, 3), "campnet")
  expect_equal(dim(as_xucinet("campnet")), c(3, 3))
})

test_that("an unknown name still gives the file-type error, not a data error", {
  expect_error(as_xucinet("no_such_dataset_anywhere"), "Cannot detect the file type")
})

test_that("a path is never mistaken for a dataset name", {
  expect_error(xread("some/dir/campnet"), "Cannot detect the file type")
})

test_that("the three newly named datasets carry their structure", {
  laz <- get_data("lazega")
  expect_equal(dim(laz), c(71, 71, 3))
  expect_equal(xrelations(laz), c("Advice", "Coworking", "Friendship"))

  ng <- get_data("newguinea")
  expect_equal(dim(ng), c(16, 16, 2))
  expect_equal(xrelations(ng), c("Alliance", "Opposition"))
  expect_false(ng$directed)
  expect_equal(rownames(as.matrix(ng))[1], "GAVEV")

  sc <- get_data("supremecourt")
  expect_equal(dim(sc), c(376, 9))       # cases by judges, not the reverse
  expect_equal(sc$mode, "2-mode")
  expect_equal(colnames(as.matrix(sc))[1], "Rehnquist")
  expect_equal(sum(is.na(as.matrix(sc))), 9)
})

test_that("supremecourt has the 2 Oct 2026 corrections", {
  m <- as.matrix(get_data("supremecourt"))
  ca <- get_data("supremecourt_cases_attr")
  ja <- get_data("supremecourt_judges_attr")
  expect_equal(sum(m == 0.5, na.rm = TRUE), 34)
  expect_equal(m["E061_Lew96", c("Scalia", "Souter")], c(Scalia = 1, Souter = 0.5))
  expect_equal(m["E116_Bou98", "Stevens"], 0.5)
  expect_equal(m["E073_U_S96", "Breyer"], 1)
  expect_equal(m["E336_Vir03", c("Kennedy", "Ginsburg")], c(Kennedy = 0.5, Ginsburg = 0.5))
  expect_true("Ginsburg" %in% colnames(m))
  expect_true("Ginsburg" %in% rownames(ja))
  expect_equal(unname(ca[["Majority Size"]]), unname(rowSums(m, na.rm = TRUE)))
  expect_equal(unname(ja$NoTimesMajority), unname(colSums(m, na.rm = TRUE)))
})

test_that("friendship_abc has the counts chapter 15 quotes", {
  net <- get_data("friendship_abc")
  g <- get_data("friendship_abc_attr")$Gender
  expect_equal(xrelations(net), c("NetworkA", "NetworkB", "NetworkC"))
  expect_false(net$directed)
  a <- as.matrix(net, relation = "NetworkA")
  b <- as.matrix(net, relation = "NetworkB")
  expect_equal(sum(a) / 2, 29)
  expect_equal(sum(choose(rowSums(a), 2)), 96)
  expect_equal(sum(diag(a %*% a %*% a)) / 6, 19)
  expect_equal(sum(choose(rowSums(b), 2)), 32)
  same <- outer(g, g, "==")
  expect_equal(c(sum(a * same), sum(a * !same)) / 2, c(19, 10))
  expect_equal(sum(g == 1), 7)
})

test_that("the chapter 14 practice datasets keep their planted properties", {
  # Made up by data-raw/make-ch14-practice.R; Practice 14.1 relies on these.
  tm <- get_data("teams")
  expect_equal(round(cor(tm$Centralization, tm$Performance), 3), 0.384)
  cl <- get_data("classrooms")
  expect_equal(nrow(cl), 63)
  fit <- summary(lm(CorePeriphery ~ TeacherStyle + ClassSize, cl))$coefficients
  expect_lt(fit["TeacherStyle", 4], 0.01)
  expect_gt(fit["ClassSize", 4], 0.3)
})

test_that("callcenter keeps the properties Practice 14.2 relies on", {
  # Made up by data-raw/make-ch14-practice.R (xucinet #49, option c).
  cc <- get_data("callcenter")
  d <- get_data("callcenter_attr")
  a <- as.matrix(cc, relation = "Advice")
  expect_equal(rownames(d), rownames(a))
  d$Indeg <- colSums(a)[rownames(d)]
  f <- satisfaction ~ age + extraversion + Indeg
  ols <- summary(lm(f, d))$coefficients
  expect_lt(ols["Indeg", 4], 0.05)
  expect_gt(ols["age", 4], 0.05)
  skip_if_not_installed("sna")
  skip_if_not_installed("numDeriv")
  lag <- xautoregression(cc, f, d)$matrices[[1]]
  expect_gte(lag["Rho", "Coef"], 0.2)
  expect_lte(lag["Rho", "Coef"], 0.4)
  expect_gt(lag["Rho", "Sig"], 0.05)
  expect_lt(abs(lag["Indeg", "Coef"] / ols["Indeg", 1] - 1), 0.10)
})

test_that("lexnet has its four relations and reproduces Table 8.12 (book 8.6.1)", {
  lexnet <- get_data("lexnet"); lexnet_attr <- get_data("lexnet_attr")
  expect_equal(xrelations(lexnet), c("Required", "Advice", "Conflict", "Feeling"))
  expect_equal(dim(lexnet), c(75, 75, 4))
  expect_false("gendertext" %in% names(lexnet_attr))
  expect_equal(lexnet_attr$knowledge, (lexnet_attr$knowledgejob + lexnet_attr$knowledgeproc) / 2)
  d <- lexnet_attr
  d$Constraint <- xstructuralholes(lexnet, relation = "Advice")$nodes[rownames(d), "constraint"]
  d <- d[stats::complete.cases(d[, c("knowledge", "gender", "tenureyrs", "supervisor",
                                     "Constraint")]), ]
  expect_equal(nrow(d), 63)
  m2 <- stats::lm(knowledge ~ gender + tenureyrs + supervisor + Constraint, d)
  expect_equal(round(stats::coef(m2)[["Constraint"]], 3), -0.785)
  expect_equal(round(summary(m2)$r.squared, 3), 0.243)
})

test_that("workshop keeps Jean's missing end-of-workshop ratings as NA", {
  w <- get_data("workshop")
  expect_equal(xrelations(w), c("RatingT1", "RatingT2"))
  t1 <- as.matrix(w, relation = "RatingT1")
  t2 <- as.matrix(w, relation = "RatingT2")
  expect_equal(dim(t1), c(17L, 17L))
  expect_true(all(is.na(t2["JEAN", colnames(t2) != "JEAN"])))
  expect_false(anyNA(t2[rownames(t2) != "JEAN", ]))
  expect_false(anyNA(t1))
  # Matrix 7.2's first and last cells
  expect_equal(unname(t1["SUE", "MARY"]), 5)
  expect_equal(unname(t2["SASHA", "DELORES"]), 9)
})
