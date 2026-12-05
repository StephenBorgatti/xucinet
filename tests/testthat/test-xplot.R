# xplot and xlayout (issue #30). No goldens: NetDraw is not the oracle. The
# tests cover what is not a picture - coordinates, which nodes and ties are
# drawn, how attributes are mapped, files written - and every drawing runs on
# a null device so check exercises the drawing code.

draw <- function(...) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  xplot(...)
}

test_that("xlayout returns one labelled row per node", {
  for (m in c("spring", "kk", "mds", "nmds", "circle", "random")) {
    xy <- xlayout(campnet, layout = m)
    expect_equal(dim(xy), c(18L, 2L), info = m)
    expect_equal(rownames(xy), rownames(as.matrix(campnet)), info = m)
    expect_true(all(is.finite(xy)), info = m)
    expect_equal(attr(xy, "xlayout"), m)
  }
})

test_that("the same call gives the same picture; seed = NULL need not", {
  expect_equal(xlayout(campnet), xlayout(campnet))
  expect_false(isTRUE(all.equal(xlayout(campnet, seed = 1), xlayout(campnet, seed = 2))))
})

test_that("the layout leaves the caller's random stream alone", {
  set.seed(42); a <- stats::runif(1)
  set.seed(42); xlayout(campnet); b <- stats::runif(1)
  expect_equal(a, b)
})

test_that("mds copes with an isolate: unreachable pairs are max + 1", {
  xy <- xlayout(padgett, layout = "mds", relation = "Marriage")
  expect_true(all(is.finite(xy)))
  # PUCCI, the isolate, is the node farthest from the centre.
  ctr <- colMeans(xy)
  far <- rownames(xy)[which.max(rowSums(sweep(xy, 2, ctr)^2))]
  expect_equal(far, "PUCCI")
})

test_that("groups puts each category together", {
  dept <- xattributes(hightech)$Department
  xy <- xlayout(hightech, layout = "groups", attribute = dept)
  d <- as.matrix(stats::dist(xy))
  same <- outer(dept, dept, "==")
  off <- row(d) != col(d)
  expect_lt(max(d[same & off]), min(d[!same]))
  expect_error(xlayout(hightech, layout = "groups"), "attribute")
})

test_that("an attribute can be named, and looked up in data", {
  a <- xlayout(hightech, layout = "groups", attribute = "Department", data = xattributes(hightech))
  b <- xlayout(hightech, layout = "groups", attribute = xattributes(hightech)$Department)
  expect_equal(a, b)
})

test_that("bipartite lays the two modes out in two lines", {
  xy <- xlayout(davis, layout = "bipartite")
  expect_equal(nrow(xy), 18L + 14L)
  expect_equal(unname(xy[1:18, 2]), rep(1, 18))
  expect_equal(unname(xy[19:32, 2]), rep(0, 14))
  expect_error(xlayout(campnet, layout = "bipartite"), "2-mode")
})

test_that("xplot returns the coordinates it drew, reusable as a layout", {
  xy <- draw(campnet)
  expect_equal(unname(xy), unname(xlayout(campnet, relation = 1)),
               ignore_attr = TRUE)
  again <- draw(campnet, layout = xy)
  expect_equal(unname(again), unname(xy), ignore_attr = TRUE)
})

test_that("a layout is matched by label, so a subset keeps its places", {
  xy <- xlayout(campnet)
  keep <- c("PAM", "HOLLY", "BILL")
  sub <- draw(campnet, layout = xy, keep = keep)
  expect_equal(rownames(sub), rownames(xy)[rownames(xy) %in% keep])
  expect_equal(unname(sub[, 1]), unname(xy[rownames(sub), 1]))
  expect_error(draw(campnet, layout = xy[1:5, ]), "no coordinates for 13 nodes")
})

test_that("isolates = FALSE keeps the others where they were and says how many", {
  s <- as.matrix(xunpack(zachary, relation = "Strength"))
  diag(s) <- 0
  expected <- sum(rowSums(s > 3) + colSums(s > 3) == 0)
  xy <- draw(zachary, relation = "Strength")
  expect_message(
    kept <- draw(zachary, relation = "Strength", layout = xy, cutoff = 3,
                 isolates = FALSE),
    paste(expected, "isolates not drawn"))
  expect_equal(nrow(kept), 34L - expected)
  expect_equal(unname(kept), unname(xy[rownames(kept), ]), ignore_attr = TRUE)
})

