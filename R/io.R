#' Read a network from a file
#'
#' One importer for every file type the book uses. The *file type* (the
#' container) is detected from the extension; the *layout* (how the data are
#' arranged inside it) is detected from the shape of what is read. Both can be
#' overridden.
#'
#' @param file Path to the file. For UCINET datasets give either the `.##h` file
#'   or the name without extension.
#' @param filetype One of `"ucinet"` (`.##h`/`.##d`), `"uci"` (JSON), `"dl"`,
#'   `"csv"`, `"xlsx"`, `"vna"`; `NULL` detects from the extension.
#' @param layout One of `"matrix"`, `"edgelist"`, `"nodelist"`, `"attributes"`;
#'   `NULL` detects from the shape of the data (only relevant for csv/xlsx). A
#'   nodes-by-variables table is read as `"attributes"` when a column holds
#'   text, when it has one column, or when its values are not all 0/1 and
#'   fewer than half are zero; otherwise a table whose column labels are not
#'   its row labels is a 2-mode network. A message says which was chosen.
#' @param sheet Sheet name or number for `.xlsx` files.
#' @param labels Logical; does the first row/column hold node labels? (csv/xlsx)
#' @param directed,mode,title Passed to [as_xucinet()].
#' @param duplicates For an edge list, what to do when the same pair is listed
#'   more than once. See [xfromedgelist()]; `"sum"` by default.
#' @param na The codes that mean a missing value, like `read.csv()`'s
#'   `na.strings`: `"NA"` by default, `na = c("NA", "-999")` to add one. In a
#'   matrix or attribute table a code is a missing cell. In an edge list or node
#'   list, a name followed by a code is a non-respondent (its row of the matrix
#'   is missing), and a code as a tie value (`bill,jane,NA`, `jane:NA`) is one
#'   missing tie; a row with only a name is a node that named no one. See
#'   [xfromedgelist()] and [xfromnodelist()].
#' @param ... Reserved.
#' @return An `xucinet` object; for an attribute table, a data frame keyed by
#'   node label (text columns stay text), to give to [xaddattributes()] or as
#'   `data =`.
#' @section Shipped datasets:
#' If `file` names no file on disk but does name one of the datasets the package
#' ships, that dataset is used. So `xdensity("campnet")` works the way the
#' UCINET command line does, without a `data(campnet)` first. A real file always
#' wins over a dataset of the same name.
#' @export
xread <- function(file, filetype = NULL, layout = NULL, sheet = 1, labels = TRUE,
                  directed = NULL, mode = NULL, title = NULL,
                  duplicates = c("sum", "last", "error"), na = "NA", ...) {
  duplicates <- match.arg(duplicates)
  if (is.null(filetype)) {
    shipped <- shipped_dataset(file)
    if (!is.null(shipped)) {
      return(as_xucinet(shipped, directed = directed, mode = mode, title = title))
    }
    filetype <- detect_filetype(file)
  }
  filetype <- match.arg(tolower(filetype), c("ucinet", "uci", "dl", "csv", "xlsx", "vna"))
  # These carry their own labels, shape and title, so they do not go through the
  # layout detection below.
  if (filetype == "ucinet") {
    return(xreaducinet(file, directed = directed, mode = mode, title = title))
  }
  if (filetype == "uci") {
    return(xreaduci(file, directed = directed, mode = mode, title = title))
  }
  if (filetype == "dl") {
    return(xreaddl(file, directed = directed, mode = mode, title = title, na = na))
  }
  if (filetype == "vna") {
    return(xreadvna(file, directed = directed, mode = mode, title = title))
  }
  if (is.null(title)) title <- tools::file_path_sans_ext(basename(file))
  g <- switch(filetype,
    csv  = read_delim_raw(file),
    xlsx = read_xlsx_grid(file, sheet)
  )
  check_whitespace_txt(g, file)
  # Missing-value codes are text in the grid. For detecting the layout they
  # stand in as a number, so that "john,NA" does not make a column look like
  # names; a matrix or attribute table then gets them as blanks (missing); the
  # list readers get them as they are, because there "john NA" means a
  # non-respondent rather than a missing alter.
  na_cell <- matrix(g %in% na, nrow(g), ncol(g))
  gd <- g
  gd[na_cell] <- "0"
  # For the header, a code is a blank: "john,NA" under "bill,jane,john" must
  # not make column 2 look like a column of numbers with a name on top.
  gh <- g
  gh[na_cell] <- ""
  has_header <- if (is.null(labels) || isTRUE(labels)) detect_header(gh) else FALSE
  # labels = FALSE is what ASN 2e 5.4.1 tells a reader to add for a matrix with
  # no labels. A square grid of numbers is then that matrix: detection alone
  # would see repeated 0s and 1s in its first two columns and call it an edge
  # list.
  if (is.null(layout) && isFALSE(labels) && nrow(g) == ncol(g) && is_numericish(gd)) {
    layout <- "matrix"
    message("Read as an adjacency matrix with no labels; the nodes are numbered. ",
            "layout = \"edgelist\" reads it as an edgelist.")
  }
  if (is.null(layout)) {
    layout <- detect_layout_grid(gd, has_header)
    ambiguous <- isTRUE(attr(layout, "ambiguous"))
    layout <- as.vector(layout)
    if (layout == "matrix" && is_attribute_grid(gd, has_header)) {
      layout <- "attributes"
      message("Read as an attribute table: ", nrow(g) - 1L, " nodes by ", ncol(g) - 1L,
              if (ncol(g) == 2L) " variable" else " variables",
              ". layout = \"matrix\" reads it as a 2-mode network.")
    } else if (layout == "matrix" && has_header &&
               !length(intersect(g[-1, 1], g[1, -1])) && ncol(g) > 2L) {
      message("Read as a 2-mode network. layout = \"attributes\" reads it as an attribute table.")
    } else if (ambiguous) {
      message("Read as a nodelist. The node names are numbers, so it could also be a valued ",
              "edgelist; layout = \"edgelist\" reads it as one.")
    } else {
      others <- setdiff(c("matrix", "edgelist", "nodelist"), layout)
      # A name and one attribute (Name, Department) has an edgelist's shape;
      # nothing in the data tells the two apart, so say how to get the table
      # (Steve, 6 Dec 2026, from the ch05 text).
      attr_hint <- layout == "edgelist" && ncol(g) == 2L
      message("Read as ", switch(layout, matrix = "an adjacency matrix",
                                 edgelist = "an edgelist", nodelist = "a nodelist"),
              "; layout = \"", others[1], "\" or \"", others[2],
              "\" reads it another way",
              if (attr_hint) ", and layout = \"attributes\" reads it as a table of node attributes",
              ".")
    }
  }
  layout <- match.arg(tolower(layout), c("matrix", "edgelist", "nodelist", "attributes"))
  if (layout %in% c("matrix", "attributes")) g[na_cell] <- ""
  if (layout == "attributes") return(grid_to_attributes(g, has_header))
  switch(layout,
    matrix   = as_xucinet(grid_to_matrix(g, has_header), directed = directed,
                          mode = mode, title = title),
    edgelist = xfromedgelist(grid_to_edgelist(g, has_header), directed = directed,
                             duplicates = duplicates, mode = mode, title = title, na = na),
    nodelist = xfromnodelist(grid_to_nodelist(g, has_header), directed = directed,
                             mode = mode, title = title, na = na)
  )
}

