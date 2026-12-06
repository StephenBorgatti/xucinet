# Network drawing: xlayout() and xplot().
#
# Book chapter 7; design answers G1 and 7.1-7.3 (remaining-chapters-questions)
# and SPEC D13 as narrowed on 18 Sep 2026: base graphics, igraph layouts, no
# new dependency. Steve on 7.2 (24 Sep 2026): no underscores, so the drawing
# arguments are nodecolor, nodesize, nodeshape, labelsize, edgewidth,
# edgecolor, edgestyle, arrowsize.
#
# NetDraw is not the oracle: its layout (an MDS start polished by a
# three-part energy function) is not reproduced, and nothing here is
# golden-tested. "spring" is igraph's Fruchterman-Reingold, "kk" Kamada-Kawai,
# "mds" and "nmds" classical and non-metric scaling of geodesic distances,
# each as chapter 7 describes it.

layout_methods <- c("spring", "kk", "mds", "nmds", "circle", "random", "groups",
                    "bipartite")

#' Node coordinates for a network drawing
#'
#' Computes where [xplot()] puts the nodes, so that a layout can be kept and
#' reused: for the same network drawn at several cut-offs (book, 7.4.1), for a
#' subset of its nodes (7.5), or for the network at a later time (7.6),
#' `xplot(net2, layout = xlayout(net1))`.
#'
#' The layout is computed on the underlying graph: every tie in any of the
#' chosen relations, symmetrized, values ignored.
#'
#' * `"spring"`: Fruchterman and Reingold's force-directed layout (book,
#'   7.2.3), from igraph.
#' * `"kk"`: Kamada and Kawai's layout, whose springs have the lengths of the
#'   geodesic distances (7.2.3).
#' * `"mds"`, `"nmds"`: classical or non-metric multidimensional scaling of the
#'   geodesic distances, unreachable pairs set to one more than the largest
#'   distance (7.2.2).
#' * `"circle"`: the nodes on a circle, in their order (7.2).
#' * `"random"`: uniformly at random (7.2, Figure 7.1).
#' * `"groups"`: the nodes of each category of `attribute` together, the
#'   categories around a circle (7.2.1, Figure 7.6).
#' * `"bipartite"`: for 2-mode data, the row nodes in one line and the column
#'   nodes in another.
#'
#' A layout by attributes (7.2.1) needs no function: pass the attribute columns
#' themselves to `xplot(layout =)`.
#'
#' @param net A network (any accepted form). 2-mode data are laid out as the
#'   bipartite graph, row nodes first.
#' @param layout One of the methods above.
#' @param attribute For `"groups"`: the grouping, a vector or the name of an
#'   attribute (looked up in `data`, then `net`).
#' @param data A data frame, a node-level result (its node table is used), or a
#'   list of them, in which to look `attribute` up first. Names match ignoring
#'   case.
#' @param relation Which relations the layout is computed on, by name (in any
#'   case) or position; all of them by default.
#' @param seed Random seed for `"spring"`, `"kk"` and `"random"`. The default
#'   is fixed, so the same call always gives the same picture; `NULL` draws a
#'   new one each time.
#' @return A two-column matrix of coordinates with the node labels as row
#'   names, and the method in attribute `"xlayout"`.
#' @seealso [xplot()].
#' @examples
#' xy <- xlayout(campnet)
#' head(xy)
#' xplot(campnet, layout = xy)
#' @export
xlayout <- function(net, relation = NULL, layout = "spring", attribute = NULL, data = NULL, seed = 1) {
  net <- xnet(net, substitute(net))
  check_plot_relation(net, relation, "xlayout()")
  layout <- match.arg(tolower(layout), layout_methods)
  g <- plot_graph(net, relation)
  adj <- g$any
  n <- nrow(adj)
  groups <- NULL
  if (layout == "groups") {
    if (is.null(attribute)) {
      stop('layout = "groups" needs an attribute to group by.', call. = FALSE)
    }
    groups <- node_values(attribute, net, data, g$labels,
                          deparse1(substitute(attribute)), "attribute", g$mode)
  }
  if (layout == "bipartite" && is.null(g$mode)) {
    stop('layout = "bipartite" is for 2-mode data.', call. = FALSE)
  }
  xy <- layout_coords(adj, layout, seed, groups, g$mode)
  dimnames(xy) <- list(g$labels, c("x", "y"))
  attr(xy, "xlayout") <- layout
  xy
}

# The drawn graph: one n x n matrix of values per chosen relation, with 2-mode
# data turned into the bipartite graph; `any` is the underlying graph.
plot_graph <- function(net, relation, all = TRUE) {
  rels <- xrelations(net)
  if (is.null(relation)) {
    relation <- if (all) seq_along(rels) else 1L
  }
  if (is.character(relation)) {
    i <- match_relation(relation, rels)
    if (anyNA(i)) {
      stop("no relation called \"", relation[is.na(i)][1], "\".\n  Available: ",
           paste(rels, collapse = ", "), call. = FALSE)
    }
    relation <- i
  }
  mats <- lapply(relation, function(r) pick_relation(net, r))
  names(mats) <- rels[relation]
  mode <- NULL
  m1 <- mats[[1]]
  labels <- rownames(m1)
  if (identical(net$mode, "2-mode")) {
    r <- nrow(m1); k <- ncol(m1)
    labels <- c(rownames(m1), colnames(m1))
    if (is.null(labels)) labels <- c(paste0("r", seq_len(r)), paste0("c", seq_len(k)))
    mats <- lapply(mats, function(m) {
      b <- matrix(0, r + k, r + k)
      b[seq_len(r), r + seq_len(k)] <- m
      b[r + seq_len(k), seq_len(r)] <- t(m)
      b
    })
    mode <- rep(c("Rows", "Columns"), c(r, k))
  }
  if (is.null(labels)) labels <- as.character(seq_len(nrow(mats[[1]])))
  mats <- lapply(mats, function(m) { m <- unname(m); diag(m) <- 0; m })
  any <- Reduce(`|`, lapply(mats, function(m) !is.na(m) & m != 0))
  any <- any | t(any)
  list(mats = mats, any = any, labels = labels, mode = mode)
}

