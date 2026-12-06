# DL and VNA, and the layout detection that lets csv and xlsx files be read
# without being told what shape they are in (issue #5).

dlfile <- function(...) {
  p <- tempfile(fileext = ".dl")
  writeLines(c(...), p)
  p
}
full3 <- matrix(c(0,1,1, 1,0,0, 1,0,0), 3, 3)

# ---- DL: the format families ------------------------------------------------

test_that("DL fullmatrix reads, with and without labels", {
  p <- dlfile("DL N=3", "FORMAT = FULLMATRIX", "LABELS:", "a,b,c",
              "DATA:", "0 1 1", "1 0 0", "1 0 0")
  net <- xreaddl(p)
  expect_equal(unname(as.matrix(net)), full3)
  expect_equal(rownames(as.matrix(net)), c("a", "b", "c"))
  # no LABELS block: UCINET's 1..n
  bare <- xreaddl(dlfile("DL N=3", "DATA:", "0 1 1", "1 0 0", "1 0 0"))
  expect_equal(unname(as.matrix(bare)), full3)
  expect_equal(rownames(as.matrix(bare)), c("1", "2", "3"))
})

test_that("DL keywords are matched by prefix and ignore case", {
  # udlreader.pas matches on a prefix, so NROW, NI and NR are the same key, as
  # are NL, NM, NMAT, NREL and NRESP.
  a <- xreaddl(dlfile("dl nrow=3, ncol=3", "format = fullmatrix",
                      "data:", "0 1 1", "1 0 0", "1 0 0"))
  expect_equal(unname(as.matrix(a)), full3)
  b <- xreaddl(dlfile("DL N=3, NREL=2", "DATA:", "0 1 1", "1 0 0", "1 0 0",
                      "0 0 1", "0 0 0", "1 0 0"))
  expect_equal(xnrelations(b), 2)
})

test_that("DL rectangular data is 2-mode", {
  net <- xreaddl(dlfile("DL NR=2, NC=3", "FORMAT=FULLMATRIX", "DATA:", "1 0 1", "0 1 0"))
  expect_equal(dim(net), c(2, 3))
  expect_equal(net$mode, "2-mode")
})

test_that("DL NM stacks matrices and names them", {
  net <- xreaddl(dlfile("DL N=3, NM=2", "FORMAT=FULLMATRIX", "MATRIX LABELS:",
                        "one,two", "DATA:", "0 1 1", "1 0 0", "1 0 0",
                        "0 0 1", "0 0 0", "1 0 0"))
  expect_equal(xnrelations(net), 2)
  expect_equal(xrelations(net), c("one", "two"))
  expect_equal(unname(as.matrix(net, relation = "one")), full3)
})

test_that("DIAGONAL ABSENT leaves the diagonal out of the data", {
  net <- xreaddl(dlfile("DL N=3", "FORMAT=FULLMATRIX", "DIAGONAL ABSENT",
                        "DATA:", "1 1", "1 0", "1 0"))
  expect_equal(unname(as.matrix(net)), full3)
})

test_that("DL edgelist1 reads by number and by label", {
  bynum <- xreaddl(dlfile("DL N=3", "FORMAT=EDGELIST1", "DATA:",
                          "1 2 1", "1 3 1", "2 1 1", "3 1 1"))
  expect_equal(unname(as.matrix(bynum)), full3)
  bylab <- xreaddl(dlfile("DL N=3", "FORMAT=EDGELIST1", "LABELS:", "a,b,c",
                          "DATA:", "a b 1", "a c 1", "b a 1", "c a 1"))
  expect_equal(unname(as.matrix(bylab)), full3)
  expect_equal(rownames(as.matrix(bylab)), c("a", "b", "c"))
})

test_that("DL nodelist1 reads ego then alters", {
  net <- xreaddl(dlfile("DL N=3", "FORMAT=NODELIST1", "LABELS:", "a,b,c",
                        "DATA:", "a b c", "b a", "c a"))
  expect_equal(unname(as.matrix(net)), full3)
})