# A .txt that is not DL is read as comma-separated. One separated by spaces or
# tabs comes back as a single column of whole lines, which is no network: say
# so rather than return it. ASN 2e 5.4 lists the formats xread() reads, and
# whitespace-separated text is not one of them (valued-nodelist prompt, 5 Dec
# 2026); DL is the text format for a node list typed by hand.
check_whitespace_txt <- function(g, file) {
  if (tolower(tools::file_ext(file)) != "txt" || ncol(g) != 1L) return(invisible())
  if (!any(grepl("\\S\\s+\\S", g[, 1]))) return(invisible())
  stop("'", basename(file), "' is separated by spaces or tabs, which xread() does not read.\n",
       "  xread() reads .csv and .xlsx spreadsheets, UCINET datasets (.##h), DL files\n",
       "  (.dl, or .txt starting with DL), VNA (.vna) and .uci files. Save it as .csv,\n",
       "  or make it a DL file by adding a header such as\n",
       "    DL N=6 FORMAT=NODELIST1\n    LABELS EMBEDDED\n    DATA:", call. = FALSE)
}

detect_filetype <- function(file) {
  # tools::file_ext() only matches alphanumeric extensions, so it never sees
  # "##h"; test for UCINET's pair by hand before falling back to it.
  if (is_ucinet_path(file)) return("ucinet")
  if (file.exists(paste0(file, ".##h")) || file.exists(paste0(file, ".##H"))) {
    return("ucinet")
  }
  ext <- tolower(tools::file_ext(file))
  if (ext == "") stop("Cannot detect the file type of '", file, "'; give filetype=.", call. = FALSE)
  # UCINET's own datasets ship DL files under .txt, so the extension alone
  # cannot decide: look at the first token instead. Every DL file starts with
  # one, which is the only thing the format guarantees.
  if (ext == "txt" && looks_like_dl(file)) return("dl")
  switch(ext, csv = "csv", txt = "csv", xlsx = "xlsx", xls = "xlsx", uci = "uci",
         json = "uci", dl = "dl", vna = "vna",
         stop("Unrecognised extension '.", ext, "'; give filetype=.", call. = FALSE))
}