layout_coords <- function(adj, layout, seed, groups = NULL, mode = NULL) {
  n <- nrow(adj)
  if (n == 1) return(matrix(0, 1, 2))
  if (layout %in% c("spring", "kk")) {
    g <- igraph::graph_from_adjacency_matrix(adj * 1, mode = "undirected")
    return(with_seed(seed, if (layout == "spring") igraph::layout_with_fr(g)
                           else igraph::layout_with_kk(g)))
  }
  switch(layout,
    circle = {
      a <- pi / 2 - 2 * pi * (seq_len(n) - 1) / n
      cbind(cos(a), sin(a))
    },
    random = with_seed(seed, matrix(stats::runif(2 * n), n, 2)),
    mds = , nmds = {
      d <- unname(geodesic_matrix(adj * 1, directed = FALSE, reciprocal = FALSE,
                                  unreachable = "max+1", diagonal = 0)$m)
      xy <- stats::cmdscale(d, k = 2)
      if (ncol(xy) < 2) xy <- cbind(xy, 0)
      if (layout == "nmds" && n > 2) {
        # The jitter keeps isoMDS off a degenerate start; drawn under the layout's
        # seed so that the same call gives the same picture (it did not until
        # 5 Dec 2026: Figure 7.10 moved slightly from run to run).
        xy <- MASS::isoMDS(d, y = xy + with_seed(seed, stats::rnorm(length(xy), sd = 1e-6)),
                           k = 2, trace = FALSE)$points
      }
      xy
    },
    groups = {
      g <- as.factor(groups)
      ng <- nlevels(g)
      a <- pi / 2 - 2 * pi * (seq_len(ng) - 1) / ng
      centres <- if (ng == 1) matrix(0, 1, 2) else cbind(cos(a), sin(a))
      size <- tabulate(g, ng)
      r <- 0.45 * sin(pi / max(ng, 2)) * sqrt(size / max(size))
      xy <- matrix(0, n, 2)
      for (k in seq_len(ng)) {
        who <- which(g == levels(g)[k])
        m <- length(who)
        b <- pi / 2 - 2 * pi * (seq_len(m) - 1) / m
        rr <- if (m == 1) 0 else r[k]
        xy[who, ] <- cbind(centres[k, 1] + rr * cos(b), centres[k, 2] + rr * sin(b))
      }
      xy[is.na(g), ] <- 0
      xy
    },
    bipartite = {
      top <- mode == "Rows"
      xy <- matrix(0, n, 2)
      xy[top, 1] <- seq(0, 1, length.out = sum(top) + 2)[-c(1, sum(top) + 2)]
      xy[!top, 1] <- seq(0, 1, length.out = sum(!top) + 2)[-c(1, sum(!top) + 2)]
      xy[top, 2] <- 1
      xy
    })
}

# A per-node value from what the user gave: NULL, the name of an attribute
# (in `net`, then `data`), a node-level result (its first numeric column), or a
# vector, named by node label or in node order. Returns NULL for NULL.
node_values <- function(x, net, data, labels, expr, what, mode = NULL) {
  if (is.null(x)) return(NULL)
  n <- length(labels)
  if (inherits(x, "xucinet_output") || is.data.frame(x)) {
    tab <- if (is.data.frame(x)) x else x$nodes
    num <- vapply(tab, is.numeric, logical(1))
    if (is.null(tab) || !any(num)) {
      stop(what, ": that ", if (is.data.frame(x)) "table" else "result",
           " has no numeric node-level column.", call. = FALSE)
    }
    v <- tab[[which(num)[1]]]
    names(v) <- rownames(tab)
    x <- v
  } else if (is.character(x) && length(x) == 1 && n != 1) {
    res <- resolve_attribute(x, net, data, expr)
    x <- res$values
    names(x) <- res$labels
  }
  if (is.factor(x)) x <- droplevels(x)
  nm <- names(x)
  # A table's automatic row names (1, 2, ...) are positions, not labels.
  if (!is.null(nm) && identical(nm, as.character(seq_along(x))) &&
      !any(labels %in% nm)) nm <- NULL
  # Named values are matched by label (#59). Nodes without a value are missing,
  # as are the other mode's nodes when a 2-mode network's attributes come one
  # table per mode.
  if (!is.null(nm)) {
    hit <- match(labels, nm)
    if (all(is.na(hit))) {
      stop(what, ": none of its labels (", paste(utils::head(nm, 3), collapse = ", "),
           if (length(nm) > 3) ", ...", ") is a node label (",
           paste(utils::head(labels, 3), collapse = ", "),
           if (n > 3) ", ...", ").\n  If the node IDs are in a column of the ",
           "table, make them its row names.", call. = FALSE)
    }
    miss <- is.na(hit)
    one_mode <- !is.null(mode) && length(unique(mode[miss])) == 1 &&
      all(miss == (mode == mode[miss][1]))
    if (any(miss) && !one_mode) {
      warning(what, ": ", sum(miss), " node", if (sum(miss) > 1) "s have" else " has",
              " no value and ", if (sum(miss) > 1) "are" else "is",
              " drawn as missing: ", paste(utils::head(labels[miss], 5), collapse = ", "),
              if (sum(miss) > 5) ", ...", call. = FALSE)
    }
    out <- x[hit]
    names(out) <- labels
    return(out)
  }
  if (length(x) == 1) return(rep(x, n))
  if (length(x) != n) {
    stop(what, " has ", length(x), " values but there are ", n, " nodes.",
         call. = FALSE)
  }
  unname(x)
}

# Is this attribute drawn as categories? Text, factors and logicals are; so are
# numbers with at most six distinct whole values, such as codes 1, 2, 3.
is_categorical <- function(v) {
  if (is.character(v) || is.factor(v) || is.logical(v)) return(TRUE)
  u <- unique(v[!is.na(v)])
  length(u) <= 6 && all(u == round(u))
}

# Radius in inches of a node symbol drawn with points(cex = cex). R draws the
# pch 21 circle with radius 0.375 times half the character height, and the
# character height in par("csi") already includes par("cex"), which par(mfrow)
# lowers below 1.
node_radius <- function(cex) 0.1875 * graphics::par("csi") * cex

rescale <- function(v, lo, hi) {
  r <- range(v, na.rm = TRUE)
  out <- if (diff(r) == 0) rep((lo + hi) / 2, length(v))
         else lo + (hi - lo) * (v - r[1]) / diff(r)
  out[is.na(out)] <- lo
  out
}

# Fills for k categories: colours, or (palette = "grey", for print that may be
# greyscale) grey shades evenly spaced from near-white to dark.
plot_palette <- function(k, palette = "color") {
  if (identical(palette, "grey")) {
    return(if (k == 1) grDevices::grey(0.8) else grDevices::grey(seq(0.97, 0.3, length.out = k)))
  }
  p <- c("#56B4E9", "#E69F00", "#009E73", "#F0E442", "#0072B2", "#D55E00",
         "#CC79A7", "#999999")
  # Beyond eight, evenly spaced hues, so that no two categories share a colour.
  if (k > length(p)) return(grDevices::hcl.colors(k, "Dynamic"))
  p[seq_len(k)]
}

