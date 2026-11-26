# One-off (26 Nov 2026, xucinet #61): give the existing data/*_attr.rda their
# lowercase names without rebuilding them from the UCINET files. The build
# scripts apply the same function, so a rebuild gives the same result.
source("data-raw/attr-names.R")
for (f in list.files("data", "_attr[.]rda$", full.names = TRUE)) {
  e <- new.env()
  nm <- load(f, envir = e)
  df <- get(nm, envir = e)
  if (inherits(df, "xucinet_nodes")) next
  assign(nm, lowercase_attributes(df, nm))
  save(list = nm, file = f, compress = "xz", version = 2)
  cat(sprintf("%-26s %s\n", nm, paste(names(get(nm)), collapse = " ")))
}