# A data frame read from csv/xlsx: square numeric with matching names -> matrix;
# 2-3 columns with many rows -> edgelist; otherwise nodelist.
detect_layout <- function(df) {
  numeric_cols <- vapply(df, is.numeric, logical(1))
  if (ncol(df) >= 3 && all(numeric_cols) && nrow(df) == ncol(df)) return("matrix")
  if (ncol(df) %in% 2:3) return("edgelist")
  if (all(numeric_cols) && nrow(df) == ncol(df)) return("matrix")
  "nodelist"
}

# The UCINET command line takes a dataset name, so xdensity("campnet") should
# too. Only consulted when nothing of that name exists on disk: a real file
# always wins. Dataset names are lowercase (D3), which also keeps this from
# firing on paths.
shipped_dataset <- function(file) {
  if (!is.character(file) || length(file) != 1L) return(NULL)
  if (!grepl("^[a-z][a-z0-9_]*$", file)) return(NULL)
  if (file.exists(file) || file.exists(paste0(file, ".##h")) ||
      file.exists(paste0(file, ".##H"))) {
    return(NULL)
  }
  env <- new.env(parent = emptyenv())
  found <- tryCatch({
    suppressWarnings(utils::data(list = file, package = "xucinet", envir = env))
    exists(file, envir = env, inherits = FALSE)
  }, error = function(e) FALSE)
  if (!found) return(NULL)
  get(file, envir = env, inherits = FALSE)
}

is_ucinet_path <- function(file) {
  is.character(file) && length(file) == 1L && grepl("\\.##[hHdD]$", file)
}

# Is the first token of the file "DL"? Cheap enough to ask, and the only thing
# that separates a DL file from any other text under a .txt extension.
looks_like_dl <- function(file) {
  if (!file.exists(file)) return(FALSE)
  con <- file(file, "rt")
  on.exit(close(con))
  first <- tryCatch(readLines(con, n = 1L, warn = FALSE), error = function(e) "")
  length(first) > 0L && grepl("^\\s*dl\\b", first[1], ignore.case = TRUE)
}

# A worksheet as raw cells, so that a spreadsheet goes through exactly the same
# header and layout detection a csv does.
read_xlsx_grid <- function(file, sheet = 1) {
  need_pkg("readxl", "Reading .xlsx files")
  df <- readxl::read_excel(file, sheet = sheet, col_names = FALSE,
                           col_types = "text", .name_repair = "minimal",
                           progress = FALSE)
  g <- as_raw_grid(as.data.frame(df, stringsAsFactors = FALSE))
  # Excel keeps trailing blank rows and columns; they are not data.
  keep_col <- apply(g, 2, function(x) any(nzchar(x)))
  keep_row <- apply(g, 1, function(x) any(nzchar(x)))
  g[keep_row, keep_col, drop = FALSE]
}