shape_pch <- c(circle = 21L, square = 22L, triangle = 24L, diamond = 23L,
               downtriangle = 25L)

is_colour <- function(x) {
  is.character(x) && all(vapply(x, function(z) {
    !inherits(try(grDevices::col2rgb(z), silent = TRUE), "try-error")
  }, logical(1)))
}

#' Draw a network
#'
#' The network drawing of book chapter 7, in base graphics. Nodes are drawn as
#' symbols whose colour, size and shape can show attributes (7.3), ties as
#' lines whose width, darkness and style can show tie values and relations
#' (7.4), and any subset of nodes or ties can be left out while the rest keep
#' their places (7.5).
#'
#' `xdraw()` is the same function under another name.
#'
#' The relation comes second, so `xplot(eies, "time_2")` draws that relation;
#' the layout is then given by name, `xplot(campnet, layout = "circle")`.
#' Giving a layout method as the second argument is an error that says so.
#'
#' @section How attributes are drawn:
#' `nodecolor`, `nodesize`, `nodeshape` and `labelsize` each take the name of
#' an attribute (looked up in `data`, then in `net`), a vector with one value
#' per node (named by node label, or in node order), or a node-level result
#' such as `xdegree(net)` or its `$nodes` table, whose first numeric column is
#' used.
#'
#' Values with labels (a named vector, or a table whose row names are node
#' labels) are matched to the nodes by label, and a node without a value is
#' drawn as missing: white, the smallest size, the default shape. So an
#' attribute that only one mode of a 2-mode network has can be used as it
#' comes: `xplot(supremecourt, nodecolor = "year")` colours the cases and
#' leaves the judges white.
#' Nodes left without a value otherwise draw a warning that names them, and
#' labels that match no node at all are an error.
#'
#' * Colour: categories get distinct colours and a legend; a continuous
#'   attribute gets shades of grey, darker for larger values (Figure 7.15). A
#'   colour name, such as `"white"`, colours every node.
#' * Size: the symbol's diameter runs linearly from 1 to 3 times the default
#'   between the smallest and the largest value. A single number is a multiple
#'   of the default size for every node.
#' * Shape: categories get circle, square, triangle, diamond, down-triangle,
#'   in that order. A shape name gives every node that shape.
#' * Label size: from 0.6 to 1.6 times the default, linearly; a single number
#'   is a multiple of the default for every label.
#'
#' Text, factors, logicals and numbers with at most six distinct whole values
#' are treated as categories; wrap a variable in [factor()] to force it. A
#' `Cluster` column, as in the result of [xleiden()] or any other partition, is
#' always drawn as categories, however many clusters there are.
#'
#' Tie values: when the drawn ties are valued and `edgewidth` is not given,
#' line width (1 to 4) and darkness follow the value (Figures 7.5, 7.7).
#'
#' Several relations (`relation = c("Marriage", "Business")`) are drawn
#' together, one colour and line style per relation, and ties present in more
#' than one relation as thicker lines in the last colour (Figure 7.20).
#'
#' @section UCINET equivalent:
#' NetDraw. The drawing is not NetDraw's: its layout is not reproduced.
#'
#' @param net A network (any accepted form). 2-mode data are drawn as the
#'   bipartite graph, row nodes as circles and column nodes as squares.
#' @param layout A method name for [xlayout()], or coordinates: the result of
#'   [xlayout()] or of an earlier `xplot()`, or any two-column matrix or data
#'   frame (for instance two attribute columns, Figure 7.5) with the node
#'   labels as row names or in node order. Coordinates are matched by label, so
#'   a layout of a larger network serves a subset of its nodes.
#' @param relation Which relations to draw (the second argument): the first by default, or several
#'   by name (in any case) or position.
#' @param nodecolor,nodesize,nodeshape,labelsize Node attributes to draw; see
#'   "How attributes are drawn".
#' @param label `TRUE` (node labels), `FALSE`, or a character vector of labels.
#' @param labelpos Where labels go: `"auto"` (the default) tries right, left,
#'   above, below and the four diagonals of each node and takes the place that
#'   overlaps least with the nodes, the labels already placed and the edges;
#'   `"right"` puts every label to the right of its node.
#' @param palette Fills for categories: `"color"` (the default) or `"grey"`,
#'   shades from near-white to dark for print that may be greyscale. Shapes
#'   then carry the categories first.
#' @param edgewidth Line width: a number, or an n by n matrix. `NULL` follows
#'   the tie values when they are not all equal.
#' @param edgecolor Line colour; one per relation when several are drawn,
#'   plus one for ties in several relations.
#' @param edgestyle Line style (`"solid"`, `"dashed"`, `"dotted"`,
#'   `"dotdash"`, ...), one per relation when several are drawn.
#' @param arrows Draw arrowheads? `NULL` draws them when a drawn relation is
#'   not symmetric.
#' @param arrowsize Size of the arrowheads: a number (1 is the default size),
#'   an n by n matrix, or `TRUE` to make them follow the tie values
#'   (Figure 7.19).
#' @param curved Draw each directed tie as a shallow arc, bent to the left of
#'   its direction, so that the two ties of a reciprocated pair are two lines,
#'   each with its own width, colour and arrowhead (7.4.2). By default (`FALSE`)
#'   a reciprocated pair shares one straight line with a head at each end. No
#'   effect on an undirected drawing.
#' @param cutoff,op Draw only the ties whose value satisfies `value op cutoff`
#'   (7.4.1). `op` is one of `">"` (the default), `">="`, `"=="`, `"<="`,
#'   `"<"`, `"!="`. A zero is never a tie, whatever the rule, so `cutoff = 4,
#'   op = "<"` keeps the top three of a ranking where 1 is the first choice
#'   (Figure 7.18).
#' @param keep The nodes to draw: a logical vector, a vector of labels, or
#'   `NULL` for all (7.5.2).
#' @param ego Draw only the ego network of this node: it, the nodes it is tied
#'   to in either direction, and the ties among them (7.5.3).
#' @param isolates `FALSE` leaves out the nodes that have no drawn tie, after
#'   the layout is made, so the others keep their places (7.5.1).
#' @param legend Draw legends for categorical colours and shapes and for
#'   relations?
#' @param legendtitle Titles for the node legends: one string for both, or two,
#'   the first for colour and the second for shape. `NULL` (the default) titles
#'   each legend with the attribute's name or the variable passed (a longer
#'   expression gets "Color" or "Shape"), so
#'   `legendtitle = "Gender"` replaces a variable name such as `sexp` (Figure
#'   7.15).
#' @param data A data frame, a node-level result (its node table is used), or a
#'   list of them, such as one table per mode of a 2-mode network, in which
#'   attribute names are looked up first. Names match ignoring case.
#' @param seed Random seed for the layout; see [xlayout()].
#' @param main A title.
#' @param file Write the drawing to this file instead of the screen: `.png`,
#'   `.jpg`, `.tiff`, `.pdf` or `.svg`, by the extension (7.7).
#' @param width,height Size of the file in inches.
#' @param dpi Resolution of a bitmap file.
#' @param ... Passed to [xlayout()] when `layout` is a method name, such as
#'   `attribute` for `layout = "groups"`.
#' @return The coordinates of the drawn nodes, invisibly, in the form
#'   [xlayout()] returns, so that the next drawing can reuse them. Its
#'   attribute `"edges"` is the table of the lines drawn: `from`, `to`, `width`,
#'   `color`, `style`, `arrowsize` (`NA` without arrowheads) and `curved`, one
#'   row per line (a reciprocated pair drawn straight is one row). Its
#'   attribute `"labels"` gives, for each drawn node with a label, the label's
#'   offset from the node and its width and height, in inches (`dx`, `dy`,
#'   `width`, `height`), and the node's radius (`radius`).
#' @seealso [xlayout()].
#' @examples
#' xplot(campnet)
#' xplot(hightech, relation = "Friendship", nodesize = "tenure",
#'       nodecolor = "level", nodeshape = "level")
#' xplot(padgett, relation = c("Marriage", "Business"),
#'       edgecolor = c("darkgreen", "blue", "black"))
#' xy <- xplot(zachary, relation = "Strength", nodecolor = "club")
#' xplot(zachary, relation = "Strength", layout = xy, cutoff = 3, isolates = FALSE)
#' # Newcomb's fraternity, top three choices in week 1, bigger heads for first choices
#' xplot(newfrat, relation = "PreferenceT01", cutoff = 4, op = "<",
#'       arrowsize = 4 - as.matrix(newfrat, relation = "PreferenceT01"))
#' # the same, each direction of a mutual pair its own line, wider for a first choice
#' xplot(newfrat, relation = "PreferenceT01", cutoff = 4, op = "<", curved = TRUE,
#'       edgewidth = 4 - as.matrix(newfrat, relation = "PreferenceT01"))
#' @export
xplot <- function(net, relation = NULL, layout = "spring", nodecolor = NULL,
                  nodesize = NULL, nodeshape = NULL, label = TRUE,
                  labelsize = NULL, edgewidth = NULL, edgecolor = NULL,
                  edgestyle = NULL, arrows = NULL, arrowsize = NULL, curved = FALSE,
                  cutoff = NULL, op = ">", keep = NULL, ego = NULL, isolates = TRUE,
                  legend = TRUE, legendtitle = NULL, labelpos = c("auto", "right"),
                  palette = c("color", "grey"), data = NULL, seed = 1, main = NULL,
                  file = NULL, width = 7, height = 7, dpi = 300, ...) {
  net <- xnet(net, substitute(net))
  check_plot_relation(net, relation, "xplot()")
  labelpos <- match.arg(labelpos)
  palette <- match.arg(palette)
  g <- plot_graph(net, relation, all = FALSE)
  labels <- g$labels
  n <- length(labels)
  nrel <- length(g$mats)

  # Ties drawn: present, and passing the cutoff rule.
  op <- match_op(op, "xplot()")
  tie <- lapply(g$mats, function(m) {
    t <- !is.na(m) & m != 0
    if (!is.null(cutoff)) t <- t & is_tie_matrix(m, op, cutoff)
    t
  })
  drawn <- Reduce(`|`, tie)

  # Node values, taken on every node before any are left out.
  val <- function(x, what) node_values(x, net, data, labels, "", what, g$mode)
  col_v <- if (is_colour(nodecolor) && !(length(nodecolor) == 1 &&
               has_attribute(nodecolor, net, data))) NULL else val(nodecolor, "nodecolor")
  # A Cluster column is a partition: categories however many there are.
  if (!is.null(col_v) && identical(tolower(arg_title(nodecolor, substitute(nodecolor), "")), "cluster")) {
    col_v <- factor(col_v)
  }
  shape_v <- if (is.character(nodeshape) && all(nodeshape %in% names(shape_pch)))
               NULL else val(nodeshape, "nodeshape")
  size_v <- val(nodesize, "nodesize")
  lsize_v <- val(labelsize, "labelsize")
  if (isTRUE(label)) lab <- labels
  else if (isFALSE(label)) lab <- rep("", n)
  else lab <- node_values(label, net, data, labels, "", "label")

  # Which nodes: keep, then ego.
  show <- rep(TRUE, n)
  if (!is.null(keep)) {
    show <- if (is.logical(keep)) rep_len(keep, n) & !is.na(rep_len(keep, n))
            else labels %in% as.character(keep)
  }
  if (!is.null(ego)) {
    e <- match(as.character(ego), labels)
    if (anyNA(e)) stop("no node called \"", ego[is.na(e)][1], "\".", call. = FALSE)
    near <- drawn[e, , drop = FALSE] | t(drawn[, e, drop = FALSE])
    show <- show & (seq_len(n) %in% e | colSums(near) > 0)
  }

  # Coordinates: computed on what is shown, before isolates are dropped.
  if (is.character(layout) && length(layout) == 1) {
    sub <- which(show)
    groups <- NULL
    extra <- list(...)
    if (tolower(layout) == "groups") {
      if (is.null(extra$attribute)) {
        stop('layout = "groups" needs attribute =.', call. = FALSE)
      }
      groups <- node_values(extra$attribute, net, data, labels, "", "attribute", g$mode)[sub]
    }
    method <- match.arg(tolower(layout), layout_methods)
    adj <- (drawn | t(drawn))[sub, sub, drop = FALSE]
    xy <- matrix(NA_real_, n, 2)
    xy[sub, ] <- layout_coords(adj, method, seed, groups, g$mode[sub])
    axes <- NULL
  } else {
    xy <- coords_by_label(layout, labels, show)
    method <- attr(layout, "xlayout")
    axes <- if (is.null(method)) colnames(layout) else NULL
    if (is.null(method)) method <- "given"
  }

  if (!isTRUE(isolates)) {
    sub <- drawn[show, show, drop = FALSE]
    iso <- which(show)[rowSums(sub) + colSums(sub) == 0]
    if (length(iso)) {
      message(length(iso), if (length(iso) == 1) " isolate" else " isolates",
              " not drawn.")
      show[iso] <- FALSE
    }
  }

  if (!is.null(file)) open_plot_file(file, width, height, dpi)
  if (!is.null(file)) on.exit(grDevices::dev.off(), add = TRUE)

  # Node appearance.
  cat_col <- !is.null(col_v) && is_categorical(col_v)
  cat_shape <- !is.null(shape_v)
  fill <- if (!is.null(nodecolor) && is.null(col_v)) rep_len(nodecolor, n)
          else if (is.null(col_v)) {
            if (is.null(g$mode)) rep("#9ECAE1", n)
            else ifelse(g$mode == "Rows", "#9ECAE1", "#FDAE6B")
          } else if (cat_col) {
            f <- as.factor(col_v)
            plot_palette(nlevels(f), palette)[as.integer(f)]
          } else grDevices::grey(rescale(-as.numeric(col_v), 0.1, 0.95))
  fill[is.na(fill)] <- "white"
  pch <- if (!is.null(nodeshape) && is.null(shape_v)) rep_len(shape_pch[nodeshape], n)
         else if (is.null(shape_v)) {
           if (is.null(g$mode)) rep(21L, n) else ifelse(g$mode == "Rows", 21L, 22L)
         } else {
           f <- as.factor(shape_v)
           shape_pch[(as.integer(f) - 1L) %% 5L + 1L]
         }
  pch[is.na(pch)] <- 21L
  one_number <- function(v) is.numeric(v) && length(v) == 1L
  cex <- if (is.null(size_v)) rep(1.5, n)
         else if (one_number(nodesize)) rep(1.5 * nodesize, n)
         else 1.5 * rescale(as.numeric(size_v), 1, 3)
  lcex <- if (is.null(lsize_v)) rep(0.7, n)
          else if (one_number(labelsize)) rep(0.7 * labelsize, n)
          else rescale(as.numeric(lsize_v), 0.6, 1.6)

  # Edge list: one row per drawn ordered pair (i, j), i != j, both shown.
  directed <- !all(vapply(tie, function(t) isSymmetric(unname(t)), logical(1)))
  if (is.null(arrows)) arrows <- directed
  el <- edge_table(g$mats, tie, show, arrows)

  # Legend space on the right.
  leg <- list()
  if (isTRUE(legend)) {
    if (cat_col || cat_shape) leg$nodes <- TRUE
    if (nrel > 1) leg$ties <- TRUE
    if (!is.null(g$mode) && is.null(col_v) && is.null(shape_v) && is.null(nodecolor)) {
      leg$modes <- TRUE
    }
  }
  titles <- if (is.null(legendtitle)) {
    c(arg_title(nodecolor, substitute(nodecolor), "Color"),
      arg_title(nodeshape, substitute(nodeshape), "Shape"))
  } else rep_len(as.character(legendtitle), 2)
  op <- graphics::par(mar = c(if (is.null(axes)) 1 else 4, if (is.null(axes)) 1 else 4,
                              if (is.null(main)) 1 else 3,
                              if (length(leg)) legend_lines(leg, col_v, shape_v, cat_col, cat_shape,
                                                            names(g$mats), titles) else 1))
  on.exit(graphics::par(op), add = TRUE, after = FALSE)

  shown <- which(show)
  pts <- xy[shown, , drop = FALSE]
  xr <- range(pts[, 1], na.rm = TRUE); yr <- range(pts[, 2], na.rm = TRUE)
  pad <- 0.08 * max(diff(xr), diff(yr), 1e-9)
  asp <- if (is.null(axes)) 1 else NA
  graphics::plot.new()
  graphics::plot.window(xlim = xr + c(-pad, pad), ylim = yr + c(-pad, pad), asp = asp)

  # Labels are placed first and the window then fitted to the nodes and the
  # labels together, a few times over, since fitting changes the scale and the
  # labels (sized in inches) then take a different share of it. Nothing is
  # clipped and no space is set aside that the labels do not use.
  has_lab <- any(nzchar(lab[shown]))
  # Each line once, for counting the edges that run through a label.
  one <- !duplicated(cbind(pmin(el$i, el$j), pmax(el$i, el$j)))
  ei <- el$i[one]; ej <- el$j[one]
  rad <- node_radius(cex[shown]) + 0.03
  off <- matrix(0, length(shown), 2)
  if (has_lab) {
    # One call per label: strwidth() and strheight() take only the first value
    # of a vector cex, so labels of different sizes (labelsize = degree, Figure
    # 7.16) were all measured at the first node's size and the larger ones
    # placed on top of their own symbols.
    w <- mapply(function(s, k) graphics::strwidth(s, units = "inches", cex = k),
                lab[shown], lcex[shown], USE.NAMES = FALSE)
    h <- vapply(lcex[shown], function(k) graphics::strheight("Mg", units = "inches", cex = k),
                numeric(1), USE.NAMES = FALSE)
    for (pass in 1:4) {
      ux <- graphics::xinch(1); uy <- graphics::yinch(1)
      off <- if (labelpos == "right") cbind(rad + w / 2, 0)
             else place_labels(pts[, 1] / ux, pts[, 2] / uy, w, h, rad,
                               c(-Inf, Inf, -Inf, Inf), nzchar(lab[shown]),
                               cbind(xy[ei, 1] / ux, xy[ei, 2] / uy,
                                     xy[ej, 1] / ux, xy[ej, 2] / uy))
      cx <- pts[, 1] + off[, 1] * ux; cy <- pts[, 2] + off[, 2] * uy
      bx <- c(cx - w / 2 * ux, cx + w / 2 * ux, pts[, 1] - rad * ux, pts[, 1] + rad * ux)
      by <- c(cy - h / 2 * uy, cy + h / 2 * uy, pts[, 2] - rad * uy, pts[, 2] + rad * uy)
      mx <- 0.02 * diff(range(bx)); my <- 0.02 * diff(range(by))
      graphics::plot.window(xlim = range(bx) + c(-mx, mx), ylim = range(by) + c(-my, my),
                            asp = asp)
    }
  }
  if (!is.null(axes)) {
    graphics::axis(1); graphics::axis(2); graphics::box()
    graphics::title(xlab = axes[1], ylab = axes[2])
  }
  if (!is.null(main)) graphics::title(main = main)

  drawn_edges <- draw_edges(el, xy, cex, g$mats, nrel, arrows, edgewidth, edgecolor,
                            edgestyle, arrowsize, names(g$mats), curved = isTRUE(curved),
                            labels = labels)
  graphics::points(pts[, 1], pts[, 2], pch = pch[shown], bg = fill[shown],
                   col = "black", cex = cex[shown])
  if (has_lab) {
    ux <- graphics::xinch(1); uy <- graphics::yinch(1)
    graphics::text(pts[, 1] + off[, 1] * ux, pts[, 2] + off[, 2] * uy,
                   labels = lab[shown], cex = lcex[shown], adj = c(0.5, 0.5))
  }
  if (length(leg)) {
    draw_legends(leg, col_v, shape_v, cat_col, cat_shape, names(g$mats), edgecolor,
                 edgestyle, g$mode, palette, titles[1], titles[2])
  }

  out <- xy[shown, , drop = FALSE]
  dimnames(out) <- list(labels[shown], c("x", "y"))
  attr(out, "xlayout") <- method
  attr(out, "edges") <- drawn_edges
  attr(out, "labels") <- if (has_lab) {
    keep <- nzchar(lab[shown])
    data.frame(node = labels[shown][keep], label = lab[shown][keep], dx = off[keep, 1],
               dy = off[keep, 2], width = w[keep], height = h[keep],
               radius = rad[keep] - 0.03, stringsAsFactors = FALSE)
  } else NULL
  invisible(out)
}

