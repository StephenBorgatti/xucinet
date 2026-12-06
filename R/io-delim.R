# Reading delimited text and spreadsheets, and working out what shape the data
# is in without being told.
#
# The three layouts, in UCINET's vocabulary:
#
#   matrix    labels down the first column, labels across the header, numbers
#             in the body. Includes attribute tables, which are a nodes-by-
#             variables matrix and nothing more.
#   edgelist  two columns of node names, optionally a third of values, one row
#             per tie.
#   nodelist  one row per ego: ego first, then the alters it names, padded with
#             blanks because rows are of different lengths.
#
# Detection has to work on files nobody wrote for us, so it leans on structural
# facts rather than on conventions: raggedness, whether a column is numeric,
# whether identifiers repeat, and whether the body is square.

# Read a delimited file as raw text: no header assumed, nothing coerced, ragged
# rows filled. Everything downstream decides for itself what it is looking at.
read_delim_raw <- function(file, sep = ",") {
  raw <- utils::read.table(file, sep = sep, header = FALSE, colClasses = "character",
                           fill = TRUE, quote = "\"'", comment.char = "",
                           check.names = FALSE, blank.lines.skip = TRUE,
                           na.strings = character(0), stringsAsFactors = FALSE)
  as_raw_grid(raw)
}

as_raw_grid <- function(df) {
  m <- as.matrix(df)
  m[is.na(m)] <- ""
  dimnames(m) <- NULL
  # A byte order mark rides in on the first cell of a Windows-written csv and
  # would otherwise become part of the first label.
  if (length(m)) m[1, 1] <- sub("^\ufeff", "", m[1, 1])
  trimws(m)
}

is_numericish <- function(x) {
  x <- x[nzchar(x)]
  if (!length(x)) return(TRUE)
  !anyNA(suppressWarnings(as.numeric(x)))
}

# A header row is one that names columns rather than holding data. The reliable
# sign is a column whose top cell is text and whose body is numbers; failing
# that, a stub cell, which is what people put above a column of labels. Testing
# whole rows rather than columns is not enough: an attribute table with one
# categorical column has text below the header too.
header_stubs <- c("", "id", "name", "node", "nodes", "label", "labels", "x", "v1")

detect_header <- function(g) {
  if (nrow(g) < 2L || ncol(g) < 2L) return(FALSE)
  head <- g[1, ]
  body <- g[-1, , drop = FALSE]
  named_col <- vapply(seq_len(ncol(g)), function(j) {
    # An all-blank column is vacuously "numeric", so it has to be excluded or
    # any text above the padding of a node list would look like a header.
    any(nzchar(body[, j])) && !is_numericish(head[j]) && is_numericish(body[, j])
  }, logical(1))
  if (any(named_col)) return(TRUE)
  if (tolower(head[1]) %in% header_stubs) return(TRUE)
  # An all-text file has no column of numbers to give the header away, so fall
  # back on vocabulary: "actor,film" over rows of actors and films names nothing
  # that appears in the data. Only for a full rectangle: a file with blanks is a
  # node list, whose first row is data however unfamiliar its names look.
  if (!all(nzchar(g))) return(FALSE)
  cells <- head[nzchar(head)]
  length(cells) > 0L && !any(cells %in% unique(as.vector(body)))
}

# Ragged means rows stop early: a node list names as many alters as ego has and
# leaves the rest of the row blank. An empty cell with data after it is not
# raggedness, it is a missing value, and a matrix full of those is still a
# matrix - which is what a country with an unknown GNP looked like before this
# distinction was drawn.
is_ragged <- function(body) {
  if (!nrow(body) || ncol(body) < 3L) return(FALSE)
  filled <- apply(body, 1, function(r) sum(nzchar(r)))
  last <- apply(body, 1, function(r) {
    nz <- which(nzchar(r))
    if (!length(nz)) 0L else max(nz)
  })
  no_interior_gaps <- all(filled == last)
  no_interior_gaps && any(last < ncol(body)) && stats::sd(last) > 0
}