#' Build a network from an edge list
#'
#' @param df A data frame with sender and receiver columns and an optional
#'   weight column.
#' @param from,to,weight Column names or positions.
#' @param directed Logical; `NULL` detects (an edge list is treated as directed
#'   unless every tie appears in both directions).
#' @param mode `"1-mode"`, `"2-mode"`, or `NULL` (default) to decide from the
#'   data: two columns sharing no values are taken to be two node sets, and
#'   the result is a rectangle rather than a square over their union. That is
#'   evidence rather than proof - a strict hierarchy has disjoint columns and
#'   is still 1-mode - so pass `mode` to settle it either way.
#' @param duplicates What to do when the same pair is listed more than once:
#'   `"sum"` (the default) adds the values up, as the chapter 5 text says;
#'   `"last"` keeps the last one, which is what the reader did before; and
#'   `"error"` refuses. The count is reported and recorded in the result's
#'   `history` attribute.
#' @param title Dataset name.
#' @param na The missing-value codes (`"NA"` by default; an `NA` in the data
#'   frame counts too). A row with only a name (receiver blank) adds a node
#'   that named no one. A name followed by a code as receiver is a
#'   non-respondent: its row of the matrix is missing (the diagonal stays 0),
#'   and ties to it from other rows are kept. A code as the value is one
#'   missing tie. A non-respondent row with a value, or a non-respondent who
#'   also has ties of their own, is an error naming the row.
#' @return An `xucinet` object.
#' @export
xfromedgelist <- function(df, from = 1, to = 2, weight = NULL, directed = NULL,
                          duplicates = c("sum", "last", "error"),
                          mode = NULL, title = NULL, na = "NA") {
  if (is.null(title)) title <- deparse1(substitute(df))
  s <- as.character(df[[from]]); r <- as.character(df[[to]])
  s[is.na(s)] <- ""
  extra <- if (is.null(weight)) setdiff(seq_along(df), c(from, to)) else weight
  # The value columns with codes turned into NA, and which cells hold anything.
  is_code <- function(x) is.na(x) | as.character(x) %in% na
  filled <- function(x) !is_code(x) & nzchar(trimws(as.character(x)))
  has_value <- if (length(extra)) {
    Reduce(`|`, lapply(extra, function(k) filled(df[[k]])))
  } else rep(FALSE, nrow(df))
  r_code <- is_code(r)
  r[is.na(r)] <- ""
  r_blank <- !r_code & !nzchar(r)
  # Rules 1, 2 and 5 of UCINET-ISSUES 46: a name alone is a node that named no
  # one; a name and a code is a non-respondent; either with a value is a
  # contradiction.
  tokens <- function(i) {
    x <- c(s[i], r[i], vapply(extra, function(k) as.character(df[[k]][i]), ""))
    x[is.na(x)] <- "NA"
    x[nzchar(x)]
  }
  offset <- (if (is.null(attr(df, "first_line"))) 1L else attr(df, "first_line")) - 1L
  for (i in which(nzchar(s) & (r_code | r_blank) & has_value)) {
    list_line_error(i + offset, tokens(i), if (r_code[i])
      "a non-respondent (a name followed by a missing-value code) cannot have a tie value."
      else "a value with no receiver.")
  }
  tie <- nzchar(s) & !r_code & !r_blank
  nonresp <- unique(s[nzchar(s) & r_code])
  clash <- intersect(nonresp, s[tie])
  if (length(clash)) {
    i <- which(s == clash[1] & r_code)[1]
    j <- which(s == clash[1] & tie)[1]
    list_line_error(i + offset, tokens(i), paste0(
      clash[1], " is marked as a non-respondent here but has ties of their own on line ",
      j + offset, " (\"", paste(tokens(j), collapse = " "), "\")."))
  }
  egos <- s[nzchar(s)]
  twomode <- detect_two_mode(egos, r[tie], mode)
  if (twomode) {
    rlab <- unique(egos); clab <- unique(r[tie])
  } else {
    rlab <- clab <- unique(c(egos, r[tie]))
  }
  as_values <- function(x) {
    x <- as.character(x)
    x[x %in% na] <- NA
    suppressWarnings(as.numeric(x))
  }
  duplicates <- match.arg(duplicates)
  dups <- 0L
  build <- function(w, rows = tie) {
    rows <- rows & tie
    m <- matrix(0, length(rlab), length(clab), dimnames = list(rlab, clab))
    si <- match(s[rows], rlab); ri <- match(r[rows], clab)
    # One linear index per edge, so that a pair listed twice is visible.
    lin <- si + (ri - 1L) * nrow(m)
    w <- if (length(w) > 1L) w[rows] else rep_len(w, length(lin))
    repeated <- sum(duplicated(lin))
    if (repeated) {
      dups <<- dups + repeated
      if (identical(duplicates, "error")) {
        bad <- unique(paste0(s[rows][duplicated(lin)], " -> ",
                             r[rows][duplicated(lin)]))
        stop(repeated, " pair", if (repeated == 1) " is" else "s are",
             " listed more than once in the edge list, and duplicates = ",
             "\"error\".\n  First: ", paste(utils::head(bad, 3), collapse = ", "),
             "\n  Use duplicates = \"sum\" to add them up, or \"last\" to keep ",
             "the last value.", call. = FALSE)
      }
    }
    if (identical(duplicates, "sum")) {
      # The ch05 text says duplicates are summed; the accumulation has to be
      # explicit, because m[idx] <- w keeps only the last value written.
      acc <- tapply(w, lin, sum)
      m[as.integer(names(acc))] <- acc
    } else {
      m[cbind(si, ri)] <- w
    }
    m
  }

  if (!length(extra)) {
    mats <- stats::setNames(list(build(1)), title)
  } else if (length(extra) == 1L &&
             !is_numericish(as.character(df[[extra]])[!is_code(df[[extra]])])) {
    # from, to, relation-name: each row says which network its tie belongs to,
    # so the column is split into one matrix per name rather than coerced to
    # numbers, which would make every cell NA.
    lab <- as.character(df[[extra]])
    lv <- unique(lab[nzchar(lab)])
    mats <- stats::setNames(lapply(lv, function(v) build(1, lab == v)), lv)
  } else {
    # Every remaining column is a relation over the same nodes: an edge list of
    # FROM, TO, PADGM, PADGB carries two networks, and taking only the first
    # would drop one without saying so.
    mats <- stats::setNames(
      lapply(extra, function(k) build(as_values(df[[k]]))),
      names(df)[extra])
  }
  # The ch05 text says duplicates are summed, so say when it happened rather
  # than let a silently doubled tie value look like data.
  mats <- lapply(mats, mark_nonrespondents, nonresp = nonresp, onemode = !twomode)
  note <- function(net) {
    net <- report_nonrespondents(net, nonresp, na, c(rlab, clab))
    if (dups) {
      message("xfromedgelist(): ", dups, " duplicated pair",
              if (dups == 1) "" else "s",
              switch(duplicates, sum = " summed", last = " overwritten"))
      attr(net, "history") <- c(
        attr(net, "history"),
        paste0(dups, " duplicated pair", if (dups == 1) "" else "s",
               switch(duplicates, sum = " summed", last = " overwritten")))
    }
    net
  }

  if (twomode) {
    # Directedness has no meaning across two node sets, and symmetrising a
    # rectangle is not defined.
    return(note(new_xucinet(if (length(mats) == 1L) mats[[1L]] else mats,
                            mode = "2-mode", directed = NA, title = title)))
  }
  if (is.null(directed)) {
    directed <- any(vapply(mats, function(m) !isTRUE(isSymmetric(unname(m))), logical(1)))
  }
  if (!directed) mats <- lapply(mats, symmetrize_known)
  note(new_xucinet(if (length(mats) == 1L) mats[[1L]] else mats,
                   mode = "1-mode", directed = directed, title = title))
}