# The legend title for an attribute argument: the attribute's name, the
# variable passed, or the column after `$`. Anything longer - a call such as
# factor(xattributes(acq)$discipline, levels = 1:4, labels = ...) - would run
# off the image, so it gets the short `default` instead.
arg_title <- function(x, expr, default) {
  if (is.character(x) && length(x) == 1) return(x)
  if (inherits(x, "xucinet_output")) x <- x$nodes
  if (is.data.frame(x)) return(names(x)[vapply(x, is.numeric, logical(1))][1])
  e <- deparse1(expr)
  if (grepl("^[[:alnum:]._]+([$][[:alnum:]._]+)?$", e)) return(sub("^.*[$]", "", e))
  default
}

# Right margin, in lines, wide enough for the legends' widest line (title or
# category label) at the size draw_legends() uses, so nothing is cut off.
legend_lines <- function(leg, col_v, shape_v, cat_col, cat_shape, relnames, titles) {
  txt <- character(0)
  if (isTRUE(leg$nodes)) {
    if (cat_col) txt <- c(txt, titles[1], levels(as.factor(col_v)))
    if (cat_shape) txt <- c(txt, titles[2], levels(as.factor(shape_v)))
  }
  if (isTRUE(leg$modes)) txt <- c(txt, "Columns")
  if (isTRUE(leg$ties)) txt <- c(txt, relnames, "Several")
  if (!length(txt)) return(9)
  w <- max(graphics::strwidth(txt, units = "inches", cex = 0.75)) + 0.45
  max(9, ceiling(w / graphics::par("csi")) + 1)
}