test_that("a valued nodelist1 reads alter:value, and . as missing", {
  # Book 5.3.3: "Chandler Joey:2 Monica:3 Phoebe:1" (asnr2e T5; Steve, 26 Sep).
  net <- xreaddl(dlfile("DL N=4", "FORMAT=NODELIST1", "LABELS EMBEDDED", "DATA:",
                        "Chandler Joey:2 Monica:3 Phoebe:1", "Joey Chandler:1",
                        "Monica Chandler:3 Phoebe:.", "Phoebe"))
  m <- as.matrix(net)
  expect_equal(rownames(m), c("Chandler", "Joey", "Monica", "Phoebe"))
  expect_equal(unname(m["Chandler", c("Joey", "Monica", "Phoebe")]), c(2, 3, 1))
  expect_equal(m["Joey", "Chandler"], 1)
  expect_true(is.na(m["Monica", "Phoebe"]))
  expect_equal(sum(m["Phoebe", ], na.rm = TRUE), 0)
  # Plain alters are still ties of 1, in the same row as valued ones.
  mixed <- as.matrix(xreaddl(dlfile("DL N=3", "FORMAT=NODELIST1", "LABELS EMBEDDED",
                                    "DATA:", "a b:4 c", "b", "c")))
  expect_equal(unname(mixed["a", c("b", "c")]), c(4, 1))
  # A colon that is not followed by a number belongs to the label.
  lab <- as.matrix(xreaddl(dlfile("DL N=2", "FORMAT=NODELIST1", "LABELS EMBEDDED",
                                  "DATA:", "x:y z", "z")))
  expect_equal(rownames(lab), c("x:y", "z"))
})

test_that("the 2-mode variants index two different node sets", {
  el <- xreaddl(dlfile("DL NR=2, NC=3", "FORMAT=EDGELIST2", "ROW LABELS:", "r1,r2",
                       "COLUMN LABELS:", "c1,c2,c3", "DATA:", "1 1 1", "2 3 1"))
  expect_equal(dim(el), c(2, 3))
  expect_equal(el$mode, "2-mode")
  expect_equal(as.matrix(el)["r1", "c1"], 1)
  nl <- xreaddl(dlfile("DL NR=2, NC=3", "FORMAT=NODELIST2", "ROW LABELS:", "r1,r2",
                       "COLUMN LABELS:", "c1,c2,c3", "DATA:", "r1 c1 c2", "r2 c3"))
  expect_equal(dim(nl), c(2, 3))
  expect_equal(sum(as.matrix(nl)), 3)
})

test_that("DL half matrices are mirrored into a full one", {
  sym <- matrix(c(0,1,1, 1,0,1, 1,1,0), 3, 3)
  lower <- xreaddl(dlfile("DL N=3", "FORMAT=LOWERHALF", "DIAGONAL ABSENT",
                          "DATA:", "1", "1 1"))
  expect_equal(unname(as.matrix(lower)), sym)
})

# ---- DL: round trips and errors ---------------------------------------------

test_that("DL round trips 1-mode, 2-mode and a stack", {
  for (nm in c("campnet", "davis", "hightech")) {
    net <- get(nm)
    p <- tempfile(fileext = ".dl"); on.exit(unlink(p), add = TRUE)
    xsavedl(net, p)
    back <- xreaddl(p)
    expect_equal(unname(as.matrix(back)), unname(as.matrix(net)), info = nm)
    expect_equal(xnrelations(back), xnrelations(net), info = nm)
  }
})

test_that("DL can be written as an edge list and read back", {
  p <- tempfile(fileext = ".dl"); on.exit(unlink(p), add = TRUE)
  xsavedl(campnet, p, format = "edgelist1")
  expect_true(any(grepl("EDGELIST1", readLines(p))))
  expect_equal(unname(as.matrix(xreaddl(p))), unname(as.matrix(campnet)))
})

test_that("bad DL files are refused with the reason", {
  expect_error(xreaddl(dlfile("hello", "world")), "does not start with DL")
  expect_error(xreaddl(dlfile("DL N=3", "FORMAT=TRIANGLE", "DATA:", "0")),
               "does not read")
  expect_error(xreaddl(dlfile("DL N=3", "DATA:", "0 1")), "not 9")
  expect_error(xreaddl(dlfile("DL N=3", "LABELS:", "a,b,c")), "no DATA")
})

# ---- VNA --------------------------------------------------------------------

vnafile <- function(...) {
  p <- tempfile(fileext = ".vna")
  writeLines(c(...), p)
  p
}

test_that("VNA reads nodes, ties and attributes", {
  p <- vnafile('*Node data', 'ID gender', '"a" 1', '"b" 2', '"c" 1',
               '*Tie data', 'from to strength', '"a" "b" 2', '"b" "c" 3')
  net <- xreadvna(p)
  expect_equal(dim(net), c(3, 3))
  expect_equal(as.matrix(net)["a", "b"], 2)
  expect_equal(xrelations(net), "strength")
  expect_equal(xattributes(net)$gender, c(1, 2, 1))
  expect_identical(rownames(xattributes(net)), c("a", "b", "c"))
})

test_that("VNA keeps isolates, which an edge list would lose", {
  p <- vnafile('*Node data', 'ID', '"a"', '"b"', '"c"', '"d"',
               '*Tie data', 'from to v', '"a" "b" 1')
  net <- xreadvna(p)
  expect_equal(dim(net), c(4, 4))
  expect_equal(rownames(as.matrix(net)), c("a", "b", "c", "d"))
})