# Two columns that share no values are almost always two node sets: actors and
# films, women and events. Almost, not always - a strict hierarchy is 1-mode and
# disjoint too, since nobody supervises themselves - so this is evidence, not
# proof, and mode= overrides it either way.
detect_two_mode <- function(s, r, mode = NULL) {
  if (!is.null(mode)) return(identical(match_mode(mode), "2-mode"))
  s <- s[nzchar(s)]; r <- r[nzchar(r)]
  length(s) > 0L && length(r) > 0L && !length(intersect(s, r))
}

#' Build a network from a node list
#'
#' A node list has one row per ego: the first column is ego, the remaining
#' columns are the alters ego names (blank or `NA` where unused).
#' In a valued node list each alter is written `alter:value` (`Joey:2`);
#' `alter:NA` or `alter:.` marks that one tie as missing, and an alter with
#' no value has value 1. Only a number, `.` or `NA` after the last colon is
#' read as a value, so a label that itself contains a colon stays a label.
#'
#' @param df A data frame.
#' @param ego Column name or position of the ego column.
#' @param directed Logical; node lists are directed by default.
#' @param mode `"1-mode"`, `"2-mode"`, or `NULL` (default) to decide from the
#'   data: two columns sharing no values are taken to be two node sets, and
#'   the result is a rectangle rather than a square over their union. That is
#'   evidence rather than proof - a strict hierarchy has disjoint columns and
#'   is still 1-mode - so pass `mode` to settle it either way.
#' @param title Dataset name.
#' @param na The missing-value codes (`"NA"` by default). An ego followed by
#'   a code alone is a non-respondent: its row of the matrix is missing (the
#'   diagonal stays 0), and ties to it from other rows are kept. An ego with no
#'   alters is a node that named no one. A code anywhere else in a row
#'   (`john,NA,jane`), or a non-respondent who also names alters on another
#'   row, is an error naming the row; one missing tie is written `alter:NA`.
#' @return An `xucinet` object.
#' @export
xfromnodelist <- function(df, ego = 1, directed = TRUE, mode = NULL, title = NULL,
                          na = "NA") {
  if (is.null(title)) title <- deparse1(substitute(df))
  # NULL means "not specified", which xread() passes whenever the caller has not
  # said. A node list is directed by default: ego names its alters, and the
  # alters were not asked.
  if (is.null(directed)) directed <- TRUE
  ego <- if (is.character(ego)) match(ego, names(df)) else ego
  cells <- vapply(df, function(x) { x <- as.character(x); x[is.na(x)] <- ""; trimws(x) },
                  character(nrow(df)))
  cells <- matrix(cells, nrow(df))
  rows <- lapply(seq_len(nrow(cells)), function(i) {
    alt <- cells[i, -ego]
    c(cells[i, ego], alt[nzchar(alt)])
  })
  line <- seq_along(rows) +
    (if (is.null(attr(df, "first_line"))) 1L else attr(df, "first_line")) - 1L
  keep <- nzchar(vapply(rows, `[`, character(1), 1))
  p <- nodelist_pairs(rows[keep], na = na, line = line[keep])
  egos <- unique(p$egos)

  # Egos naming a set nobody in it belongs to - women naming events - is 2-mode.
  if (detect_two_mode(egos, p$r, mode)) {
    m <- matrix(0, length(egos), length(unique(p$r)), dimnames = list(egos, unique(p$r)))
    if (length(p$s)) m[cbind(p$s, p$r)] <- p$v
    m <- mark_nonrespondents(m, p$nonresp, onemode = FALSE)
    return(report_nonrespondents(new_xucinet(m, mode = "2-mode", directed = NA,
                                             title = title), p$nonresp, na, dimnames(m)))
  }
  # Egos with no alters stay as isolates.
  nodes <- unique(c(egos, p$r))
  m <- matrix(0, length(nodes), length(nodes), dimnames = list(nodes, nodes))
  if (length(p$s)) m[cbind(p$s, p$r)] <- p$v
  m <- mark_nonrespondents(m, p$nonresp)
  if (!directed) m <- symmetrize_known(m)
  report_nonrespondents(new_xucinet(m, mode = "1-mode", directed = directed, title = title),
                        p$nonresp, na, rownames(m))
}