# A2: relation is the second argument, so xplot(campnet, "circle") would take
# a layout for a relation. Say so instead of failing on the relation name.
check_plot_relation <- function(net, relation, fn = "xplot()") {
  if (is.null(relation)) return(invisible())
  if (is.matrix(relation) || is.data.frame(relation)) {
    stop("the second argument of ", fn, " is the relation; give coordinates as layout = .",
         call. = FALSE)
  }
  if (is.character(relation) && length(relation) == 1 &&
      is.na(match_relation(relation, xrelations(net))[1]) &&
      tolower(relation) %in% layout_methods) {
    stop('"', relation, '" is a layout, not a relation of this dataset: write layout = "',
         relation, '".', call. = FALSE)
  }
  invisible()
}

has_attribute <- function(name, net, data) {
  tabs <- c(attribute_tables(data), list(xattributes(net)))
  any(vapply(tabs, function(t) !is.null(t) && !is.null(column_of(t, name)),
             logical(1)))
}

coords_by_label <- function(layout, labels, show) {
  m <- as.matrix(layout)
  if (ncol(m) < 2) stop("a layout needs two columns of coordinates.", call. = FALSE)
  storage.mode(m) <- "double"
  xy <- matrix(NA_real_, length(labels), 2)
  rn <- rownames(m)
  if (!is.null(rn) && !all(grepl("^[0-9]+$", rn))) {
    miss <- labels[show & !labels %in% rn]
    if (length(miss)) {
      stop("the layout has no coordinates for ", length(miss), " node",
           if (length(miss) > 1) "s", ": ", paste(utils::head(miss, 5), collapse = ", "),
           if (length(miss) > 5) ", ...", call. = FALSE)
    }
    hit <- match(labels, rn)
    xy[!is.na(hit), ] <- m[hit[!is.na(hit)], 1:2]
  } else {
    if (nrow(m) != length(labels)) {
      stop("the layout has ", nrow(m), " rows and no node labels, but there are ",
           length(labels), " nodes.", call. = FALSE)
    }
    xy[] <- m[, 1:2]
  }
  if (anyNA(xy[show, ])) stop("the layout has missing coordinates.", call. = FALSE)
  xy
}