test_that("ego draws the node and everyone tied to it in either direction", {
  m <- as.matrix(campnet)
  alters <- rownames(m)[m["HOLLY", ] != 0 | m[, "HOLLY"] != 0]
  xy <- draw(campnet, ego = "HOLLY")
  expect_setequal(rownames(xy), c("HOLLY", alters))
  expect_error(draw(campnet, ego = "NOBODY"), "no node called")
})

test_that("node attributes come from names, data, vectors or results", {
  labs <- rownames(as.matrix(campnet))
  deg <- xdegree(campnet)
  v <- node_values(deg, as_xucinet(campnet), NULL, labs, "", "nodesize")
  expect_equal(unname(v), deg$nodes[[1]])
  lev <- node_values("Level", as_xucinet(hightech), xattributes(hightech),
                     rownames(as.matrix(hightech)), "", "nodecolor")
  expect_equal(unname(lev), xattributes(hightech)$Level)
  # Named values are put back in node order, whatever order they came in.
  shuffled <- stats::setNames(seq_along(labs), labs)[rev(seq_along(labs))]
  expect_equal(unname(node_values(shuffled, NULL, NULL, labs, "", "x")),
               seq_along(labs))
  expect_error(node_values(1:3, NULL, NULL, labs, "", "nodesize"),
               "3 values but there are 18 nodes")
  # A node table works like the result it came from.
  expect_equal(node_values(deg$nodes, NULL, NULL, labs, "", "nodesize"),
               node_values(deg, NULL, NULL, labs, "", "nodesize"))
})

test_that("a Cluster column is drawn as categories, however many clusters", {
  net <- matrix(0, 20, 20, dimnames = list(paste0("n", 1:20), paste0("n", 1:20)))
  part <- data.frame(Cluster = 1:20, row.names = paste0("n", 1:20))
  expect_equal(arg_title(part, quote(cd$nodes)), "Cluster")
  f <- tempfile(fileext = ".png")
  expect_silent(xplot(net, nodecolor = part, file = f, label = FALSE))
  expect_silent(xplot(net, nodecolor = part$Cluster, file = f, label = FALSE))
  # Twenty categories get twenty different colours.
  expect_equal(length(unique(plot_palette(20))), 20)
  expect_equal(plot_palette(3), c("#56B4E9", "#E69F00", "#009E73"))
})

test_that("categories and sizes follow the documented rules", {
  expect_true(is_categorical(c("a", "b")))
  expect_true(is_categorical(c(1, 2, 3, 1)))
  expect_false(is_categorical(c(1.5, 2, 3)))
  expect_false(is_categorical(1:10))
  expect_equal(rescale(c(0, 5, 10), 1, 3), c(1, 2, 3))
  expect_equal(rescale(c(4, 4), 1, 3), c(2, 2))
})

test_that("every argument draws without error", {
  expect_silent(draw(hightech, relation = "Friendship", nodesize = "Tenure",
                     nodecolor = "Level", nodeshape = "Level", data = xattributes(hightech),
                     main = "friendship"))
  expect_silent(draw(padgett, relation = c("Marriage", "Business"),
                     edgecolor = c("darkgreen", "blue", "black"),
                     edgestyle = c("solid", "dashed")))
  expect_silent(draw(padgett, relation = "Marriage", labelsize = "Wealth",
                     nodesize = "NoPriors", data = xattributes(padgett), nodecolor = "white",
                     nodeshape = "square"))
  expect_silent(draw(newfrat, relation = 1, cutoff = NULL, arrowsize = TRUE,
                     label = FALSE))
  expect_silent(draw(davis))
  expect_silent(draw(wolfe_primates, relation = "JointPresence", cutoff = 5,
                     layout = xattributes(wolfe_primates)[, c("Age", "Rank")]))
  expect_silent(draw(campnet, nodecolor = xbetweenness(campnet), arrows = FALSE,
                     edgewidth = 2, legend = FALSE))
})