test_that("VNA carries one relation per tie column", {
  p <- vnafile('*Node data', 'ID', '"a"', '"b"',
               '*Tie data', 'from to advice friendship', '"a" "b" 1 5')
  net <- xreadvna(p)
  expect_equal(xrelations(net), c("advice", "friendship"))
  expect_equal(as.matrix(net, relation = "friendship")["a", "b"], 5)
})

test_that("VNA separators are decided per line, not per file", {
  # A file in the wild writes a whitespace header over comma-separated rows.
  p <- vnafile('*Node data', '"ID", "grp"', '"a","1"', '"b","2"',
               '*Tie data', 'FROM TO w', '"a","b",7')
  net <- xreadvna(p)
  expect_equal(as.matrix(net)["a", "b"], 7)
  expect_equal(names(xattributes(net)), "grp")
})

test_that("VNA round trips a stack and its isolates", {
  p <- tempfile(fileext = ".vna"); on.exit(unlink(p), add = TRUE)
  xsavevna(hightech, p)
  back <- xreadvna(p)
  expect_equal(xrelations(back), xrelations(hightech))
  expect_equal(unname(as.matrix(back, relation = "Advice")),
               unname(as.matrix(hightech, relation = "Advice")))
})

test_that("an E-Net egocentric VNA is refused by name, not misread", {
  p <- vnafile("*ego data", "ID", "1", "*alter data", "ID", "2")
  expect_error(xreadvna(p), "E-Net")
})

# ---- layout detection -------------------------------------------------------

csvfile <- function(...) {
  p <- tempfile(fileext = ".csv")
  writeLines(c(...), p)
  p
}

test_that("a labelled matrix is detected", {
  p <- csvfile("ID,a,b,c", "a,0,1,1", "b,1,0,0", "c,1,0,0")
  expect_equal(detect_layout_grid(read_delim_raw(p)), "matrix")
  expect_equal(unname(as.matrix(xread(p))), full3)
})

test_that("an empty first header cell still means a header", {
  p <- csvfile('"","a","b"', '"a",0,1', '"b",1,0')
  expect_true(detect_header(read_delim_raw(p)))
  expect_equal(dim(xread(p)), c(2, 2))
})

test_that("an edge list with a header is detected", {
  p <- csvfile("from,to,discuss", "1,2,1", "1,3,1", "2,3,1")
  expect_equal(detect_layout_grid(read_delim_raw(p)), "edgelist")
  expect_equal(dim(xread(p)), c(3, 3))
})

test_that("a headerless ragged node list is detected", {
  p <- csvfile("10,171,229,,", "100,211,24,302,50", "109,129,,,")
  g <- read_delim_raw(p)
  expect_false(detect_header(g))
  expect_equal(detect_layout_grid(g), "nodelist")
})

test_that("an attribute table is a matrix, not an edge list", {
  # Three columns of numbers under unique row labels: the shape of an edge list
  # but none of its repetition.
  p <- csvfile("ID,Gender,Role,Betweenness", "HOLLY,1,1,78.3", "BRAZEY,1,1,0",
               "CAROL,2,1,4.5")
  expect_equal(detect_layout_grid(read_delim_raw(p)), "matrix")
})

test_that("a missing value does not make a matrix look ragged", {
  # An empty cell with data after it is a missing value; only trailing blanks
  # mean a node list. This cost the country-attribute files their layout.
  p <- csvfile("ID,a,b,c", "x,1,,3", "y,4,5,6")
  g <- read_delim_raw(p)
  expect_false(is_ragged(g[-1, , drop = FALSE]))
  expect_equal(detect_layout_grid(g), "matrix")
  expect_true(is.na(as.matrix(xread(p))["x", "b"]))
})

test_that("a table with a categorical column is an attribute table, text kept (A5f)", {
  p <- csvfile("ID,GENDER,AGE", "A01,male,15", "A02,female,10")
  expect_equal(detect_layout_grid(read_delim_raw(p)), "matrix")
  expect_message(d <- xread(p), "attribute table")
  expect_s3_class(d, "data.frame")
  expect_identical(d$GENDER, c("male", "female"))
  expect_equal(d$AGE, c(15, 10))
  # forced to a network, the column is coded as UCINET codes it, and says so
  expect_message(xread(p, layout = "matrix"), "categorical")
})

test_that("an edge list carrying two relations gives two relations", {
  p <- csvfile("FROM,TO,PADGM,PADGB", "a,b,1,0", "a,c,1,1", "b,c,0,1")
  expect_equal(detect_layout_grid(read_delim_raw(p)), "edgelist")
  net <- xread(p)
  expect_equal(xrelations(net), c("PADGM", "PADGB"))
  expect_equal(as.matrix(net, relation = "PADGB")["a", "c"], 1)
})