#' Save a network, or a table of attributes, to a file
#'
#' Networks and attribute tables can each be saved on their own.
#'
#' * A network goes to any of the formats. A `.##h` (UCINET) or `.csv` file
#'   holds the network alone; when the network carries attributes, a message
#'   says how to save them too. A `.uci` or `.vna` file holds both, unless
#'   `attributes = FALSE`.
#' * An Excel file (`.xlsx`, needs the writexl package) has one sheet per
#'   relation, each the adjacency matrix with the node labels in the first
#'   row and column, which [xread()] reads back (`sheet =` picks a relation).
#'   The network's attributes, if any, go in a sheet named `attributes`,
#'   unless `attributes = FALSE`. Missing ties are blank cells.
#' * A data frame of attributes keyed by node label (such as
#'   `xattributes(net)`), or a node-level result (its node table), is saved as
#'   an attribute table: `.##h` as a UCINET attribute dataset (nodes by
#'   variables, numbers only, so a text column is coded 1, 2, ... with a
#'   message saying how), `.csv` as a table, `.xlsx` as a workbook with one
#'   sheet, `attributes`.
#'
#' @param net A network (any accepted form), a data frame of attributes, or a
#'   node-level result.
#' @param file Output path. The extension sets the file type unless `filetype`
#'   is given; `.uci` is the default for a network, `.csv` for a table.
#' @param filetype One of `"uci"`, `"ucinet"`, `"dl"`, `"csv"`, `"xlsx"`, `"vna"`.
#' @param attributes For `.uci`, `.vna` and `.xlsx`: save the network's attributes with
#'   it (the default) or not.
#' @param ... Reserved.
#' @return `file`, invisibly.
#' @examples
#' f <- tempfile(fileext = ".##h")
#' xsave(xattributes(eies), f)            # the attributes on their own
#' head(xread(f))
#' @export
xsave <- function(net, file, filetype = NULL, attributes = TRUE, ...) {
  # Taken before net is reassigned below, which would make it the value.
  net_expr <- deparse1(substitute(net))
  table <- if (inherits(net, "xucinet_output")) {
    tbl <- .subset2(net, "nodes")
    if (!is.data.frame(tbl)) {
      stop("this result has no node table to save; save its parts with write.csv().", call. = FALSE)
    }
    class(tbl) <- "data.frame"            # keeps the row names (node labels)
    if ("node" %in% names(tbl)) { rownames(tbl) <- tbl$node; tbl$node <- NULL }
    tbl
  } else if (is.data.frame(net)) net else NULL
  if (!is.null(table)) return(invisible(save_attribute_table(table, file, filetype,
                                                              net_expr)))
  net <- as_xucinet(net)
  if (is.null(filetype)) {
    if (is_ucinet_path(file)) {
      filetype <- "ucinet"
    } else {
      ext <- tolower(tools::file_ext(file))
      filetype <- if (ext == "") "uci" else detect_filetype(file)
      if (ext == "") file <- paste0(file, ".uci")
    }
  }
  filetype <- match.arg(tolower(filetype), c("uci", "ucinet", "dl", "csv", "xlsx", "vna"))
  if (isFALSE(attributes)) net$attributes <- NULL
  if (filetype == "xlsx") return(invisible(xsavexlsx(net, file)))
  if (!is.null(net$attributes) && filetype %in% c("ucinet", "csv", "dl")) {
    stem <- sub("([.]##[hHdD]|[.][A-Za-z]+)$", "", file)
    ext <- if (filetype == "ucinet") ".##h" else ".csv"
    message("The network carries attributes, which a ", if (filetype == "ucinet") "##h" else filetype,
            " file of the network has no room for. Save them with xsave(xattributes(",
            net_expr, "), \"", basename(stem), "_attr", ext, "\").")
  }
  switch(filetype,
    csv    = utils::write.csv(as.matrix(net), file),
    uci    = return(invisible(xsaveuci(net, file, ...))),
    ucinet = return(invisible(xsaveucinet(net, file, ...))),
    dl     = return(invisible(xsavedl(net, file, ...))),
    vna    = return(invisible(xsavevna(net, file, ...))),
    stop("xsave() for filetype '", filetype, "' is not implemented yet (Phase 0).", call. = FALSE)
  )
  invisible(file)
}