test_that("file = writes the file and draws nothing on screen", {
  dir <- tempfile("xplot")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  for (ext in c("png", "pdf", "svg", "jpg")) {
    f <- file.path(dir, paste0("net.", ext))
    xy <- xplot(campnet, file = f, width = 3, height = 3, dpi = 72)
    expect_true(file.exists(f), info = ext)
    expect_gt(file.size(f), 0)
    expect_equal(nrow(xy), 18L)
  }
  sig <- readBin(file.path(dir, "net.png"), "raw", 4)
  expect_equal(sig, as.raw(c(0x89, 0x50, 0x4e, 0x47)))
  expect_error(xplot(campnet, file = file.path(dir, "net.bmp")), "must end in")
})

test_that("relations are named or numbered, and wrong names teach", {
  expect_error(draw(padgett, relation = "Friendship"), "Available: Marriage, Business")
  a <- draw(padgett, relation = 2)
  b <- draw(padgett, relation = "Business")
  expect_equal(a, b)
})

test_that("xhelp finds the drawing functions by the words people use", {
  for (w in c("plot", "draw", "netdraw", "layout")) {
    r <- suppressMessages(utils::capture.output(res <- xhelp(w)))
    expect_true("xplot" %in% res$name_2, info = w)
  }
})

test_that("op sets the cutoff rule, and a zero is never a tie", {
  m <- matrix(0, 5, 5, dimnames = list(letters[1:5], letters[1:5]))
  m["a", "b"] <- m["b", "a"] <- 1
  m["b", "c"] <- m["c", "b"] <- 5
  m["d", "a"] <- m["a", "d"] <- 9
  xy <- draw(m, layout = "circle", cutoff = 4, op = "<", isolates = FALSE)
  expect_equal(rownames(xy), c("a", "b"))
  xy <- draw(m, layout = "circle", cutoff = 4, op = ">=", isolates = FALSE)
  expect_equal(rownames(xy), c("a", "b", "c", "d"))
  expect_error(draw(m, cutoff = 4, op = "=>"), "op must be one of")
})

test_that("Newcomb's top three: every man keeps his three choices", {
  p <- as.matrix(newfrat, relation = "PreferenceT01")
  xy <- draw(newfrat, relation = "PreferenceT01", cutoff = 4, op = "<",
             isolates = FALSE, arrowsize = 4 - p)
  expect_equal(nrow(xy), 17L)
  expect_true(all(rowSums(p > 0 & p < 4) == 3))
})

test_that("the plot leaves room for labels on the right", {
  # CHARLOTTE, at the right edge of davis's layout, was clipped before.
  f <- tempfile(fileext = ".png")
  grDevices::png(f, width = 7, height = 7, units = "in", res = 72)
  xy <- xplot(davis)
  usr <- graphics::par("usr")
  w <- max(graphics::strwidth(rownames(xy), cex = 0.7))
  grDevices::dev.off(); unlink(f)
  expect_gte(usr[2], max(xy[, 1]) + w)
})

test_that("palette = \"grey\" gives grey fills, lightest first", {
  g <- plot_palette(4, "grey")
  rgb <- grDevices::col2rgb(g)
  expect_true(all(rgb[1, ] == rgb[2, ] & rgb[2, ] == rgb[3, ]))   # no colour
  expect_true(all(diff(rgb[1, ]) < 0))                              # light to dark
  expect_silent(draw(hightech, relation = "Friendship", nodecolor = "Level",
                     nodeshape = "Level", data = xattributes(hightech), palette = "grey"))
})

test_that("shapes go circle, square, triangle, diamond, down-triangle", {
  expect_equal(unname(shape_pch), c(21L, 22L, 24L, 23L, 25L))
})

test_that("auto label placement keeps labels off each other", {
  # Nine nodes on a tight grid: labels to the right would all collide.
  x <- rep(1:3, 3) * 0.15; y <- rep(1:3, each = 3) * 0.12
  w <- rep(0.25, 9); h <- rep(0.08, 9); r <- rep(0.03, 9)
  off <- place_labels(x, y, w, h, r, c(-Inf, Inf, -Inf, Inf), rep(TRUE, 9))
  box <- cbind(x + off[, 1] - w / 2, x + off[, 1] + w / 2,
               y + off[, 2] - h / 2, y + off[, 2] + h / 2)
  pair_overlap <- function(i, j) {
    max(0, min(box[i, 2], box[j, 2]) - max(box[i, 1], box[j, 1])) *
      max(0, min(box[i, 4], box[j, 4]) - max(box[i, 3], box[j, 3]))
  }
  right_only <- cbind(x + r + w / 2, 0)
  total <- sum(outer(1:9, 1:9, Vectorize(function(i, j) if (i < j) pair_overlap(i, j) else 0)))
  box <- cbind(right_only[, 1] - w / 2, right_only[, 1] + w / 2, y - h / 2, y + h / 2)
  naive <- sum(outer(1:9, 1:9, Vectorize(function(i, j) if (i < j) pair_overlap(i, j) else 0)))
  expect_gt(naive, 0)
  expect_lt(total, naive)
  expect_silent(draw(campnet, labelpos = "right"))
})