test_that("an edge list whose third column names the relation splits on it", {
  # from, to, relation-name. Coercing that column to numbers would make every
  # cell NA.
  p <- csvfile("a,b,PADGM", "a,c,PADGM", "b,c,PADGB")
  net <- xread(p)
  expect_equal(xrelations(net), c("PADGM", "PADGB"))
  expect_equal(as.matrix(net, relation = "PADGM")["a", "b"], 1)
  expect_equal(as.matrix(net, relation = "PADGB")["b", "c"], 1)
})

test_that("a byte order mark does not become part of the first label", {
  p <- tempfile(fileext = ".csv")
  writeLines(c("﻿ID,a,b", "a,0,1", "b,1,0"), p, useBytes = TRUE)
  expect_equal(rownames(as.matrix(xread(p)))[1], "a")
})

test_that("layout= overrides detection", {
  p <- csvfile("ID,a,b,c", "a,0,1,1", "b,1,0,0", "c,1,0,0")
  expect_equal(dim(xread(p, layout = "matrix")), c(3, 3))
})

# ---- 2-mode detection (issue #11) -------------------------------------------

test_that("an edge list over disjoint node sets is 2-mode", {
  p <- csvfile("actor,film", "a,f1", "a,f2", "b,f1")
  net <- xread(p)
  expect_equal(net$mode, "2-mode")
  expect_equal(dim(net), c(2, 2))
  expect_equal(rownames(as.matrix(net)), c("a", "b"))
  expect_equal(colnames(as.matrix(net)), c("f1", "f2"))
  expect_true(is.na(net$directed))   # meaningless across two node sets
})

test_that("an edge list whose columns overlap stays 1-mode", {
  p <- csvfile("from,to", "a,b", "b,c", "c,a")
  net <- xread(p)
  expect_equal(net$mode, "1-mode")
  expect_equal(dim(net), c(3, 3))
})

test_that("a node list over disjoint sets is 2-mode", {
  p <- csvfile("w1,e1,e2", "w2,e2,", "w3,e1,")
  net <- xread(p)
  expect_equal(net$mode, "2-mode")
  expect_equal(dim(net), c(3, 2))
})

# ---- valued node lists in spreadsheets (ASN 2e 5.3.3, Figure 5.9; #70) -----

liking_rows <- c("Chandler Joey:2 Monica:3 Phoebe:1",
                 "Joey Chandler:1 Monica:1 Phoebe:1 Rachel:2",
                 "Monica Chandler:3 Rachel:1 Ross:NA",
                 "Phoebe Chandler:1",
                 "Rachel Chandler:1 Joey:2 Monica:1 Phoebe:1 Ross:3",
                 "Ross Chandler:1 Monica:2 Rachel:3")
liking_dl <- function() {
  as.matrix(xreaddl(dlfile("DL N=6", "FORMAT=NODELIST1", "LABELS EMBEDDED", "DATA:",
                           liking_rows)))
}

test_that("a valued node list in csv reads alter:value, matching DL", {
  dl <- liking_dl()
  expect_equal(unname(dl["Chandler", c("Joey", "Monica", "Phoebe")]), c(2, 3, 1))
  expect_true(is.na(dl["Monica", "Ross"]))
  p <- do.call(csvfile, as.list(gsub(" ", ",", liking_rows)))
  net <- xread(p)
  expect_equal(net$mode, "1-mode")
  expect_equal(as.matrix(net), dl)
  # The same file padded out to a rectangle, as a spreadsheet saves it.
  w <- max(lengths(strsplit(liking_rows, " ")))
  padded <- vapply(strsplit(liking_rows, " "),
                   function(r) paste(c(r, rep("", w - length(r))), collapse = ","), "")
  expect_equal(as.matrix(xread(do.call(csvfile, as.list(padded)))), dl)
  # "." is missing too, as in DL.
  dot <- as.matrix(xread(csvfile("a,b:.,c:2", "b,a", "c")))
  expect_true(is.na(dot["a", "b"]))
  expect_equal(dot["a", "c"], 2)
})

test_that("a valued node list in xlsx reads the same as DL", {
  skip_if_not_installed("readxl")
  net <- xread(test_path("fixtures", "liking-nodelist.xlsx"))
  expect_equal(as.matrix(net), liking_dl())
})

test_that("a label containing a colon stays a label", {
  m <- as.matrix(xread(csvfile("Dr:Who,Rose:2,Amy", "Rose,Dr:Who:3", "Amy,")))
  expect_equal(rownames(m), c("Dr:Who", "Rose", "Amy"))
  expect_equal(m["Dr:Who", "Rose"], 2)
  expect_equal(m["Dr:Who", "Amy"], 1)
  expect_equal(m["Rose", "Dr:Who"], 3)
  # Through xfromnodelist() directly as well.
  df <- data.frame(ego = c("x:y", "z"), a1 = c("z:4", "x:y"))
  m2 <- as.matrix(xfromnodelist(df))
  expect_equal(m2["x:y", "z"], 4)
  expect_equal(m2["z", "x:y"], 1)
})

