# Build data/workshop.rda: ratings of interaction among 17 people attending a
# workshop, at its start and at its end (Matrix 7.2 and Figure 7.28 of the
# book). There is no UCINET file for them; data-raw/workshop-3e.csv is the 3e
# table (Analyzing Social Networks, 3e, Matrix 7.2) transcribed: 34 rows, the
# 17 people at the start (SUE ... SASHA) and then at the end (SUE2 ...
# SASHA2), by 17 columns, ratings 0-10.
#
# Jean gave no ratings at the end: the row JEAN2 is all zeros in the 3e table.
# Those are missing ratings, not ratings of zero, so they are stored as NA
# (Steve, 5 Dec 2026). The diagonal is 0 throughout.
#
# Run with the working directory at the package root:
#   source("data-raw/make-workshop.R")

library(xucinet)

w <- as.matrix(utils::read.csv("data-raw/workshop-3e.csv", row.names = 1, check.names = FALSE))
n <- ncol(w)
stopifnot(nrow(w) == 2 * n, identical(rownames(w)[seq_len(n)], colnames(w)),
          identical(rownames(w)[n + seq_len(n)], paste0(colnames(w), "2")))
t1 <- w[seq_len(n), ]
t2 <- w[n + seq_len(n), ]
rownames(t2) <- colnames(w)
stopifnot(all(diag(t1) == 0), all(diag(t2) == 0), all(w >= 0 & w <= 10))

empty <- rownames(t2)[rowSums(t2) == 0]
stopifnot(identical(empty, "JEAN"))
t2[empty, colnames(t2) != empty] <- NA

workshop <- as_xucinet(list(RatingT1 = t1, RatingT2 = t2), directed = TRUE,
                       title = "workshop")
save(workshop, file = "data/workshop.rda", compress = "xz", version = 2)