#' @rdname xread
#' @param g A character matrix of the file's cells, as read by `read_delim_raw()`.
#' @param has_header Whether the first row of `g` is a header.
#' @keywords internal
#' @noRd
detect_layout_grid <- function(g, has_header = detect_header(g)) {
  body <- if (has_header) g[-1, , drop = FALSE] else g
  nc <- ncol(g)
  if (!nrow(body)) return("matrix")

  # A node list is ragged: ego names as many alters as it has, and the rest of
  # the row is blank. So is a valued edge list with a name-only row (an isolate
  # or a non-respondent), which is told apart by its third entries: all numbers
  # or missing-value codes (UCINET-ISSUES 46, rule 7). Missing-value codes reach
  # here as "0" (see xread()). When the node names are numbers too, both
  # readings fit; the node list is kept and the caller says so.
  if (is_ragged(body)) {
    third <- if (nc == 3L) body[, 3] else character(0)
    if (nc == 3L && any(nzchar(third)) && is_numericish(third)) {
      if (is_numericish(body[, 1:2, drop = FALSE])) {
        attr_layout <- "nodelist"
        attr(attr_layout, "ambiguous") <- TRUE
        return(attr_layout)
      }
      return("edgelist")
    }
    return("nodelist")
  }

  rest <- seq_len(nc)[-1]
  first_numeric <- is_numericish(body[, 1])
  rest_numeric <- nc > 1L && is_numericish(body[, rest, drop = FALSE])
  any_rest_numeric <- nc > 1L &&
    any(vapply(rest, function(j) is_numericish(body[, j]), logical(1)))

  # An edge list names the same nodes over and over across its first two
  # columns; an attribute table never does, because its row labels are unique
  # and share no vocabulary with its variables. That is what separates
  # FROM,TO,PADGM,PADGB - an edge list carrying two relations - from a
  # nodes-by-variables table of the same shape.
  if (nc >= 2L) {
    a <- body[, 1][nzchar(body[, 1])]
    b <- body[, 2][nzchar(body[, 2])]
    looks_like_ties <- anyDuplicated(a) > 0L || length(intersect(a, b)) > 0L
    tail_ok <- nc <= 3L || is_numericish(body[, -(1:2), drop = FALSE])
    square_matrix <- rest_numeric && nrow(body) == nc - 1L
    if (looks_like_ties && tail_ok && !square_matrix) return("edgelist")
  }

  # Labels down the side and numbers in the body: a matrix, whether it is a
  # network or an attribute table. Checked before the edge-list rule so that a
  # three-column attribute table is not mistaken for one.
  if (nc > 1L && rest_numeric && !first_numeric) return("matrix")
  # An attribute table is still a matrix when one of its variables is
  # categorical, so long as the rest are numbers and it has a header naming
  # them. A node list has no such header and no numeric columns.
  if (nc > 2L && has_header && !first_numeric && any_rest_numeric) return("matrix")
  # The same shape but with numeric row labels, which only a square body can
  # tell apart from an edge list.
  if (nc > 1L && rest_numeric && nrow(body) == nc - 1L) return("matrix")
  # No label column at all.
  if (is_numericish(body) && nrow(body) == nc) return("matrix")

  # Two or three columns where the identifiers repeat: one row per tie.
  if (nc %in% 2:3) {
    repeats <- any(duplicated(body[, 1])) || (nc > 1L && any(duplicated(body[, 2])))
    if (repeats || nrow(body) > nc) return("edgelist")
  }
  # Names rather than numbers to the right of the first column: alters.
  if (nc > 1L && !rest_numeric) return("nodelist")
  "matrix"
}

# ---- turning a grid into a network ------------------------------------------

grid_to_matrix <- function(g, has_header) {
  body <- if (has_header) g[-1, , drop = FALSE] else g
  labelled <- !is_numericish(body[, 1]) ||
    (ncol(g) > 1L && nrow(body) == ncol(g) - 1L)
  if (labelled) {
    rlab <- body[, 1]
    body <- body[, -1, drop = FALSE]
    clab <- if (has_header) g[1, -1] else NULL
  } else {
    rlab <- if (has_header) NULL else NULL
    clab <- if (has_header) g[1, ] else NULL
  }
  # A categorical column in an attribute table gets coded to numbers, which is
  # how UCINET stores one: Wolfe's primates arrive with GENDER as male/female in
  # csv and as 1/2 in the ##h file. Announced rather than done quietly, as D10
  # asks of any auto-transformation.
  m <- matrix(NA_real_, nrow(body), ncol(body))
  for (j in seq_len(ncol(body))) {
    col <- body[, j]
    if (is_numericish(col)) {
      col[!nzchar(col)] <- NA
      m[, j] <- suppressWarnings(as.numeric(col))
    } else {
      lv <- sort(unique(col[nzchar(col)]))
      m[, j] <- match(col, lv)
      nm <- if (!is.null(clab) && length(clab) == ncol(body)) clab[j] else j
      message("Column ", nm, " is categorical; coded ",
              paste(sprintf("%s=%d", lv, seq_along(lv)), collapse = ", "), ".")
    }
  }
  if (!is.null(rlab) && length(rlab) == nrow(m)) rownames(m) <- rlab
  if (!is.null(clab) && length(clab) == ncol(m)) colnames(m) <- clab
  m
}