# ---- non-respondents and missing ties in lists (UCINET-ISSUES 46; #71) ------

# ASN 2e 5.3.3: "Bill Jane John / Mary / John NA": Bill names Jane and John,
# Jane and Mary are isolates, John did not respond.
bmj_check <- function(m) {
  expect_setequal(rownames(m), c("bill", "jane", "john", "mary"))
  expect_equal(unname(m["bill", c("jane", "john", "mary")]), c(1, 1, 0))
  expect_equal(sum(m["jane", ]), 0)
  expect_equal(sum(m["mary", ]), 0)
  expect_true(all(is.na(m["john", c("bill", "jane", "mary")])))
  expect_equal(m["john", "john"], 0)
  expect_false(anyNA(m[, "john"][-match("john", rownames(m))]))
}

test_that("a node list marks a non-respondent and keeps isolates", {
  p <- csvfile("bill,jane,john", "mary,,", "john,NA,")
  expect_message(net <- xread(p), "1 node coded as non-respondent: john")
  bmj_check(as.matrix(net))
  expect_false("NA" %in% rownames(as.matrix(net)))
  # The same in DL, and in xlsx-shaped (unpadded) csv.
  dl <- xreaddl(dlfile("DL N=4 FORMAT=NODELIST1", "LABELS EMBEDDED", "DATA:",
                       "bill jane john", "mary", "john NA"))
  bmj_check(as.matrix(dl))
  expect_message(xread(csvfile("bill,jane,john", "mary", "john,NA")), "non-respondent")
})

test_that("an edge list marks a non-respondent and keeps a name-only row", {
  p <- csvfile("bill,jane", "bill,john", "mary,", "john,NA")
  expect_message(net <- xread(p), "Read as an edgelist")
  bmj_check(as.matrix(net))
  dl <- xreaddl(dlfile("DL N=4 FORMAT=EDGELIST1", "LABELS EMBEDDED", "DATA:",
                       "bill jane", "bill john", "mary", "john NA"))
  bmj_check(as.matrix(dl))
})

test_that("a valued edge list with a name-only row is an edge list (rule 7)", {
  p <- csvfile("bill,jane,2", "bill,john,1", "mary,,", "jane,john,3")
  expect_message(net <- xread(p), "Read as an edgelist")
  m <- as.matrix(net)
  expect_equal(m["bill", "jane"], 2)
  expect_equal(m["jane", "john"], 3)
  expect_equal(sum(m["mary", ]), 0)
  # A non-respondent row in it, and a missing value code in the third column.
  m2 <- as.matrix(xread(csvfile("bill,jane,2", "bill,john,NA", "mary,,", "john,NA,")))
  expect_true(is.na(m2["bill", "john"]))
  expect_true(all(is.na(m2["john", c("bill", "jane", "mary")])))
})

test_that("a code as a tie value is one missing cell", {
  m <- as.matrix(xread(csvfile("bill,jane,NA", "bill,john,1", "jane,john,2")))
  expect_true(is.na(m["bill", "jane"]))
  expect_equal(sum(is.na(m)), 1)
  m2 <- as.matrix(xread(csvfile("bill,jane:NA,john", "jane,john", "john,")))
  expect_true(is.na(m2["bill", "jane"]))
  expect_equal(m2["bill", "john"], 1)
  expect_equal(sum(is.na(m2)), 1)
})

test_that("contradictory lines are errors that name the line", {
  expect_error(xread(csvfile("bill,jane,1", "jane,bill,2", "john,NA,3")),
               "line 3 \\(\"john NA 3\"\\).*non-respondent")
  expect_error(xread(csvfile("bill,jane,john", "john,NA,jane", "jane,,")),
               "line 2 \\(\"john NA jane\"\\)")
  expect_error(xread(csvfile("bill,jane", "john,NA", "john,bill")),
               "john is marked as a non-respondent")
  expect_error(xreaddl(dlfile("DL N=2 FORMAT=EDGELIST1", "LABELS EMBEDDED", "DATA:",
                              "a b", "b NA 3")),
               "data line 2 \\(\"b NA 3\"\\)")
})