open_plot_file <- function(file, width, height, dpi) {
  ext <- tolower(sub("^.*[.]", "", basename(file)))
  switch(ext,
    png = grDevices::png(file, width = width, height = height, units = "in", res = dpi),
    jpg = , jpeg = grDevices::jpeg(file, width = width, height = height, units = "in",
                                   res = dpi, quality = 95),
    tif = , tiff = grDevices::tiff(file, width = width, height = height, units = "in",
                                   res = dpi, compression = "lzw"),
    pdf = grDevices::pdf(file, width = width, height = height),
    svg = grDevices::svg(file, width = width, height = height),
    stop("file = must end in .png, .jpg, .tiff, .pdf or .svg.", call. = FALSE))
}

# One row per drawn pair. For a symmetric drawing a pair is one line; for a
# directed one, each direction is a row, and a reciprocated pair shares a line.
edge_table <- function(mats, tie, show, arrows) {
  nrel <- length(mats)
  any <- Reduce(`|`, tie)
  ok <- outer(show, show, `&`) & any
  if (!arrows) ok <- (ok | t(ok)) & upper.tri(ok)
  idx <- which(ok, arr.ind = TRUE)
  if (!nrow(idx)) return(data.frame(i = integer(0), j = integer(0)))
  el <- data.frame(i = idx[, 1], j = idx[, 2])
  inrel <- vapply(tie, function(t) {
    if (arrows) t[idx] else (t | t(t))[idx]
  }, logical(nrow(idx)))
  inrel <- matrix(inrel, ncol = nrel)
  el$nrel <- rowSums(inrel)
  el$rel <- apply(inrel, 1, function(r) if (sum(r) == 1) which(r) else 0L)
  el$value <- vapply(seq_len(nrow(el)), function(k) {
    v <- vapply(seq_len(nrel), function(r) {
      m <- mats[[r]]
      x <- if (arrows) m[el$i[k], el$j[k]] else max(m[el$i[k], el$j[k]], m[el$j[k], el$i[k]], na.rm = TRUE)
      if (inrel[k, r]) x else NA_real_
    }, numeric(1))
    max(v, na.rm = TRUE)
  }, numeric(1))
  el
}

