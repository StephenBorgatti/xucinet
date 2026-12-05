# Build data/*.rda for every dataset the book uses.
#
# Source of truth is the UCINET ##h/##d pair, not the csv exports: since the
# native reader landed (issue #3) the labels, the multi-relation stacks and the
# 2-mode shapes all come across intact, which the csv round trip loses. csv is
# only a fallback for datasets that have no ##h.
#
# Run with the working directory at the package root:
#   source("data-raw/make-datasets.R")

library(xucinet)

# ---- where the UCINET files live --------------------------------------------

book <- "C:/Users/sborg2/Dropbox/Shared Folders/Analyzing Social Networks book/3e/data"
sources <- c(
  file.path(book, "DataUCINET"),        # the battery named in dev/ISSUES-phase0.md
  file.path(book, "ASN3 Ucinet Files"), # a superset: adds Knecht and Lazega
  "C:/Dev/ucinet/Datafiles"              # UCINET's own sample data: lexnet, lexattr
)

# DataUCINET currently holds only DataUCINET.zip, so unpack it to a cache the
# first time. The cache is disposable; nothing is written back into Dropbox.
cache <- file.path(tempdir(), "xucinet-datauci")
zip <- file.path(book, "DataUCINET.zip")
if (!length(list.files(sources[1], pattern = "h$")) && file.exists(zip)) {
  dir.create(cache, showWarnings = FALSE, recursive = TRUE)
  if (!length(list.files(cache))) utils::unzip(zip, exdir = cache)
  sources <- c(cache, sources)
}

find_ucinet <- function(stem, dirs = sources) {
  for (d in dirs) {
    for (ext in c(".##h", ".##H")) {
      p <- file.path(d, paste0(stem, ext))
      if (file.exists(p)) return(p)
    }
  }
  NA_character_
}

# ---- what to build ----------------------------------------------------------

