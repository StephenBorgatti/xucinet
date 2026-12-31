# xsave() to .xlsx (#76; ASN 2e 5.7.2 and Practice 5.11): one sheet per
# relation, attributes in a sheet of their own, read back by xread().

skip_if_not_installed("writexl")
skip_if_not_installed("readxl")

xlsx <- function() tempfile(fileext = ".xlsx")

test_that("a one-relation network round-trips, attributes in their own sheet", {
  f <- xlsx()
  expect_message(xsave(campnet, f), "sheet \"attributes\"")
  expect_equal(readxl::excel_sheets(f), c("campnet", "attributes"))
  back <- suppressMessages(xread(f))
  expect_equal(as.matrix(back), as.matrix(campnet), ignore_attr = TRUE)
  expect_equal(dimnames(as.matrix(back)), dimnames(as.matrix(campnet)))
  att <- suppressMessages(xread(f, sheet = "attributes", layout = "attributes"))
  expect_equal(att, xattributes(campnet), ignore_attr = TRUE)
  expect_equal(rownames(att), rownames(xattributes(campnet)))
})

test_that("each relation gets a sheet, and sheet = reads one back", {
  f <- xlsx()
  suppressMessages(xsave(padgett, f, attributes = FALSE))
  expect_equal(readxl::excel_sheets(f), xrelations(padgett))
  for (r in xrelations(padgett)) {
    back <- suppressMessages(xread(f, sheet = r))
    expect_equal(as.matrix(back), as.matrix(padgett, relation = r), ignore_attr = TRUE)
  }
})

test_that("values, missing ties and 2-mode networks survive", {
  m <- matrix(c(0, 2, NA, 3, 0, 1, 1, 5, 0), 3, 3, dimnames = list(c("a", "b", "c"), c("a", "b", "c")))
  f <- xlsx()
  xsave(as_xucinet(m, title = "v"), f)
  back <- as.matrix(suppressMessages(xread(f)))
  expect_equal(back, m, ignore_attr = TRUE)
  expect_true(is.na(back["c", "a"]))

  f2 <- xlsx()
  suppressMessages(xsave(davis, f2, attributes = FALSE))
  back2 <- suppressMessages(xread(f2))
  expect_equal(as.matrix(back2), as.matrix(davis), ignore_attr = TRUE)
  expect_equal(dimnames(as.matrix(back2)), dimnames(as.matrix(davis)))
})

test_that("an attribute table on its own is one sheet", {
  f <- xlsx()
  xsave(xattributes(campnet), f)
  expect_equal(readxl::excel_sheets(f), "attributes")
  att <- suppressMessages(xread(f, layout = "attributes"))
  expect_equal(att, xattributes(campnet), ignore_attr = TRUE)
})

test_that("sheet names follow Excel's rules", {
  nm <- excel_sheet_names(c("a/b", strrep("x", 40), "Rel", "rel", ""))
  expect_equal(nm[1], "a_b")
  expect_equal(nchar(nm[2]), 31L)
  expect_equal(nm[3:4], c("Rel", "rel_2"))
  expect_equal(nm[5], "sheet")
})