# A network to an Excel workbook (#76; ASN 2e 5.7.2): one sheet per relation,
# each the adjacency matrix with the node labels in the first column and the
# first row - the layout xread() reads back as a matrix - and, when the network
# carries attributes, a sheet "attributes" with the table. Missing ties are
# blank cells, which xread() reads as missing. writexl is in Suggests.
xsavexlsx <- function(net, file) {
  d <- net$data
  mats <- if (is.list(d)) d else list(d)
  nm <- if (is.list(d)) names(d) else net$title
  if (is.null(nm) || length(nm) != length(mats)) nm <- paste0("relation", seq_along(mats))
  nm[is.na(nm) | !nzchar(nm)] <- "network"
  if (max(vapply(mats, ncol, integer(1))) + 1L > 16384L ||
      max(vapply(mats, nrow, integer(1))) + 1L > 1048576L) {
    stop("the network is too large for an Excel sheet (16,384 columns); save it as .csv, ",
         ".uci or .##h.", call. = FALSE)
  }
  sheets <- lapply(mats, matrix_sheet)
  names(sheets) <- nm
  if (!is.null(net$attributes)) sheets <- c(sheets, list(attributes = table_sheet(net$attributes)))
  names(sheets) <- excel_sheet_names(names(sheets))
  write_xlsx_sheets(sheets, file)
  if (!is.null(net$attributes)) {
    message("The attributes are in the sheet \"", names(sheets)[length(sheets)],
            "\"; read them with xread(\"", basename(file), "\", sheet = \"",
            names(sheets)[length(sheets)], "\", layout = \"attributes\").")
  }
  file
}

