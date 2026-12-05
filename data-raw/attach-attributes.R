# Attach each shipped attribute table to its network as $attributes (#62,
# attributes plan step 4). The `_attr` data frames stay the one source: this
# script reads them from data-raw/attributes/ and joins them to the networks by
# node label with xmatch(), never by position, and stops if any label fails to
# match. Since 5 Dec 2026 (A5, Steve) the `_attr` tables are no longer exported:
# a dataset carries its attributes, and data-raw/attributes/ keeps the sources.
# tests/testthat/test-attached-attributes.R checks that the two agree.
#
# The builders (make-datasets.R, make-friendship-abc.R, make-ch14-practice.R)
# source this at the end, so rebuilding any dataset re-attaches. To run it on
# its own, with the working directory at the package root:
#   source("data-raw/attach-attributes.R")

if (!"xucinet" %in% loadedNamespaces()) library(xucinet)

# network -> its attribute table. campnet covers the same 18 people as camp92
# and has no table of its own, so it gets camp92's.
attached_attributes <- list(
  callcenter     = "callcenter_attr",
  camp92         = "camp92_attr",
  campnet        = "camp92_attr",
  eies           = "eies_attr",
  friendship_abc = "friendship_abc_attr",
  hightech       = "hightech_attr",
  knecht         = "knecht_attr",
  lazega         = "lazega_attr",
  lexnet         = "lexnet_attr",
  padgett        = "padgett_attr",
  pv504          = "pv504_attr",
  wolfe_primates = "wolfe_primates_attr",
  zachary        = "zachary_attr",
  # 2-mode: cases are the rows, justices the columns
  supremecourt   = c(rows = "supremecourt_cases_attr", cols = "supremecourt_judges_attr")
)

attr_dir <- file.path("data-raw", "attributes")
load_rda <- function(nm) {
  e <- new.env()
  f <- file.path(if (grepl("_attr$", nm)) attr_dir else "data", paste0(nm, ".rda"))
  load(f, envir = e)
  e[[nm]]
}

for (nm in names(attached_attributes)) {
  tabs <- attached_attributes[[nm]]
  net <- load_rda(nm)
  net$attributes <- NULL
  labels <- function(x) unlist(dimnames(as.matrix(x)), use.names = FALSE)
  if (is.null(names(tabs))) {
    a <- load_rda(tabs)
    stopifnot(setequal(rownames(a), labels(net)))
    net$attributes <- xmatch(net, a)[[2]]
  } else {
    r <- load_rda(tabs[["rows"]])
    k <- load_rda(tabs[["cols"]])
    stopifnot(setequal(c(rownames(r), rownames(k)), labels(net)))
    mm <- xmatch(net, rows = r, cols = k)
    net$attributes <- xucinet:::stack_modes(mm$rows, mm$cols)
  }
  stopifnot(identical(rownames(net$attributes),
                      unique(labels(net))))
  assign(nm, net)
  save(list = nm, file = file.path("data", paste0(nm, ".rda")),
       compress = "xz", version = 2)
  cat(sprintf("%-15s <- %s\n", nm, paste(tabs, collapse = " + ")))
}