test_that("na = declares other missing-value codes", {
  p <- csvfile("bill,jane,john", "mary,,", "john,-999,")
  bmj_check(as.matrix(xread(p, na = c("NA", "-999"))))
  e <- as.matrix(xread(csvfile("bill,jane,-999", "bill,john,1", "jane,john,2"), na = "-999"))
  expect_true(is.na(e["bill", "jane"]))
  v <- as.matrix(xread(csvfile("bill,jane:-999,john:2", "jane,", "john,"), na = "-999"))
  expect_true(is.na(v["bill", "jane"]))
  expect_equal(v["bill", "john"], 2)
  # In a matrix, a code is a missing cell, not a category.
  mm <- as.matrix(xread(csvfile(",a,b,c", "a,0,1,-999", "b,1,0,NA", "c,0,1,0"),
                        na = c("NA", "-999")))
  expect_true(is.na(mm["a", "c"]) && is.na(mm["b", "c"]))
  expect_equal(mm["c", "b"], 1)
})

test_that("numeric node names keep the node list reading and say so", {
  p <- csvfile("1,2,3", "2,1,", "3,,", "4,1,")
  expect_message(net <- xread(p), "could also be a valued edgelist")
  expect_equal(dim(net), c(4, 4))
  expect_message(e <- xread(p, layout = "edgelist"), NA)
  expect_equal(as.matrix(e)["1", "2"], 3)
})

test_that("xfromedgelist() and xfromnodelist() take the rules directly", {
  df <- data.frame(from = c("bill", "bill", "mary", "john"),
                   to = c("jane", "john", NA, NA))
  # From read.csv() an NA arrives as NA, and a blank as "".
  df$to[3] <- ""
  expect_message(net <- xfromedgelist(df), "non-respondent: john")
  bmj_check(as.matrix(net))
  nl <- data.frame(ego = c("bill", "mary", "john"), a1 = c("jane", "", "NA"),
                   a2 = c("john", "", ""))
  expect_message(bmj_check(as.matrix(xfromnodelist(nl))), "non-respondent")
  # Undirected: a tie reported by one side stands, a non-respondent's other
  # cells stay missing.
  u <- as.matrix(suppressMessages(xfromnodelist(nl, directed = FALSE)))
  expect_equal(u["john", "bill"], 1)
  expect_true(is.na(u["john", "mary"]))
})

test_that("labels = FALSE reads an unlabelled square grid as a matrix (5.4.1)", {
  p <- csvfile("0,1,0,1", "1,0,1,0", "0,1,0,0", "1,0,0,0")
  expect_message(net <- xread(p, labels = FALSE), "no labels")
  expect_equal(unname(as.matrix(net)),
               matrix(c(0,1,0,1, 1,0,1,0, 0,1,0,0, 1,0,0,0), 4, byrow = TRUE))
  expect_equal(rownames(as.matrix(net)), as.character(1:4))
  # Still overridable.
  e <- suppressMessages(xread(p, labels = FALSE, layout = "edgelist"))
  expect_false(identical(dim(e), c(4L, 4L)))
})

test_that("xsave() names the network, not its value, in the attributes message", {
  f <- tempfile(fileext = ".csv")
  expect_message(xsave(eies, f), "xsave\\(xattributes\\(eies\\)")
})

test_that("a space-separated .txt is refused, naming the formats xread() reads", {
  p <- tempfile(fileext = ".txt")
  writeLines(c("Bill Jane John", "Mary", "John Jane"), p)
  expect_error(xread(p), "spaces or tabs.*csv.*xlsx.*DL", class = "error")
  # A comma-separated .txt still reads, and so does a DL file under .txt.
  p2 <- tempfile(fileext = ".txt")
  writeLines(c("a,b,c", "b,a,", "c,,"), p2)
  expect_s3_class(xread(p2), "xucinet")
  p3 <- tempfile(fileext = ".txt")
  writeLines(c("DL N=3 FORMAT=NODELIST1", "LABELS EMBEDDED", "DATA:", "a b c", "b a", "c"), p3)
  expect_equal(dim(xread(p3)), c(3, 3))
})

test_that("mode= overrides the guess in both directions", {
  # Disjointness is evidence, not proof: a strict hierarchy has disjoint
  # columns and is still 1-mode, because nobody supervises themselves.
  h <- data.frame(boss = c("a", "a", "b"), sub = c("c", "d", "e"),
                  stringsAsFactors = FALSE)
  expect_equal(xfromedgelist(h)$mode, "2-mode")
  forced <- xfromedgelist(h, mode = "1-mode")
  expect_equal(forced$mode, "1-mode")
  expect_equal(dim(forced), c(5, 5))

  p <- csvfile("from,to", "a,b", "b,c", "c,a")
  expect_equal(xread(p, mode = "2-mode")$mode, "2-mode")
  expect_equal(dim(xread(p, mode = "2-mode")), c(3, 3))
})

test_that("a 2-mode edge list is never symmetrised", {
  # pmax(m, t(m)) is not even defined on a rectangle.
  p <- csvfile("actor,film", "a,f1", "b,f2")
  expect_equal(dim(xread(p, directed = FALSE)), c(2, 2))
})

