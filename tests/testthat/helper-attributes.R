# The <dataset>_attr tables were exported until 5 Dec 2026 (A5, Steve): a
# dataset now carries its attributes. Tests that used the Supreme Court's two
# tables take them from the stacked table supremecourt carries.
sc_cases_attr <- function() {
  a <- xattributes(supremecourt)
  a[a$mode == "row", c("year", "majoritysize"), drop = FALSE]
}
sc_judges_attr <- function() {
  a <- xattributes(supremecourt)
  a[a$mode == "col", setdiff(names(a), c("mode", "year", "majoritysize")), drop = FALSE]
}