draw_edges <- function(el, xy, cex, mats, nrel, arrows, edgewidth, edgecolor,
                       edgestyle, arrowsize, relnames, curved = FALSE, labels = NULL) {
  none <- data.frame(from = character(0), to = character(0), width = numeric(0),
                     color = character(0), style = character(0), arrowsize = numeric(0),
                     curved = logical(0))
  if (!nrow(el)) return(invisible(none))
  # Arcs only where there is a direction to show.
  curved <- curved && arrows
  n <- nrow(xy)
  valued <- length(unique(el$value)) > 1
  lwd <- if (is.matrix(edgewidth)) edgewidth[cbind(el$i, el$j)]
         else if (!is.null(edgewidth)) rep_len(edgewidth, nrow(el))
         else if (valued && nrel == 1) rescale(el$value, 1, 4)
         else rep(1, nrow(el))
  ltys <- if (is.null(edgestyle)) rep("solid", nrel) else rep_len(edgestyle, nrel)
  if (nrel == 1) {
    col <- if (!is.null(edgecolor)) rep_len(edgecolor, nrow(el))
           else if (valued) grDevices::grey(rescale(-el$value, 0.05, 0.6))
           else rep("grey35", nrow(el))
    lty <- rep(ltys[1], nrow(el))
  } else {
    cols <- if (is.null(edgecolor)) c(plot_palette(nrel + 1)[-1][seq_len(nrel)], "black")
            else rep_len(edgecolor, nrel + 1)
    col <- ifelse(el$rel > 0, cols[pmax(el$rel, 1)], cols[nrel + 1])
    lty <- ifelse(el$rel > 0, ltys[pmax(el$rel, 1)], "solid")
    lwd <- ifelse(el$nrel > 1, 2 * lwd, lwd)
  }

  # Work in inches so that lines stop at the symbol's edge and arrowheads keep
  # their shape whatever the scale of the axes.
  ux <- graphics::xinch(1); uy <- graphics::yinch(1)
  rad <- node_radius(cex)
  asz <- if (is.matrix(arrowsize)) arrowsize[cbind(el$i, el$j)]
         else if (isTRUE(arrowsize)) rescale(el$value, 0.6, 1.8)
         else if (is.numeric(arrowsize)) rep_len(arrowsize, nrow(el))
         else rep(1, nrow(el))
  recip <- if (arrows) {
    key <- paste(el$i, el$j); rkey <- paste(el$j, el$i)
    rkey %in% key
  } else rep(FALSE, nrow(el))

  heads <- list()
  drawn <- rep(FALSE, nrow(el))
  unit <- function(v) v / sqrt(sum(v^2))
  for (k in seq_len(nrow(el))) {
    i <- el$i[k]; j <- el$j[k]
    p1 <- c(xy[i, 1] / ux, xy[i, 2] / uy); p2 <- c(xy[j, 1] / ux, xy[j, 2] / uy)
    d <- p2 - p1; len <- sqrt(sum(d^2))
    if (len <= rad[i] + rad[j]) next
    u <- d / len
    if (curved) {
      # A quadratic Bezier arc whose control point lies to the left of the
      # direction i -> j, so that j -> i bends the other way and the two ties
      # of a mutual pair do not overlap. The ends sit on the symbols' edges,
      # along the arc's tangents there.
      ctrl <- (p1 + p2) / 2 + c(-u[2], u[1]) * 0.12 * len
      a <- p1 + unit(ctrl - p1) * rad[i]
      u <- unit(p2 - ctrl)
      b <- p2 - u * (rad[j] + 0.01)
      s <- seq(0, 1, length.out = 40)
      bx <- (1 - s)^2 * a[1] + 2 * (1 - s) * s * ctrl[1] + s^2 * b[1]
      by <- (1 - s)^2 * a[2] + 2 * (1 - s) * s * ctrl[2] + s^2 * b[2]
      graphics::lines(bx * ux, by * uy, col = col[k], lwd = lwd[k], lty = lty[k])
      drawn[k] <- TRUE
    } else {
      a <- p1 + u * rad[i]; b <- p2 - u * (rad[j] + 0.01)
      # A reciprocated pair shares one line, drawn with its first row.
      if (!(recip[k] && i > j)) {
        graphics::segments(a[1] * ux, a[2] * uy, b[1] * ux, b[2] * uy,
                           col = col[k], lwd = lwd[k], lty = lty[k])
        drawn[k] <- TRUE
      }
    }
    if (arrows) {
      h <- 0.09 * asz[k]; w <- 0.035 * asz[k]
      base <- b - u * h; nrm <- c(-u[2], u[1])
      px <- c(b[1], base[1] + nrm[1] * w, base[1] - nrm[1] * w) * ux
      py <- c(b[2], base[2] + nrm[2] * w, base[2] - nrm[2] * w) * uy
      heads[[length(heads) + 1]] <- list(px = px, py = py, col = col[k])
    }
  }
  for (h in heads) graphics::polygon(h$px, h$py, col = h$col, border = h$col)
  lab <- if (is.null(labels)) as.character(seq_len(n)) else labels
  invisible(data.frame(from = lab[el$i[drawn]], to = lab[el$j[drawn]], width = lwd[drawn],
                       color = col[drawn], style = lty[drawn],
                       arrowsize = if (arrows) asz[drawn] else rep(NA_real_, sum(drawn)),
                       curved = rep(curved, sum(drawn)), stringsAsFactors = FALSE))
}