test_that("a single number for nodesize or labelsize is a multiple of the default", {
  expect_silent(draw(campnet, nodesize = 0.5, labelsize = 1.2))
})

test_that("edges reach the node symbols at any size and under par(mfrow)", {
  # Issue #43. Two white nodes joined by a horizontal edge: along the edge's
  # row of pixels the only blank runs are the two node interiors.
  skip_if_not_installed("png")
  m <- matrix(c(0, 1, 1, 0), 2, dimnames = list(c("a", "b"), c("a", "b")))
  xy <- matrix(c(0, 1, 0, 0), 2, dimnames = list(c("a", "b"), NULL))
  gaps <- function(mfrow, nodesize = NULL) {
    f <- tempfile(fileext = ".png")
    grDevices::png(f, width = 6, height = 3, units = "in", res = 300)
    graphics::par(mfrow = mfrow)
    xplot(m, layout = xy, nodecolor = "white", nodesize = nodesize, label = FALSE)
    grDevices::dev.off()
    img <- png::readPNG(f)[, , 1]
    dark <- img[which.max(rowSums(img < 0.7)), ] < 0.7
    r <- rle(dark[min(which(dark)):max(which(dark))])
    sum(!r$values)
  }
  expect_equal(gaps(c(1, 1)), 2)
  expect_equal(gaps(c(1, 1), nodesize = 1.8), 2)
  expect_equal(gaps(c(1, 3)), 2)
  expect_equal(gaps(c(5, 2)), 2)
})

test_that("segs_cross_box finds the segments through a box", {
  b <- c(0, 1, 0, 1)
  segs <- rbind(c(-1, 0.5, 2, 0.5),   # straight through
                c(-1, -1, 2, 2),      # diagonal through
                c(2, 0, 3, 1),        # beside
                c(0.5, 2, 0.5, 3),    # above, vertical
                c(0.2, 0.2, 0.4, 0.4),# inside
                c(-1, 0.5, -0.1, 0.5))# stops short
  expect_equal(segs_cross_box(segs, b), c(TRUE, TRUE, FALSE, FALSE, TRUE, FALSE))
  expect_equal(segs_cross_box(matrix(0, 0, 4), b), logical(0))
})

test_that("auto label placement moves a label off an edge", {
  # One node with an edge leaving to the right: its label goes elsewhere.
  off <- place_labels(c(0, 2), c(0, 0), c(0.3, 0.3), c(0.1, 0.1), c(0.05, 0.05),
                      c(-Inf, Inf, -Inf, Inf), c(TRUE, FALSE), rbind(c(0, 0, 2, 0)))
  expect_lt(off[1, 1], 0)
  off <- place_labels(c(0, 2), c(0, 0), c(0.3, 0.3), c(0.1, 0.1), c(0.05, 0.05),
                      c(-Inf, Inf, -Inf, Inf), c(TRUE, FALSE))
  expect_gt(off[1, 1], 0)
})

test_that("2-mode attributes can come one table per mode (#59)", {
  pdf(NULL); on.exit(grDevices::dev.off())
  net <- supremecourt
  ca <- sc_cases_attr()
  ja <- sc_judges_attr()
  g <- plot_graph(as_xucinet(net), NULL)
  labs <- g$labels
  # A case variable from the cases' table: the judges are missing.
  v <- node_values("Year", net, ca, labs, "", "nodecolor", g$mode)
  expect_length(v, 385)
  expect_equal(unname(v[rownames(ca)]), ca$Year)
  expect_true(all(is.na(v[rownames(ja)])))
  # The order of the table's rows does not matter.
  shuf <- ca[rev(seq_len(nrow(ca))), , drop = FALSE]
  expect_equal(node_values("Year", net, shuf, labs, "", "nodecolor", g$mode), v)
  # Without a warning, since the missing nodes are exactly one mode.
  expect_no_warning(xplot(net, nodecolor = "Year", data = ca))
  expect_no_warning(xplot(net, nodesize = "NoTimesMajority", data = ja))
  # Variables from both modes in one plot.
  expect_no_warning(xplot(net, nodecolor = setNames(ca$Year, rownames(ca)),
                          nodesize = setNames(ja$NoTimesMajority, rownames(ja))))
})