# ---- DL against real UCINET files -------------------------------------------
# inst/goldens/dl holds specimens from UCINET's own Datafiles folder. Until they
# arrived the reader was only tested against fixtures written from the keyword
# table, which agree with the spec by construction. Every one of these broke it.

dlgold <- function(name) system.file("goldens", "dl", name, package = "xucinet")

test_that("a real nodelist1 with embedded labels reads", {
  net <- xreaddl(dlgold("games-nodelist1-embedded.dl"))
  expect_equal(dim(net), c(14, 14))
  # the header is "dl n 14 format = nodelist1": no equals sign after n
  expect_equal(rownames(as.matrix(net))[1], "I1")
  # I3 names nobody and must survive as an isolate rather than vanish
  expect_true("I3" %in% rownames(as.matrix(net)))
  expect_equal(sum(as.matrix(net)["I3", ]), 0)
})

test_that("a real edgelist1 with embedded labels reads", {
  net <- xreaddl(dlgold("samplike-edgelist1-embedded.dl"))
  expect_equal(dim(net), c(18, 18))
  expect_equal(rownames(as.matrix(net))[1], "ROMUL")
  expect_setequal(unique(as.vector(as.matrix(net))), c(0, 1, 2, 3))
})

test_that("a real el1 with quoted multi-word labels reads", {
  net <- xreaddl(dlgold("interaction-el1-quoted.dl"))
  # "el1" is an abbreviation of edgelist1, and the labels are quoted names with
  # spaces: splitting on whitespace made one node into two and emptied the
  # matrix. LABELS EMBEDDED also sits inside the labels block here, and counted
  # as two more nodes until it was filtered out.
  expect_equal(dim(net), c(74, 74))   # the header declares n 74
  expect_equal(rownames(as.matrix(net))[1], "Hani Hanjour")
  expect_gt(sum(as.matrix(net)), 0)
})

test_that("a DL file under a .txt extension is recognised by its first token", {
  p <- tempfile(fileext = ".txt"); on.exit(unlink(p), add = TRUE)
  writeLines(c("DL N=3", "FORMAT=FULLMATRIX", "DATA:", "0 1 1", "1 0 0", "1 0 0"), p)
  expect_equal(detect_filetype(p), "dl")
  expect_equal(unname(as.matrix(xread(p))), full3)
  # and a .txt that is not DL is still read as delimited text
  q <- tempfile(fileext = ".txt"); on.exit(unlink(q), add = TRUE)
  writeLines(c("ID,a,b", "a,0,1", "b,1,0"), q)
  expect_equal(detect_filetype(q), "csv")
})

test_that("a truncated DL file is refused with the counts that disagree", {
  # UCINET imports it silently, padding with missing values. We refuse, which
  # is the correct behaviour and a deliberate difference while the fix is
  # pending: dev/UCINET-ISSUES.md issue 1, ledger entry 1.
  expect_differs_from_ucinet(issue = 1)
  # krebs.txt in UCINET's Datafiles declares N=56, NM=5 and holds 15580 values
  # where 15680 are needed. Not shipped; this reproduces its shape.
  p <- dlfile("DL N=3, NM=2", "FORMAT=FULLMATRIX", "DATA:",
              "0 1 1", "1 0 0", "1 0 0", "0 0 1")
  expect_error(xreaddl(p), "holds 12 values, not 18")
})

# ---- xhelp (issue #10) ------------------------------------------------------

test_that("xhelp finds routines by measure name", {
  hits <- xhelp("centrality", max = 0)
  expect_true(nrow(hits) > 5)
  # every hit mentions it somewhere the search actually looks
  searched <- tolower(paste(hits$name_2, hits$name_1e, hits$topic, hits$menu,
                            hits$section))
  expect_true(all(grepl("centrality", searched)))
  expect_true("xdegree" %in% hits$name_2)
  expect_true("xbetweenness" %in% hits$name_2)
})

test_that("xhelp finds routines by UCINET menu path", {
  # The bar has to be a literal, not a regex alternation, or nearly every row
  # would match.
  hits <- xhelp("Network|Centrality|Degree", max = 0)
  expect_true("xdegree" %in% hits$name_2)
  expect_lt(nrow(hits), 10)
})

test_that("xhelp finds routines by their first-edition name", {
  expect_true("xdegree" %in% xhelp("xDegreeCentrality", max = 0)$name_2)
})

test_that("xhelp puts a name match above a description match", {
  hits <- xhelp("density", max = 0)
  expect_equal(hits$name_2[1], "xdensity")
})

test_that("xhelp survives a typo", {
  expect_true("xbetweenness" %in% xhelp("betweeness", max = 0)$name_2)
})