# Every column is kept as text; xfromedgelist() decides which are values and
# which are relation names, because that depends on what is in them.
grid_to_edgelist <- function(g, has_header) {
  body <- if (has_header) g[-1, , drop = FALSE] else g
  df <- data.frame(from = body[, 1], to = body[, 2], stringsAsFactors = FALSE)
  for (j in seq_len(ncol(body))[-(1:2)]) {
    nm <- if (has_header && nzchar(g[1, j])) g[1, j] else paste0("value", j - 2L)
    df[[nm]] <- body[, j]
  }
  # So that an error can name the line of the file, not of the data.
  attr(df, "first_line") <- if (has_header) 2L else 1L
  df
}

# A valued node list writes each alter as alter:value ("Chandler Joey:2
# Monica:3 Phoebe:1", ASN 2e 5.3.3, Figure 5.9). Only a number, ".", or a
# missing-value code after the LAST colon is a value, so a label that contains
# a colon ("Dr:Who") stays a label; "." and the codes give a missing cell; an
# alter with no value gets 1. One rule for the DL nodelist formats
# (dl_nodelist()) and for spreadsheet node lists (xfromnodelist()).
alter_value_pattern <- function(na = "NA") {
  codes <- gsub("([][{}()+*^$|\\\\?.-])", "\\\\\\1", na[nzchar(na)])
  paste0("^(.+):(", paste(c("\\.", codes, "[-+]?[0-9]*\\.?[0-9]+([eE][-+]?[0-9]+)?"),
                           collapse = "|"), ")$")
}

split_alter_values <- function(x, na = "NA") {
  x <- as.character(x)
  pat <- alter_value_pattern(na)
  valued <- !is.na(x) & grepl(pat, x)
  vals <- rep(1, length(x))
  v <- sub(pat, "\\2", x[valued])
  vals[valued] <- ifelse(v %in% c(".", na), NA_real_, suppressWarnings(as.numeric(v)))
  x[valued] <- sub(pat, "\\1", x[valued])
  list(alter = x, value = vals, valued = valued)
}

# ---- non-respondents and missing ties in lists (UCINET-ISSUES 46) ------------
#
# The rules, the same for spreadsheet and DL lists (Steve, 3 Oct 2026):
#   1. A row with only a name: the node exists and names no one. Not missing.
#   2. A name followed by the missing-value code: a non-respondent. Its row is
#      missing (diagonal 0); ties to it from other rows are kept.
#   3. A code as a tie value (edge list third column, alter:NA): one missing cell.
#   4. A node that appears only as an alter: its row is 0s, as before.
#   5. Contradictory lines are errors that name the line.
#   6. The code is NA unless the caller declares others (xread(na = )).

# One error format for every contradictory line, so the reader can find it.
list_line_error <- function(i, tokens, why, where = "line") {
  stop(where, " ", i, " (\"", paste(tokens, collapse = " "), "\"): ", why, call. = FALSE)
}

# Node-list rows (each a character vector: ego, then the non-blank cells) to
# ego-alter pairs, values and non-respondents.
nodelist_pairs <- function(rows, na = "NA", where = "line", line = seq_along(rows)) {
  egos <- vapply(rows, `[`, character(1), 1)
  s <- r <- character(0)
  nonresp <- character(0)
  for (i in seq_along(rows)) {
    alt <- rows[[i]][-1]
    if (!length(alt)) next
    code <- alt %in% na
    if (code[1] && length(alt) == 1L) {
      nonresp <- c(nonresp, egos[i])
      next
    }
    if (any(code)) {
      list_line_error(line[i], rows[[i]], paste0(
        "a missing-value code cannot stand among alters. Alone after a name (\"john ",
        na[1], "\") it marks a non-respondent; to mark one tie as missing, use an edgelist ",
        "row (\"mary jane ", na[1], "\")."), where)
    }
    s <- c(s, rep(egos[i], length(alt)))
    r <- c(r, alt)
  }
  clash <- intersect(nonresp, s)
  if (length(clash)) {
    i <- which(egos == clash[1] & vapply(rows, length, integer(1)) == 2L)[1]
    j <- which(egos == clash[1] & vapply(rows, function(r) length(r) >= 2L &&
                                           !all(r[-1] %in% na), logical(1)))[1]
    list_line_error(line[i], rows[[i]], paste0(
      clash[1], " is marked as a non-respondent here but names alters on ", where, " ",
      line[j], " (\"", paste(rows[[j]], collapse = " "), "\")."), where)
  }
  av <- split_alter_values(r, na)
  list(egos = egos, s = s, r = av$alter, v = av$value, nonresp = unique(nonresp))
}