test_that("node values are matched by label, never silently by position (#59)", {
  labs <- rownames(as.matrix(zachary))
  # Some nodes missing: a warning that names them.
  part <- xattributes(zachary)[-(1:2), , drop = FALSE]
  expect_warning(v <- node_values("Club", zachary, part, labs, "", "nodecolor"),
                 "2 nodes have no value.*A01, A02")
  expect_true(all(is.na(v[1:2])))
  # Labels that match no node: an error, not a positional match.
  bad <- xattributes(zachary)
  rownames(bad) <- paste0("x", 1:34)
  expect_error(node_values("Club", zachary, bad, labs, "", "nodecolor"),
               "none of its labels")
  # Automatic row names are positions.
  pos <- xattributes(zachary)
  rownames(pos) <- NULL
  expect_equal(unname(node_values("Club", zachary, pos, labs, "", "nodecolor")),
               xattributes(zachary)$Club)
})

test_that("legendtitle replaces the variable name in the legend", {
  seen <- NULL
  local_mocked_bindings(draw_legends = function(leg, col_v, shape_v, cat_col, cat_shape,
                                                relnames, edgecolor, edgestyle, mode,
                                                palette, col_title, shape_title) {
    seen <<- c(col_title, shape_title)
  })
  sexp <- factor(c("men", "women", "men", "women", "men"))
  m <- matrix(1, 5, 5, dimnames = list(letters[1:5], letters[1:5])); diag(m) <- 0
  pdf(NULL); on.exit(dev.off(), add = TRUE)
  xplot(m, nodeshape = sexp)
  expect_equal(seen, c("NULL", "sexp"))
  xplot(m, nodeshape = sexp, legendtitle = "Gender")
  expect_equal(seen, c("Gender", "Gender"))
  xplot(m, nodecolor = sexp, nodeshape = sexp, legendtitle = c("Sex", "Gender"))
  expect_equal(seen, c("Sex", "Gender"))
})

test_that("xdraw() is xplot()", {
  expect_identical(xdraw, xplot)
})

test_that("relation is the second argument, and a layout there is caught", {
  pdf(NULL); on.exit(dev.off(), add = TRUE)
  xy <- xplot(padgett, "business")
  expect_equal(nrow(xy), 16)
  expect_error(xplot(campnet, "circle"), 'write layout = "circle"')
  expect_error(xplot(campnet, matrix(0, 18, 2)), "layout =")
  expect_silent(xplot(campnet, layout = "circle"))
})

test_that("a long expression gets a short legend title", {
  seen <- NULL
  local_mocked_bindings(draw_legends = function(leg, col_v, shape_v, cat_col, cat_shape,
                                                relnames, edgecolor, edgestyle, mode,
                                                palette, col_title, shape_title) {
    seen <<- c(col_title, shape_title)
  })
  m <- matrix(1, 4, 4, dimnames = list(letters[1:4], letters[1:4])); diag(m) <- 0
  g <- c(1, 2, 1, 2)
  pdf(NULL); on.exit(dev.off(), add = TRUE)
  xplot(m, nodecolor = factor(g, levels = 1:2, labels = c("one", "two")))
  expect_equal(seen[1], "Color")
  att <- data.frame(grp = c("x", "y", "x", "y"), row.names = letters[1:4])
  xplot(m, nodecolor = att$grp)
  expect_equal(seen[1], "grp")
})

test_that("the nmds layout is the same on every call (seeded jitter)", {
  a <- as.matrix(hightech, relation = "Advice"); ad <- pmin(a, t(a)); diag(ad) <- 0
  set.seed(1); x <- xlayout(ad, layout = "nmds")
  set.seed(2); y <- xlayout(ad, layout = "nmds")
  expect_identical(x, y)
})