# A matrix as a sheet: a first column of row labels under an empty corner,
# as utils::write.csv() writes it.
matrix_sheet <- function(m) {
  rn <- rownames(m); cn <- colnames(m)
  if (is.null(rn)) rn <- as.character(seq_len(nrow(m)))
  if (is.null(cn)) cn <- as.character(seq_len(ncol(m)))
  df <- as.data.frame(unclass(m), stringsAsFactors = FALSE, optional = TRUE)
  names(df) <- cn
  out <- cbind(data.frame(rn, stringsAsFactors = FALSE), df)
  names(out) <- c("", cn)
  out
}

# An attribute table as a sheet: node labels in the first column, factors as text.
table_sheet <- function(tbl) {
  tbl <- as.data.frame(tbl, check.names = FALSE, optional = TRUE)
  for (j in seq_along(tbl)) if (is.factor(tbl[[j]])) tbl[[j]] <- as.character(tbl[[j]])
  out <- cbind(data.frame(rownames(tbl), stringsAsFactors = FALSE), tbl)
  names(out) <- c("", names(tbl))
  out
}

# Excel's rules for sheet names: at most 31 characters, none of []:*?/\, unique
# without regard to case.
excel_sheet_names <- function(x) {
  x <- substr(gsub("[\\[\\]:*?/\\\\]", "_", x, perl = TRUE), 1L, 31L)
  x[!nzchar(x)] <- "sheet"
  low <- tolower(x)
  for (i in seq_along(x)[duplicated(low)]) {
    k <- 2L
    repeat {
      cand <- paste0(substr(x[i], 1L, 31L - nchar(k) - 1L), "_", k)
      if (!tolower(cand) %in% low) break
      k <- k + 1L
    }
    x[i] <- cand; low[i] <- tolower(cand)
  }
  x
}

write_xlsx_sheets <- function(sheets, file) {
  need_pkg("writexl", "Saving .xlsx files")
  writexl::write_xlsx(sheets, file, col_names = TRUE, format_headers = FALSE)
  invisible(file)
}

# An attribute table to file (A5h; the bug of 5 Dec 2026, #68: a data frame
# used to go through as_xucinet() and be written as an edge list). .##h is a
# UCINET attribute dataset - a rectangular matrix, nodes by variables - so text
# columns are coded as UCINET codes them; .csv is the table as it is.
save_attribute_table <- function(tbl, file, filetype, what) {
  if (is.null(filetype)) {
    filetype <- if (is_ucinet_path(file)) "ucinet" else {
      ext <- tolower(tools::file_ext(file))
      if (ext == "") { file <- paste0(file, ".csv"); "csv" } else detect_filetype(file)
    }
  }
  filetype <- match.arg(tolower(filetype), c("uci", "ucinet", "dl", "csv", "xlsx", "vna"))
  if (filetype == "xlsx") {
    write_xlsx_sheets(list(attributes = table_sheet(tbl)), file)
    return(file)
  }
  if (!filetype %in% c("ucinet", "csv")) {
    stop("an attribute table is saved as a UCINET dataset (.##h), a .csv or an .xlsx file; ",
         "to save it with its network, attach it (xaddattributes()) and save the network as .uci or .vna.",
         call. = FALSE)
  }
  tbl <- as.data.frame(tbl, check.names = FALSE, optional = TRUE)
  if (filetype == "csv") {
    utils::write.csv(tbl, file)
    return(file)
  }
  m <- matrix(NA_real_, nrow(tbl), ncol(tbl), dimnames = list(rownames(tbl), names(tbl)))
  for (j in seq_along(tbl)) {
    col <- tbl[[j]]
    if (is.factor(col)) col <- as.character(col)
    if (is.logical(col)) col <- as.numeric(col)
    if (is.character(col)) {
      lv <- sort(unique(col[!is.na(col)]))
      message("Column ", names(tbl)[j], " is text; coded ",
              paste(sprintf("%s=%d", lv, seq_along(lv)), collapse = ", "), ".")
      col <- match(col, lv)
    }
    m[, j] <- as.numeric(col)
  }
  title <- sub("[.]##[hH]$", "", basename(file))
  xsaveucinet(as_xucinet(m, mode = "2-mode", title = title), file)
  file
}