# A non-respondent's row is missing; its diagonal follows the usual rule (0).
mark_nonrespondents <- function(m, nonresp, onemode = TRUE) {
  if (!length(nonresp)) return(m)
  m[nonresp, ] <- NA
  if (onemode) m[cbind(nonresp, nonresp)] <- 0
  m
}

# Symmetrising by max when a cell may be missing: a tie reported by one side
# stands (bill names john, john did not answer: the tie is there); a 0 against
# a missing cell stays missing, since the other side might have named it.
symmetrize_known <- function(m) {
  tm <- t(m)
  out <- pmax(m, tm)
  known <- ifelse(is.na(m), tm, m)
  stands <- is.na(out) & xor(is.na(m), is.na(tm)) & !is.na(known) & known > 0
  out[stands] <- known[stands]
  dimnames(out) <- dimnames(m)
  out
}

# Codes match exactly, as in read.csv(): "na" and "Na" are names (Na is a
# surname). A node with such a name gets a note, so that a code typed in the
# wrong case is noticed rather than read silently as a person (Steve, 6 Dec 2026).
code_lookalikes <- function(labels, na = "NA") {
  labels <- unique(as.character(unlist(labels)))
  hit <- labels[!labels %in% na & tolower(labels) %in% tolower(na)]
  vapply(hit, function(h) paste0(
    "A node is named \"", h, "\"; if it was meant as a missing value, type ",
    na[tolower(na) == tolower(h)][1], "."), character(1), USE.NAMES = FALSE)
}

report_nonrespondents <- function(net, nonresp, na = "NA", labels = NULL) {
  for (msg in code_lookalikes(labels, na)) {
    message(msg)
    attr(net, "history") <- c(attr(net, "history"), msg)
  }
  if (!length(nonresp)) return(net)
  msg <- paste0(length(nonresp), if (length(nonresp) == 1L) " node" else " nodes",
                " coded as non-respondent", if (length(nonresp) == 1L) "" else "s", ": ",
                paste(nonresp, collapse = ", "), ".")
  message(msg)
  attr(net, "history") <- c(attr(net, "history"), msg)
  net
}

grid_to_nodelist <- function(g, has_header) {
  body <- if (has_header) g[-1, , drop = FALSE] else g
  df <- as.data.frame(body, stringsAsFactors = FALSE)
  attr(df, "first_line") <- if (has_header) 2L else 1L
  df
}

# ---- attribute tables (A5f, Steve 5 Dec 2026) --------------------------------
#
# A nodes-by-variables table and a 2-mode network have the same shape: labels
# down the side, labels across the top that are not the same labels, numbers in
# the body. The structure alone cannot always tell them apart, so the rule leans
# on what each usually holds. An attribute table when there is a header, the
# row labels are unique, the column labels share none with the row labels, and
#   - a column holds text (a categorical variable; a network holds numbers), or
#   - there is only one column, or
#   - the values are not all 0/1 and fewer than half of them are zero (a
#     network's cells are mostly zero, or 0/1; an attribute table's are not).
# Otherwise a 2-mode network. xread() says which it chose and how to ask for
# the other (layout = "attributes" or "matrix").
is_attribute_grid <- function(g, has_header) {
  if (!has_header || ncol(g) < 2L || nrow(g) < 2L) return(FALSE)
  body <- g[-1, , drop = FALSE]
  rlab <- body[, 1]
  clab <- g[1, -1]
  if (anyDuplicated(rlab) || !all(nzchar(rlab))) return(FALSE)
  if (length(intersect(rlab, clab))) return(FALSE)
  vals <- body[, -1, drop = FALSE]
  text <- !vapply(seq_len(ncol(vals)), function(j) is_numericish(vals[, j]), logical(1))
  if (any(text)) return(TRUE)
  if (ncol(vals) == 1L) return(TRUE)
  x <- suppressWarnings(as.numeric(vals))
  x <- x[!is.na(x)]
  if (!length(x) || all(x %in% c(0, 1))) return(FALSE)
  mean(x == 0) < 0.5
}

# The table as a data frame keyed by node label: numbers as numbers, text kept
# as text (not coded, as a network's categorical column is), blanks NA.
grid_to_attributes <- function(g, has_header) {
  body <- if (has_header) g[-1, , drop = FALSE] else g
  clab <- if (has_header) g[1, -1] else paste0("V", seq_len(ncol(g) - 1L))
  out <- data.frame(row.names = body[, 1])
  for (j in seq_len(ncol(body))[-1]) {
    col <- body[, j]
    col[!nzchar(col)] <- NA
    out[[clab[j - 1L]]] <- if (is_numericish(col[!is.na(col)])) suppressWarnings(as.numeric(col)) else col
  }
  out
}
