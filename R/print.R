#' @export
print.xucinet <- function(x, ...) {
  m <- as.matrix(x)
  k <- xnrelations(x)
  cat(x$title, "\n", sep = "")
  cat(nrow(m), "rows,", ncol(m), "columns,", k,
      if (k == 1) "relation;" else "relations;",
      x$mode, ";",
      if (isTRUE(x$directed)) "directed" else if (isFALSE(x$directed)) "undirected" else "directedness not determined",
      "\n")
  if (k > 1) cat("Relations:", paste(xrelations(x), collapse = ", "), "\n")
  if (!is.null(x$attributes)) {
    cat("Attributes: ", paste(names(x$attributes), collapse = ", "), " (see xattributes(x))\n",
        sep = "")
  }
  if (!is.null(x$notes)) cat("Notes: ", nrow(x$notes), " (see xnotes(x))\n", sep = "")
  if (nrow(m) > 30 || ncol(m) > 30) {
    over <- c(if (nrow(m) > 30) "rows", if (ncol(m) > 30) "columns")
    cat("(", nrow(m), " x ", ncol(m), " matrix not shown: more than 30 ",
        paste(over, collapse = " and "), "; use as.matrix() or xdisplay())\n", sep = "")
    return(invisible(x))
  }
  # One titled block per relation, as UCINET's display does for a stack.
  for (r in seq_len(k)) {
    if (k > 1) cat("\n", xrelations(x)[r], "\n", sep = "")
    print(format_matrix(as.matrix(x, relation = r)), quote = FALSE, right = TRUE)
  }
  invisible(x)
}

#' Display a dataset in UCINET's Data|Display style
#'
#' @param net A network (any accepted form).
#' @param relation Which relation to show for a multi-relation dataset, by name
#'   (in any case) or position.
#' @return The network, invisibly.
#' @export
xdisplay <- function(net, relation = NULL) {
  net <- as_xucinet(net)
  m <- as.matrix(net, relation = relation)
  cat(net$title, "\n\n", sep = "")
  cat_uci_matrix(m)
  invisible(net)
}

# The xucinet_output result class, its print/summary/as.data.frame methods and
# the shared number formatting all live in R/output.R.
