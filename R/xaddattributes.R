# A dataset carries its node attributes (A5, Steve 5 Dec 2026; supersedes the
# 19 Nov 2026 <name>_attr convention). The table is `$attributes`, a data frame
# keyed by node label (#62); these are the user's ways to reach and change it.

# ---- $ on a network -----------------------------------------------------------
#
# `eies$discipline` finds the attribute column, ignoring case, as `$` on a
# report finds a node-table column. The network's own slots (data, mode,
# directed, title, notes, attributes) share the `$` namespace, and the stacked
# table of a 2-mode network has a column called `mode`. The decision (SPEC,
# A5c): for the user, an attribute column takes priority over a slot of the same
# name; code inside xucinet always gets the slot. The two are told apart by the
# environment the call comes from, so the package's own code, which reads
# net$data and net$mode in some two hundred places, needs no change, and a user
# who has an attribute called "mode" gets it with net$mode.

#' Take an attribute of a network, or a part of it
#'
#' `net$discipline` is the attribute column `discipline` of the table the
#' network carries (see [xattributes()]), matched ignoring case, named by node
#' label so that it can be passed to [xplot()] or matched to another table. An
#' attribute takes priority over the network's own parts of the same name
#' (`data`, `mode`, `directed`, `title`, `notes`, `attributes`), so on a 2-mode
#' network, whose attribute table has a `mode` column, `net$mode` is that
#' column; [xrelations()], [xattributes()] and `print(net)` give the rest.
#'
#' @param x A network.
#' @param name An attribute, or a part of the network.
#' @return The attribute column, the part, or `NULL` when there is neither.
#' @examples
#' head(zachary$club)
#' xplot(zachary, "strength", nodecolor = zachary$club)
#' @export
`$.xucinet` <- function(x, name) {
  if (!identical(topenv(parent.frame()), topenv(environment(`$.xucinet`)))) {
    att <- .subset2(x, "attributes")
    if (is.data.frame(att)) {
      i <- tryCatch(column_index(att, name), error = function(e) NA_integer_)
      if (!is.na(i)) {
        v <- .subset2(att, i)
        names(v) <- rownames(att)
        return(v)
      }
    }
  }
  .subset2(x, name, exact = FALSE)
}

#' @exportS3Method utils::.DollarNames
.DollarNames.xucinet <- function(x, pattern = "") {
  att <- .subset2(x, "attributes")
  grep(pattern, unique(c(if (is.data.frame(att)) names(att),
                         names(unclass(x)))), value = TRUE)
}

# The position of a column, by its name in any case or its heading; NA if none.
column_index <- function(tbl, name) {
  i <- match(name, names(tbl))
  if (!is.na(i)) return(i)
  j <- which(tolower(names(tbl)) == tolower(name))
  if (length(j) == 1L) return(j)
  if (length(j) > 1L) return(NA_integer_)
  match_node_column(tbl, name)
}

# ---- adding and removing attributes ------------------------------------------

