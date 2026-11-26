# Density by groups.
#
# The density table of UCINET's Network | Mixing Tables (uc_MixingTables.pas,
# repository StephenBorgatti/ucinet at commit c7b4956): `getdensitymatrix` in
# G2Tools/unetmixingmodels.pas is nothing but `aggbygroups(y, x, p, p, ng, ng)`
# from G2Tools/uAggregate.pas with its default mean, which is the same call
# xcombinenodes() makes (tools commit 207958a).
#
# Division of work with xmixing() (Steve, 23 Sep 2026, STATUS Next 0(e)): this
# routine returns the density table and nothing else, as its name says; the
# observed mixing table and the expected values and ratios under UCINET's three
# models are xmixing()'s. UCINET prints all of them in one report: ledger
# entry 26.
#
# The ANOVA density models and their permutation test, which chapter 14 first
# put here as `test = TRUE`, are xmixing()'s (Steve, 27 Sep 2026, issue #33).

#' Density by groups
#'
#' How densely each group ties to each other group: the mean tie value in each
#' block of the network, blocks being defined by a partition of the nodes. The
#' same table [xcombinenodes()] gives, and the one UCINET's Mixing Tables
#' prints as its density table.
#'
#' The observed mixing table, and what baseline models expect of it, are
#' [xmixing()]'s.
#'
#' @section UCINET equivalent:
#' Network | Mixing Tables, the density table.
#'
#' @param net A network (any accepted form). 1-mode only.
#' @param attribute The grouping: a vector, or the name of a column looked up
#'   first in `data` and then in `net`'s attribute table (G3).
#' @param directed `NULL` (use the data as they are), `TRUE`, or `FALSE` to
#'   symmetrize by the maximum first.
#' @param data A data frame, a node-level result (its node table is used), or a
#'   list of them, in which to look `attribute` up first. Names match ignoring
#'   case.
#' @param relation Which relation of a multi-relation dataset, by name (in any
#'   case) or position. Defaults to the first, as in [xmixing()]; the output
#'   names the relation used when the dataset has more than one. UCINET's
#'   Mixing Tables loops over every matrix (differences ledger, entry 51).
#' @return An object of class `c("xdensitybygroups", "xucinet_output")` whose
#'   `$matrices` holds `Density`. The ANOVA density models and their test are
#'   [xmixing()]'s.
#' @seealso [xmixing()] for observed and expected mixing, [xcombinenodes()],
#'   and [xhomophily()].
#' @examples
#' gender <- camp92_attr$gender
#' names(gender) <- rownames(camp92_attr)
#' xdensitybygroups(campnet, gender)
#' @export
xdensitybygroups <- function(net, attribute, directed = NULL, data = NULL,
                             relation = NULL) {
  net <- xnet(net, substitute(net))
  require_1mode(net, "xdensitybygroups()")


  expr <- deparse1(substitute(attribute))
  res <- resolve_attribute(attribute, net, data, expr)
  groups <- res$values
  m <- pick_relation(net, relation)
  if (length(groups) != nrow(m)) {
    stop("the partition has ", length(groups), " values but the network has ",
         nrow(m), " nodes.", call. = FALSE)
  }

  assumptions <- character(0)
  if (xnrelations(net) > 1) {
    assumptions <- c(sprintf("Relation: %s (of %d).", relation_label(net, relation),
                             xnrelations(net)), assumptions)
  }
  if (isFALSE(directed) && !isTRUE(isSymmetric(unname(m)))) {
    m <- pmax(m, t(m))
    assumptions <- c(assumptions, "Symmetrized with the maximum.")
  }

  keys <- sort(unique(groups[!is.na(groups)]))
  labs <- as.character(keys)
  dens <- aggregate_blocks(m, groups, "mean", diagonal = FALSE)
  dimnames(dens) <- list(labs, labs)

  new_xucinet_output(
    "Density by groups", net,
    matrices = list(Density = dens),
    assumptions = assumptions, subclass = "xdensitybygroups",
    call = match.call())
}