test_that("xhelp marks unwritten routines as planned, from what exists now", {
  # Both halves are found rather than named. This test used to assert that
  # xdensitybygroups did not exist, and broke the day it did - the same trap
  # the alias test warns about. What matters is that `exists` tracks the
  # namespace, not which routine happens to be missing this week.
  hits <- xhelp("", max = 0)
  expect_true(any(hits$exists))
  written <- hits$name_2[hits$exists][1]
  expect_true(exists(sub("[(,].*$", "", trimws(written)),
                     envir = asNamespace("xucinet"), mode = "function"))

  missing <- hits[!hits$exists, ]
  skip_if(nrow(missing) == 0, "every crosswalk routine now exists")
  fn <- sub("[(,].*$", "", trimws(missing$name_2[1]))
  expect_false(exists(fn, envir = asNamespace("xucinet"), mode = "function"))
})

test_that("xhelp says so when nothing matches, rather than failing", {
  expect_output(xhelp("zzzznotathing"), "Nothing matches")
  expect_equal(nrow(suppressWarnings(xhelp("zzzznotathing"))), 0)
})

test_that("the shipped crosswalk table has what the vignette needs", {
  p <- system.file("extdata", "crosswalk-routines.csv", package = "xucinet")
  expect_true(nzchar(p))
  tbl <- utils::read.csv(p, stringsAsFactors = FALSE)
  expect_true(all(c("chapter", "section", "topic", "menu", "name_1e",
                    "name_2", "name_2_raw", "signature") %in% names(tbl)))
  expect_gt(nrow(tbl), 50)
  # status is not stored: it would start lying the day a routine landed
  expect_false("status" %in% names(tbl))
})

test_that("a code among alters gets one message, wherever it stands", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("bill,jane", "mary,jane,NA"), f)
  expect_error(xread(f, layout = "nodelist"),
               "line 2 (\"mary jane NA\"): a missing-value code cannot stand among alters",
               fixed = TRUE)
  writeLines(c("bill,jane", "john,NA,jane"), f)
  expect_error(xread(f, layout = "nodelist"), "use an edgelist row")
})

test_that("a node named like a code in another case is kept, with a note", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("bill,jane", "john,na", "mary,Na,bill"), f)
  expect_message(net <- xread(f, layout = "nodelist"),
                 "A node is named \"na\"; if it was meant as a missing value, type NA.")
  expect_true(all(c("na", "Na") %in% rownames(as.matrix(net))))
  expect_false(anyNA(as.matrix(net)))
  writeLines(c("bill,jane,1", "john,na"), f)
  expect_message(xread(f, layout = "edgelist"), "A node is named \"na\"")
  d <- tempfile(fileext = ".dl")
  writeLines(c("dl n=3 format=nodelist1", "labels embedded", "data:", "bill jane", "john Na"), d)
  expect_message(xread(d), "A node is named \"Na\"")
  writeLines(c("bill,jane", "john,NA"), f)
  expect_no_message(suppressMessages(xread(f, layout = "nodelist")), message = "A node is named")
})

test_that("a non-respondent with ties elsewhere: the error names both lines", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("john,jane", "john,NA"), f)
  expect_error(xread(f, layout = "edgelist"), paste0(
    "line 2 (\"john NA\"): john is marked as a non-respondent here but has ties of their ",
    "own on line 1 (\"john jane\")."), fixed = TRUE)
  writeLines(c("bill,jane", "john,NA", "john,mary"), f)
  expect_error(xread(f, layout = "nodelist"), paste0(
    "line 2 (\"john NA\"): john is marked as a non-respondent here but names alters on ",
    "line 3 (\"john mary\")."), fixed = TRUE)
  d <- tempfile(fileext = ".dl")
  writeLines(c("dl n=2 format=edgelist1", "labels embedded", "data:", "john jane", "john NA"), d)
  expect_error(xread(d), "has ties of their own on data line 1 (\"john jane\")", fixed = TRUE)
})

test_that("a two-column file read as an edgelist mentions layout = \"attributes\"", {
  f <- tempfile(fileext = ".csv")
  writeLines(c("Name,Department", "Ross,Sales", "Rachel,IT", "Monica,IT"), f)
  expect_message(xread(f), "layout = \"attributes\" reads it as a table of node attributes")
  a <- suppressMessages(xread(f, layout = "attributes"))
  expect_equal(a["Rachel", "Department"], "IT")
  writeLines(c("bill,jane,1", "jane,john,2"), f)
  expect_message(xread(f), "reads it another way.", fixed = TRUE)
  msgs <- character(0)
  withCallingHandlers(xread(f), message = function(m) {
    msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage")
  })
  expect_false(any(grepl("attributes", msgs)))
})