# name    the lowercase 2.0 name, from the crosswalk Datasets sheet
# stem    the UCINET file, minus extension
# kind    "net" -> an xucinet object; "attr" -> a plain data frame (SPEC D1 keeps
#         node covariates out of the network object)
manifest <- read.csv(text = '
name,stem,kind
baker_journals,Baker_Journals,net
bkham,Bernard_HamRadio,net
camp92,Borgatti_Camp92,net
camp92_attr,Borgatti_Camp92_Attributes,attr
campnet,Borgatti_Campnet,net
pv504,Borgatti_Scientists504,net
pv504_attr,Borgatti_Scientists504_Attributes,attr
pv960,Borgatti_Scientists960,net
burkhardt,Burkhardt_GovernmentAgency,net
davis,Davis_SouthernWomen,net
eies,Freeman_EIES,net
eies_attr,Freeman_EIES_Attributes,attr
doctorates,Greenacre_Doctorates,net
wiring,Hawthorne_BankWiring,net
cities,Johnson_CitiesUS,net
polarstation,Johnson_PolarStation,net
kaptail,Kapferer_Tailorship,net
knecht,Knecht_Class12b,net
knecht_attr,Knecht_Class12b_Attributes,attr
lazega,Lazega_Lawyers,net
lazega_attr,Lazega_Lawyers_Attributes,attr
newguinea,Read_NewGuinea,net
supremecourt,Rehnquist_SupremeCourt,net
supremecourt_cases_attr,Rehnquist_SupremeCourt_Attributes_Cases,attr
supremecourt_judges_attr,Rehnquist_SupremeCourt_Attributes_Judges,attr
hightech,Krackhardt_HighTech,net
hightech_attr,Krackhardt_HighTech_Attributes,attr
mainas_terro,Mainas_Terro,net
newfrat,Newcomb_Fraternity,net
padgett,Padgett_FlorentineFamilies,net
lexnet,lexnet,net
lexnet_attr,lexattr,attr
padgett_attr,Padgett_FlorentineFamilies_Attributes,attr
pane_training,Pane_Training,net
sampson,Sampson_Monastery,net
trade_pre29,Savage_TradePre29,net
papuan_village,Schwimmer_PapuanVillage,net
wolfe_primates,Wolfe_Primates,net
wolfe_primates_attr,Wolfe_Primates_Attributes,attr
zachary,Zachary_KarateClub,net
zachary_attr,Zachary_KarateClub_Attributes,attr
', stringsAsFactors = FALSE, strip.white = TRUE)

# Not built, and why:
#   hollywood, reddit_fracking, sunbelt_tweets, youtube_falcon9
#     The four Everett social-media datasets (crosswalk 4.7 / 4.7.1). No source
#     file of any kind exists on this machine - not ##h, not csv. Steve is
#     sourcing them from Martin Everett; add them here when they arrive.
#   campnet_attr
#     There is no Borgatti_Campnet_Attributes file, and campnet covers the same
#     18 people as camp92, so camp92_attr is the attribute table for both. The
#     campnet help page says so, and the crosswalk row has been dropped.
#
# lexnet and lexnet_attr are UCINET's own sample files (Datafiles\lexnet, lexattr),
# added 19 Nov 2026 for Table 8.12 (xucinet #51); the attribute table is renamed to
# the package's <dataset>_attr convention (asnr2e #20). Its GenderText column is
# text in a numeric file and imports as all missing; it is dropped (Gender holds
# the same information).
#
# lazega and newguinea come from 'ASN3 Ucinet Files' rather than DataUCINET,
# which holds neither Lazega nor Knecht. supremecourt is 2-mode (cases x
# judges), so it has one attribute table per mode.
#
# The three Supreme Court files are read from 'ASN3 Ucinet Files' only. Four
# coding errors were corrected there on 2 Oct 2026 (README Rehnquist_SupremeCourt
# corrections.txt beside them); DataUCINET.zip still holds the old files, and
# it is searched first, so without this the old data would come back.
asn3_only <- c("Rehnquist_SupremeCourt", "Rehnquist_SupremeCourt_Attributes_Cases",
               "Rehnquist_SupremeCourt_Attributes_Judges")

# Notes attached to a dataset (see ?notes), oldest first.
dataset_notes <- list(
  supremecourt = data.frame(date = "2026-10-02", text = paste(
    "Four coding errors in the 3e data corrected (Steve Borgatti): E061 Lewis v. Casey,",
    "Scalia 0.5 -> 1 and Souter 1 -> 0.5 (they had been swapped); E116 Bousley v.",
    "United States, Stevens 0 -> 0.5; E073 United States v. Armstrong, Breyer 0.5 -> 1;",
    "E336 Virginia v. Black, Kennedy and Ginsburg 1 -> 0.5. Ginsberg is now spelled",
    "Ginsburg, and the attributes Majority Size and NoTimesMajority were recomputed."))
)

# ---- build ------------------------------------------------------------------

# An attribute file is a nodes-by-variables matrix whose column labels are the
# variable names; SPEC D1 wants that as an ordinary data frame keyed by node.
as_attribute_frame <- function(net) {
  m <- as.matrix(net)
  df <- as.data.frame(m, stringsAsFactors = FALSE)
  names(df) <- colnames(m)
  rownames(df) <- rownames(m)
  df
}

source("data-raw/attr-names.R")

# To rebuild only some datasets, set `only` before sourcing, e.g.
#   only <- c("lexnet", "lexnet_attr"); source("data-raw/make-datasets.R")
if (exists("only")) manifest <- manifest[manifest$name %in% only, ]

dir.create("data", showWarnings = FALSE)
dir.create("data-raw/attributes", showWarnings = FALSE)
built <- character(0)
for (i in seq_len(nrow(manifest))) {
  nm <- manifest$name[i]
  path <- if (manifest$stem[i] %in% asn3_only) {
    find_ucinet(manifest$stem[i], file.path(book, "ASN3 Ucinet Files"))
  } else {
    find_ucinet(manifest$stem[i])
  }
  if (is.na(path)) {
    warning("no UCINET file for ", manifest$stem[i], " (", nm, ")", call. = FALSE)
    next
  }
  net <- xreaducinet(path, title = nm)
  value <- if (manifest$kind[i] == "attr") as_attribute_frame(net) else net
  if (nm == "lexnet_attr") value$GenderText <- NULL
  if (manifest$kind[i] == "attr") value <- lowercase_attributes(value, nm)
  if (!is.null(dataset_notes[[nm]])) xnotes(value) <- dataset_notes[[nm]]
  assign(nm, value)
  # Attribute tables are sources, not exported (A5, Steve 5 Dec 2026): they go
  # to data-raw/attributes/, and attach-attributes.R puts them on the networks.
  save(list = nm, file = file.path(if (manifest$kind[i] == "attr") "data-raw/attributes" else "data",
                                   paste0(nm, ".rda")),
       compress = "xz", version = 2)
  built <- c(built, nm)
  cat(sprintf("%-22s <- %-40s %s\n", nm, basename(path),
              if (manifest$kind[i] == "attr")
                paste0(nrow(value), " x ", ncol(value), " attributes")
              else paste0(paste(dim(net), collapse = " x "), ", ",
                          xnrelations(net), " relation(s)")))
}

cat("\nbuilt ", length(built), " datasets, ",
    round(sum(file.info(list.files("data", full.names = TRUE))$size) / 1024), " KB total\n",
    sep = "")

# Attach the attribute tables to their networks (#62).
source("data-raw/attach-attributes.R")