draw_legends <- function(leg, col_v, shape_v, cat_col, cat_shape, relnames,
                         edgecolor, edgestyle, mode, palette, col_title, shape_title) {
  usr <- graphics::par("usr")
  x <- usr[2] + 0.02 * diff(usr[1:2])
  y <- usr[4]
  add <- function(...) {
    r <- graphics::legend(x, y, xpd = NA, bty = "n", cex = 0.75, title.adj = 0, ...)
    y <<- r$rect$top - r$rect$h - 0.02 * diff(usr[3:4])
  }
  if (isTRUE(leg$nodes)) {
    if (cat_col && cat_shape && identical(as.character(col_v), as.character(shape_v))) {
      f <- as.factor(col_v)
      add(legend = levels(f), pch = shape_pch[(seq_len(nlevels(f)) - 1L) %% 5L + 1L],
          pt.bg = plot_palette(nlevels(f), palette), pt.cex = 1.3, title = col_title)
    } else {
      if (cat_col) {
        f <- as.factor(col_v)
        add(legend = levels(f), pch = 21, pt.bg = plot_palette(nlevels(f), palette), pt.cex = 1.3,
            title = col_title)
      }
      if (cat_shape) {
        f <- as.factor(shape_v)
        add(legend = levels(f), pch = shape_pch[(seq_len(nlevels(f)) - 1L) %% 5L + 1L],
            pt.bg = "white", pt.cex = 1.3, title = shape_title)
      }
    }
  }
  if (isTRUE(leg$modes)) {
    add(legend = c("Rows", "Columns"), pch = c(21, 22),
        pt.bg = c("#9ECAE1", "#FDAE6B"), pt.cex = 1.3)
  }
  if (isTRUE(leg$ties)) {
    nrel <- length(relnames)
    cols <- if (is.null(edgecolor)) c(plot_palette(nrel + 1)[-1][seq_len(nrel)], "black")
            else rep_len(edgecolor, nrel + 1)
    ltys <- if (is.null(edgestyle)) rep("solid", nrel) else rep_len(edgestyle, nrel)
    add(legend = c(relnames, "Several"), col = cols, lty = c(ltys, "solid"),
        lwd = c(rep(1.5, nrel), 3))
  }
  invisible()
}
# Label placement for labelpos = "auto". Everything in inches. Each label may
# sit at eight places around its node: right, left, above, below, then the
# four diagonals. Nodes are taken most crowded first, and each label takes the
# place with the lowest score: the share of the label covered by labels already
# placed (weight 3) and by other nodes' symbols (weight 2), plus one for each
# edge that runs through it (segs: one row x1, y1, x2, y2 per edge), with
# running outside the plot counting heavily against a place. Counting edges is
# from UCINET Draw's SmartLabelPlacement, which counts only the node's own
# edges; here any edge counts. Ties keep the earlier place in that order, so
# an uncrowded label stays on the right. Returns each label's centre as an
# offset from its node.
place_labels <- function(x, y, w, h, r, usr, has, segs = NULL) {
  n <- length(x)
  gap <- 0.03
  nodes <- cbind(x - r, x + r, y - r, y + r)
  overlap <- function(b, B) {
    if (!nrow(B)) return(0)
    sum(pmax(0, pmin(b[2], B[, 2]) - pmax(b[1], B[, 1])) *
        pmax(0, pmin(b[4], B[, 4]) - pmax(b[3], B[, 3])))
  }
  if (is.null(segs)) segs <- matrix(0, 0, 4)
  reach <- 2 * max(w) + max(r)
  crowd <- vapply(seq_len(n), function(i) sum(abs(x - x[i]) < reach & abs(y - y[i]) < reach),
                  numeric(1))
  # Bounding boxes of the edges, so that each label looks only at the edges,
  # nodes and labels near its node. Anything outside the box spanned by the
  # eight candidate places cannot touch any of them, so the result is the same.
  sbox <- cbind(pmin(segs[, 1], segs[, 3]), pmax(segs[, 1], segs[, 3]),
                pmin(segs[, 2], segs[, 4]), pmax(segs[, 2], segs[, 4]))
  near <- function(B, z) B[, 1] <= z[2] & B[, 2] >= z[1] & B[, 3] <= z[4] & B[, 4] >= z[3]
  placed <- matrix(0, n, 4)
  np <- 0L
  off <- matrix(0, n, 2)
  for (i in order(-crowd, seq_len(n))) {
    if (!has[i]) next
    dx <- r[i] + gap + w[i] / 2; dy <- r[i] + gap + h[i] / 2
    ex <- 0.7 * r[i] + gap + w[i] / 2; ey <- 0.7 * r[i] + gap + h[i] / 2
    cand <- rbind(c(dx, 0), c(-dx, 0), c(0, dy), c(0, -dy),
                  c(ex, ey), c(-ex, ey), c(ex, -ey), c(-ex, -ey))
    zone <- c(x[i] - max(dx, ex) - w[i] / 2, x[i] + max(dx, ex) + w[i] / 2,
              y[i] - max(dy, ey) - h[i] / 2, y[i] + max(dy, ey) + h[i] / 2)
    pl <- placed[seq_len(np), , drop = FALSE]
    pl <- pl[near(pl, zone), , drop = FALSE]
    nd <- nodes[-i, , drop = FALSE]
    nd <- nd[near(nd, zone), , drop = FALSE]
    insg <- near(sbox, zone)
    sg <- segs[insg, , drop = FALSE]
    sb <- sbox[insg, , drop = FALSE]
    area <- w[i] * h[i]
    best <- 1; bestscore <- Inf
    for (k in seq_len(nrow(cand))) {
      cx <- x[i] + cand[k, 1]; cy <- y[i] + cand[k, 2]
      b <- c(cx - w[i] / 2, cx + w[i] / 2, cy - h[i] / 2, cy + h[i] / 2)
      s <- 3 * overlap(b, pl) / area + 2 * overlap(b, nd) / area +
        sum(segs_cross_box(sg[near(sb, b), , drop = FALSE], b)) +
        10 * (max(0, usr[1] - b[1]) + max(0, b[2] - usr[2]) +
              max(0, usr[3] - b[3]) + max(0, b[4] - usr[4])) / h[i]
      if (s < bestscore - 1e-12) { bestscore <- s; best <- k }
    }
    off[i, ] <- cand[best, ]
    cx <- x[i] + off[i, 1]; cy <- y[i] + off[i, 2]
    np <- np + 1L
    placed[np, ] <- c(cx - w[i] / 2, cx + w[i] / 2, cy - h[i] / 2, cy + h[i] / 2)
  }
  off
}

# Which segments (rows x1, y1, x2, y2) pass through the box b = (xmin, xmax,
# ymin, ymax): Liang-Barsky clipping, all segments at once.
segs_cross_box <- function(segs, b) {
  if (!nrow(segs)) return(logical(0))
  dx <- segs[, 3] - segs[, 1]; dy <- segs[, 4] - segs[, 2]
  p <- cbind(-dx, dx, -dy, dy)
  q <- cbind(segs[, 1] - b[1], b[2] - segs[, 1], segs[, 2] - b[3], b[4] - segs[, 2])
  t0 <- rep(0, nrow(segs)); t1 <- rep(1, nrow(segs)); ok <- rep(TRUE, nrow(segs))
  for (k in 1:4) {
    pk <- p[, k]; qk <- q[, k]
    par0 <- pk == 0
    ok <- ok & !(par0 & qk < 0)
    t <- qk / (pk + par0)                     # p = 0 divides by 1
    lo <- pk < 0; hi <- pk > 0
    t0[lo] <- pmax(t0[lo], t[lo])
    t1[hi] <- pmin(t1[hi], t[hi])
  }
  ok & t0 <= t1
}

#' @rdname xplot
#' @export
xdraw <- xplot
