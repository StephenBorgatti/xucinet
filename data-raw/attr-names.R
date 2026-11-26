# Column names of the shipped <dataset>_attr tables (xucinet #61; Steve's
# decisions of 25 Nov 2026, dev/design/attributes-plan.md 4b and 4d).
#
# Every column gets a lowercase, valid R name, made by the rule node tables use
# (xucinet:::r_name: "HiEd#" -> "hied", "Enterprise%" -> "enterprisepct",
# "Majority Size" -> "majoritysize"), with the overrides below. The original
# UCINET names are kept as headings, and the table gets class "xucinet_nodes",
# so that `zachary_attr$Club` and `zachary_attr$Strength` still find their
# columns. Precomputed centrality scores are not shipped (4d): compute them.
#
# Used by make-datasets.R, make-ch14-practice.R and make-friendship-abc.R, and
# run once over the existing data/*.rda by rename-attributes.R.

attr_overrides <- list(
  zachary_attr = c(Strength = "supportstrength"),
  supremecourt_judges_attr = c(NoTimesMajority = "timesmajority",
                               stats::setNames(paste0("timesmajority", 1995:2004),
                                               1995:2004))
)
attr_drop <- list(
  pv504_attr = c("Degree", "Closeness", "Betweenness", "Eigenvector"),
  camp92_attr = "Betweenness"
)

lowercase_attributes <- function(df, name) {
  df <- df[, setdiff(names(df), attr_drop[[name]]), drop = FALSE]
  heads <- names(df)
  new <- xucinet:::r_name(heads)
  ov <- attr_overrides[[name]]
  hit <- heads %in% names(ov)
  new[hit] <- ov[heads[hit]]
  if (anyDuplicated(new)) stop(name, ": duplicate names after lowercasing")
  names(df) <- new
  attr(df, "headings") <- stats::setNames(heads, new)
  class(df) <- c("xucinet_nodes", "data.frame")
  df
}