#' Add attributes to a network, or remove them
#'
#' `xaddattributes()` puts the columns of a table on the network's own
#' attribute table (see [xattributes()]), matching rows to nodes by label. The
#' table can be a data frame keyed by node label, a node-level result such as
#' [xcentrality()] (its node table), or a named vector (one column, named after
#' the argument). A column with the name of one the network already has
#' replaces it; a message lists the columns added and replaced. Nodes the table
#' lacks get `NA`; rows for labels that are not nodes are left out, with a
#' message.
#'
#' `xremoveattributes()` drops columns by name (in any case).
#'
#' @param net A network (any accepted form).
#' @param table The attributes: a data frame, a node-level result or a named
#'   vector. For a 2-mode network use `rows` and `cols` instead (either may be
#'   left out), or a table keyed by the labels of both modes.
#' @param rows,cols For a 2-mode network: the attributes of the row nodes and
#'   of the column nodes, as in [xmatch()].
#' @param by The column of `table` holding the node labels, or `"rownames"`
#'   (the default). A node-level result's `node` column is used without asking.
#' @param columns The columns to remove.
#' @return The network, with its attribute table changed.
#' @seealso [xattributes()], [xsave()] to save the table on its own.
#' @examples
#' net <- xaddattributes(campnet, xcentrality(campnet))
#' names(xattributes(net))
#' net <- xremoveattributes(net, c("indegree", "outdegree"))
#' @export
xaddattributes <- function(net, table = NULL, rows = NULL, cols = NULL, by = "rownames") {
  what <- deparse1(substitute(table))
  net <- as_xucinet(net)
  if (identical(net$mode, "2-mode") && (!is.null(rows) || !is.null(cols))) {
    m <- relation_matrices(net)[[1L]]
    new <- stack_modes(match_mode_table(rows, rownames(m), by, "rows"),
                       match_mode_table(cols, colnames(m), by, "cols"))
    new$mode <- NULL                      # the existing table has it, or it is added below
    labels <- c(rownames(m), colnames(m))
  } else {
    if (!is.null(rows) || !is.null(cols)) {
      stop("rows = and cols = are for a 2-mode network; give a 1-mode network's attributes ",
           "as table =.", call. = FALSE)
    }
    if (is.null(table)) stop("xaddattributes() needs a table of attributes.", call. = FALSE)
    labels <- if (identical(net$mode, "2-mode")) {
      m <- relation_matrices(net)[[1L]]; c(rownames(m), colnames(m))
    } else rownames(as.matrix(net))
    tbl <- attribute_input(table, what)
    if (inherits(table, "xucinet_output") && "node" %in% names(tbl)) by <- "node"
    have <- dataset_labels(tbl, by)
    if (!any(labels %in% have)) {
      stop("none of the table's labels is a node of the network.\n",
           "  The table has: ", paste(utils::head(have, 4), collapse = ", "),
           "\n  The network has: ", paste(utils::head(labels, 4), collapse = ", "),
           call. = FALSE)
    }
    dropped <- sum(!have %in% labels)
    if (dropped) {
      message("xaddattributes(): ", dropped, " row", if (dropped == 1) "" else "s",
              " of the table matched no node and ", if (dropped == 1) "was" else "were",
              " left out.")
    }
    new <- match_one(tbl, labels, by, NA)
    if (!identical(by, "rownames")) new[[by]] <- NULL
  }
  old <- net$attributes
  if (is.null(old)) {
    old <- data.frame(row.names = labels)
    if (identical(net$mode, "2-mode")) {
      old$mode <- rep(c("row", "col"), c(nrow(relation_matrices(net)[[1L]]),
                                         ncol(relation_matrices(net)[[1L]])))
    }
  } else {
    old <- old[match(labels, rownames(old)), , drop = FALSE]
    rownames(old) <- labels
  }
  heads <- attr(old, "headings")
  added <- replaced <- character(0)
  for (nm in names(new)) {
    i <- which(tolower(names(old)) == tolower(nm))
    if (length(i)) {
      old[[i[1]]] <- new[[nm]]
      names(old)[i[1]] <- nm
      replaced <- c(replaced, nm)
    } else {
      old[[nm]] <- new[[nm]]
      added <- c(added, nm)
    }
  }
  message("xaddattributes(): ",
          if (length(added)) paste0("added ", paste(added, collapse = ", ")),
          if (length(added) && length(replaced)) "; ",
          if (length(replaced)) paste0("replaced ", paste(replaced, collapse = ", ")),
          if (!length(added) && !length(replaced)) "nothing to add", ".")
  if (!is.null(heads)) attr(old, "headings") <- heads[intersect(names(heads), names(old))]
  if (!inherits(old, "xucinet_nodes")) class(old) <- c("xucinet_nodes", class(old))
  net$attributes <- old
  net
}

#' @rdname xaddattributes
#' @export
xremoveattributes <- function(net, columns) {
  net <- as_xucinet(net)
  att <- net$attributes
  if (is.null(att)) stop("the network carries no attributes.", call. = FALSE)
  i <- match(tolower(columns), tolower(names(att)))
  if (anyNA(i)) {
    stop("no attribute called \"", columns[is.na(i)][1], "\".\n",
         "  The network has: ", paste(names(att), collapse = ", "), call. = FALSE)
  }
  message("xremoveattributes(): removed ", paste(names(att)[i], collapse = ", "), ".")
  keep <- setdiff(seq_along(att), i)
  net$attributes <- if (length(keep)) att[, keep, drop = FALSE] else NULL
  net
}

# A table to add: a data frame as it is, a result's node table, or a named
# vector as a one-column data frame.
attribute_input <- function(table, what) {
  if (inherits(table, "xucinet_output")) {
    tbl <- .subset2(table, "nodes")
    if (!is.data.frame(tbl)) stop("this result has no node table to add.", call. = FALSE)
    class(tbl) <- "data.frame"          # keeps the row names (node labels)
    return(tbl)
  }
  if (is.data.frame(table)) return(table)
  if (is.atomic(table) && !is.null(names(table))) {
    nm <- if (grepl("^[[:alnum:]._]+([$][[:alnum:]._]+)?$", what)) sub("^.*[$]", "", what) else "value"
    return(stats::setNames(data.frame(table, row.names = names(table)), nm))
  }
  stop("the attributes must be a data frame, a node-level result or a named vector.",
       call. = FALSE)
}
