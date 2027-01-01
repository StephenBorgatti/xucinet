# xucinet 2.0.0.9000 (development)

## `xpolish()`: move nodes to the group where they have the most ties (1 January 2027, #83)

* `xpolish(net, partition)` starts from any partition (a vector, an attribute name or the result
  of a routine such as `xfactions()`) and moves each node that has more ties to another group
  than to its own, until none does. It reports the nodes moved and the modularity before and
  after, which can go down. Groups are not emptied unless `collapse = TRUE`. UCINET: Network |
  Communities/Subgroups | Polish (via Label Propagation), and `polishpart()`.
* When several other groups tie for the most of a node's ties, it goes to the lowest-numbered, as in
  UCINET. The report and `$assumptions` name each node placed that way and the groups that tied (#85).

## `xfactions(method = "modularity")`: equally good moves (1 January 2027, #84; UCINET-ISSUES 60)

* **Some results change.** Modularity is now compared in whole numbers during the search. Before,
  rounding could make one of several equally good moves look better, and the search went another
  way. On the karate club nothing changes for 2 to 6 factions with seed 1. The other measures are not
  affected.

## `xfactions()` no longer moves pendants (1 January 2027, #81; UCINET-ISSUES 57)

* **Partitions change on some undirected networks.** After the search, each node with a single tie
  was moved into its neighbour's group whatever that did to the fit, which could also empty a group.
  The step is gone, here and in UCINET (after 6.856). On the karate club the results for 2 factions
  do not change, except by entailment; for 4 factions by Hamming the fit is 0.818 (was 0.815).
* A note names the nodes that have ties but none to the other members of their group; `xpolish()`
  moves them.

## `xmoca()`: measures of the quality of a partition (1 January 2027, #79; ASN 2e 11.4)

* `xmoca(x, partition)` scores one or more partitions, one row each: the number of clusters, the
  proportion of pairs that match the ideal network (`Match`), the correlation with it (`Corr`), the
  proportion of ties within groups (`Within`), `Modularity` and `Silhouette`. A partition is a
  vector, the name of a node attribute, a table with one partition per column, or the result of
  `xhclust()`, `xcommunities()`, `xgirvannewman()` (every partition it passes through),
  `xfactions()`, `xlouvain()`, `xleiden()`, `xfastgreedy()` or `xlabelpropagation()`. UCINET:
  Tools | Cluster Analysis | Measures of Clustering Adequacy (MOCA).

## `xfactions()` reports the fit of the partition it returns (1 January 2027, #80; UCINET-ISSUES 57)

* The fit reported was the one from before the step that moved pendants; that step has since been
  removed (#81, above).

## Homophily measures headed `h` and `h*` (1 January 2027, #77, #78; ASN 2e 8.5.1, Tables 8.9 and 10.6)

* `xegoaltersimilarity()` and `xhomophily()` both head the two measures `h` and `h*` (were `H`
  and `H*` in the first, `H` and `h-star` in the second). Values do not change. The node-table
  columns are still `h` and `hstar`, and the old headings still find them. In `xhomophily()`'s
  `$summary` the columns are now `h` and `` `h*` ``, and the old names no longer work. UCINET
  makes the same change (ucinet #49, #50); earlier releases print `H`, `H*` and `h-star`.

## `xsave()` writes Excel files (31 December 2026, #76)

* `xsave(net, "net.xlsx")` writes a workbook with one sheet per relation, each the adjacency
  matrix with the node labels in the first row and column; `xread("net.xlsx", sheet = )` reads
  a relation back. The network's attributes go in a sheet named `attributes` (read it with
  `xread(file, sheet = "attributes", layout = "attributes")`), unless `attributes = FALSE`.
  Missing ties are blank cells. An attribute table on its own (`xsave(xattributes(net),
  "attr.xlsx")`) is a one-sheet workbook. Needs the writexl package (Suggests). ASN 2e 5.7.2
  and Practice 5.11.

## `xmrqap()`: missing values in double semi-partialling (18 December 2026, #75; UCINET-ISSUES 31)

* **Results on data with missing values change.** Without missing values nothing changes.
  `xmrqap(method = "dsp")` now treats missing cells as UCINET 6 will (the same rule, checked
  permutation by permutation against UCINET's corrected routine):
  * each predictor is residualized on the others over every cell where all predictors are
    observed, whether or not the dependent network is (before: only where it was observed
    too);
  * the residual is missing wherever any predictor is, and only that pattern moves with a
    permutation; the dependent network's missing cells stay put. A permutation keeps a cell
    when the dependent network and the other predictors are observed there and the permuted
    residual is too; the predictor's own unpermuted value no longer has to be observed;
  * a permutation that leaves no more cells than coefficients, or a singular design, is not
    counted, as before.
* The R-square test permutes fitted values computed wherever all predictors are observed, so
  the cells that move are those where a predictor is missing, not those where the dependent
  network or a predictor is. A permutation that leaves 2 pairs or fewer is not counted.

## `xplot(curved = TRUE)` (6 December 2026, ASN 2e 7.4.2)

* Bug fix: labels of different sizes (`labelsize` given per node, as in ASN 2e Figure 7.16)
  were all measured at the first node's size, because `strwidth()` uses only the first value
  of a vector `cex`; the larger labels were placed on top of their own symbols. Each label is
  now measured at its own size. The result's new `"labels"` attribute gives each label's
  offset and size.
* New `curved` argument: each directed tie is drawn as a shallow arc, bent to the left of its
  direction, so the two ties of a reciprocated pair are two lines with their own width, colour
  and arrowhead. `edgewidth`, `edgecolor` and `arrowsize` (numbers, matrices, `arrowsize =
  TRUE`) apply per direction. The default, `FALSE`, keeps one straight line with a head at each
  end for a mutual pair. No effect on undirected drawings.
* `xplot()`'s result (the coordinates) now carries an `"edges"` attribute: the lines drawn,
  with their width, colour, style, arrowhead size and whether they are curved.

## Non-respondents and missing ties in lists (5 December 2026, #71; UCINET-ISSUES 46)

* (6 December) A two-column file that `xread()` reads as an edgelist now also says that
  `layout = "attributes"` reads it as a table of node attributes: a name and one attribute
  (`Name,Department`) has an edgelist's shape, and nothing in the data tells them apart. ASN 2e
  5.4.4 always gives `layout = "attributes"` for attribute files.
* (6 December, Steve, testing UCINET's side) Codes still match exactly, as in `read.csv()`:
  `na` and `Na` are names, since Na is also a surname. A node named like a code in another case
  now gets a note ("A node is named "Na"; if it was meant as a missing value, type NA."), so a
  mistyped code is noticed. A code anywhere among a node list's alters (`mary,jane,NA` as well
  as `john,NA,jane`) gives one error: "a missing-value code cannot stand among alters. Alone
  after a name ("john NA") it marks a non-respondent; to mark one tie as missing, use an
  edgelist row ("mary jane NA")." UCINET 6.854 says the same. A non-respondent who also has ties
  is an error that names both lines: 'line 2 ("john NA"): john is marked as a non-respondent here
  but has ties of their own on line 1 ("john jane").'
* New `na =` in `xread()`, `xfromedgelist()`, `xfromnodelist()` and `xreaddl()`: the
  missing-value codes, `"NA"` by default (`na = c("NA", "-999")`, like `read.csv()`'s
  `na.strings`). In a matrix or attribute table a code is a missing cell (it used to make the
  column categorical).
* Edge lists and node lists, spreadsheet and DL alike (ASN 2e 5.3.2-5.4.3): a row with only a
  name is a node that named no one; a name followed by a code (`john,NA`) is a non-respondent,
  whose row is missing (diagonal 0) while ties to it are kept; a code as a tie value
  (`bill,jane,NA`, `jane:NA`) is one missing tie. Before, `john,NA` made a node called "NA", and
  a name-only edge-list row a node called "". Contradictory lines (`john,NA,3`, `john,NA,jane`, a
  non-respondent with ties of their own) are errors naming the line.
* A ragged file whose third entries are all numbers or codes is a valued edge list, even with
  name-only rows; with numeric node names it stays a node list, with a message.
* `xread()` reports the layout it used, and the list readers name the non-respondents.
* `xread(labels = FALSE)` reads a square grid of numbers as an unlabelled matrix (5.4.1); it was
  being read as an edge list.
* `xsave()`'s message about saving a network's attributes names the network, not its deparsed
  value.

## Valued node lists in spreadsheets (5 December 2026, #70)

* `xread()` of a `.csv` or `.xlsx` node list now reads `alter:value` cells (ASN 2e 5.3.3,
  Figure 5.9: `Chandler,Joey:2,Monica:3,Phoebe:1`) as tie values. It used to take `Joey:2` as
  a node name and return a 2-mode network of 0/1s. `alter:NA` or `alter:.` marks one tie as
  missing; an alter with no value has value 1; only a number, `.` or `NA` after the last colon
  is a value, so a label with a colon in it stays a label. `xfromnodelist()` and the DL
  nodelist formats use the same rule (DL now also takes `:NA`).
* A `.txt` file separated by spaces or tabs (not DL) stops with a message naming the formats
  `xread()` reads, instead of returning a one-column table.

## Interface decisions (5 December 2026, Steve; #64-#69)

* **Argument order.** The argument a routine cannot run without comes right after `net`, then
  `relation`. `relation` is now second in `xplot()` (`xplot(eies, "time_1")`; `layout` is given
  by name), `xlayout()`, `xcliques()`, `xgirvannewman()`, `xbicliques()`,
  `xlabelpropagation()`, `xcomponents()`, `xcoreperiphery()`, `xfactions()`, `xleiden()`,
  `xlouvain()` and `xblockoptimize()`; it follows the attribute in `xaltercomposition()`,
  `xegoaltersimilarity()`, `xdensitybygroups()` and (new) `xhomophily()`. Calls that gave `k`,
  `min` or `layout` by position must now name them. A layout name, coordinates, or a relation
  name in the wrong place stops with a message saying what to write.
* `xdraw()` is another name for `xplot()`.
* `xdensity()`, `xreciprocity()` and `xcentralization()` report every relation, one row each
  (`$summary` is a data frame); `relation =` restricts them.
* **Attributes are carried.** The `<dataset>_attr` tables are no longer exported: each dataset
  carries its attributes (`xattributes(eies)`, `eies$discipline`, or by name in any routine).
  New `xaddattributes()` and `xremoveattributes()`. `xmatch(attach = TRUE)` is gone. Printing a
  network lists its attributes. `xread()` of an attribute file returns a data frame;
  `xsave()` of a data frame or a result writes an attribute table (`.##h` or `.csv`) instead of
  treating it as an edge list (#68); `xsave(..., attributes = FALSE)` for `.uci`/`.vna`.
  `as_igraph()`, `as_network()` and `as_tbl_graph()` carry the attributes as vertex attributes.
* `xplot()`: a long expression as `nodecolor` or `nodeshape` gets the legend title "Color" or
  "Shape", and the right margin is as wide as the legend needs. New `legendtitle =`.
* New `xkcores()` (Network | Regions | K-Core) and dataset `workshop`.
* Printing a large network names its size and which limit it passes.

## Multirelational data in four more routines (19 November 2026, #53)

* `xhomophily()` read only the first relation of a multirelational dataset. It
  now reports every relation, one row each (`$summary` is a data frame), as
  UCINET's Homophily routine does.
* `xreciprocity()`, `xcomponents()` and `xdensitybygroups()` gain a `relation`
  argument (the first relation by default, as before) and name the relation
  they used when the dataset has more than one. UCINET's Reciprocity reads the
  first matrix only; its Components and Mixing Tables loop over every matrix,
  which xucinet leaves to one call per relation (DIFFERENCES 51).

## xcyclicality() reports every relation (19 November 2026)

* `xcyclicality()` read only the first relation of a multirelational dataset.
  It now does what UCINET's Network | Cohesion | Cyclicality does and reports
  every relation, as a data frame with one row per relation, like
  `xtransitivity()`. Each valued relation is dichotomized at > 0 and named in
  the assumptions.

## Datasets lexnet and lexnet_attr (19 November 2026)

* New datasets `lexnet` (75 employees of a manufacturing firm in Lexington,
  Kentucky, collected by Kristin Scott; relations Required, Advice, Conflict,
  Feeling) and `lexnet_attr` (81 attributes, among them Gender, TenureYrs,
  supervisor and the supervisor-rated `knowledge`), from UCINET's sample files
  (`Datafiles\lexnet` and `lexattr`; the attribute table follows the package's
  `<dataset>_attr` naming).
  They let readers reproduce Table 8.12 of the book (Constraint on the Advice
  relation, 63 complete cases); a test checks it.

## Zero-cell correction in xegoaltersimilarity() (19 November 2026)

* New argument `correction` for categorical attributes: a constant added to
  each cell of ego's two-by-two table before `Yules Q`, `Odds_Ratio` and
  `Log_Odds` are computed. `correction = 0.5` is the Haldane-Anscombe
  correction, which keeps a single empty cell from forcing Q to -1 or 1. The
  default, 0, is UCINET's calculation, and the other measures are unchanged
  (book 8.5.1; DIFFERENCES entry 50).

## Blau column in xaltercomposition() (18 November 2026)

* The categorical output of `xaltercomposition()` names its heterogeneity
  column `Blau` (was `Heterogeneity`), the name `xtiecomposition()` already
  uses for the same quantity, one minus the sum of squared proportions.
  UCINET's Egonet Alter Composition (G2Tools/uegocomposition.pas) is
  relabelled to match in the source. Code that read `$nodes$Heterogeneity`
  must read `$nodes$Blau`.

## Transitivity and the clustering coefficient (18 November 2026)

* `xtransitivity()` now follows UCINET's command-line function
  `transitivity()`: `$summary` is a data frame with one row per relation and
  the twelve triplet measures (`Threes` to `Transitivity Beta`), and the report
  ends with the command line's two notes. It no longer has a `method`
  argument (the menu dialog's Triads alternative is gone) and no longer
  reports a clustering coefficient. Code that read `$summary[["Transitivity"]]`
  still works for a one-relation network; it now gets a vector with one value
  per relation.
* New `xclusteringcoefficient()` (Network | Whole-Network Measures |
  Clustering Coefficient): for every relation, the overall clustering
  coefficient (the mean of the node values) and the weighted overall
  coefficient, for the underlying graph, Fagiolo (2007) and Opsahl and
  Panzarasa (2009), with density, as decided for UCINET 6.850 in
  `dev/UCINET-ISSUES.md` issue 41. Valued data: `weighted` and `omega`. On
  symmetric binary data the three definitions agree and only the first is
  printed. No node-level values are returned.

## Datasets for the chapter 14 practices (4 November 2026)

* New made-up datasets `classrooms` (63 classrooms sampled from 439: teacher
  style, class size, core-peripheriness) and `teams` (the 18 project teams of
  book section 14.3, whose centralization and performance correlate 0.384),
  for Practice 14.1 (#47). Generated by `data-raw/make-ch14-practice.R`; they
  describe no real classrooms or teams.
* New made-up dataset `callcenter` (advice among 30 call centre employees)
  with `callcenter_attr` (age, extraversion, job satisfaction), for Practice
  14.2 (#49). Satisfaction rises with in-degree and has a small network
  autocorrelation (true rho 0.3, not significant with 30 people). Generated
  by the same script; it describes no real organisation.
* `xregression()` printed a "NAs introduced by coercion" warning and a blank
  F df column, because the degrees of freedom were one string. `$summary`
  now has `Num df` and `Den df` in place of `F df`. The report names the
  `data` argument as its dataset, not the dependent variable (#48).

## Cliques and clustering on large networks (27 October 2026)

* `xcliques()` finishes on large networks (#45). On the Terro data of book
  section 11.7 (4275 nodes, 1244 cliques) it did not finish in 15 minutes; it
  now takes about a minute, almost all of it the measures of cluster adequacy
  for the 285 levels of the co-membership clustering. The clique enumeration
  alone takes about half a second (it was 11 s): Bron and Kerbosch's
  algorithm is done with vector operations, choosing the same fixed points, so
  the cliques come out in the same order and with the same numbers. The
  co-membership matrix is added clique by clique.
* `xhclust()`'s measures of cluster adequacy (Corr, Modularity, Silhouette)
  are computed from sums by cluster, one `rowsum()` per level, instead of
  cluster by cluster. Same numbers to about 1e-15; much faster when there
  are many items and levels. `xcliques()`, `xbicliques()` and every other
  routine that clusters through `xhclust()` gain from it.
* The `wiring` help page named the solderers S1-S3; they are S1, S2 and S4
  (#46).

## MRQAP: the R-square test on symmetric data (18 October 2026)

* `xmrqap(method = "dsp")` on symmetric data: the R-square test stored the
  fitted values in one triangle, so a permutation that moved a cell into the
  other read a missing value there and the test ran on a random subset of the
  dyads. It now permutes the whole fitted matrix. On a 6-cycle the p-value went
  from about 0.045 to the exact 1/60. Asymmetric data (the book's Table 14.3)
  are unaffected. UCINET's Y-permutation MRQAP has the same flaw for its
  coefficients and R-square (UCINET-ISSUES 50, fix pending; ledger entry 41).

## Printed reports: huge values (18 October 2026)

* A value of 1e10 or more in size now prints in exponent form (`1.631E+31`),
  as UCINET 6.850 does (UCINET-ISSUES 48): one near-separated odds ratio no
  longer widens every column of an `xlrqap()` table to 35 characters. A whole
  number above 2^31 printed as `NA`; it now prints. Stored values are unchanged.

## LR-QAP: failed permuted fits give two p-values (18 October 2026)

* When a permuted logistic fit fails to converge (almost always complete or
  quasi-complete separation), `xlrqap()` now reports each p-value as two
  bounds (Steve's decision, #39): `Sig` leaves the failed permutations out,
  (1 + count) / (1 + permutations that converged), as before, and the new
  `Sig.Upper` counts them as at least as extreme, (1 + count + failed) /
  (1 + nperm). This covers the coefficients under both methods and the model's
  significance. Both columns are always in `$summary` and the coefficient
  table, equal when nothing failed; the report prints `Sig.Upper` only when
  some permuted fit failed, followed by a note with the counts (per test under
  `"dsp"`). Output without failures is unchanged.
* The coefficient table has a new last column, `Failed`: the number of that
  term's permuted fits that failed (not printed). `$summary$Failed` is now the
  count for the model's test (the Y permutations); under `"dsp"` it used to be
  the total over every test. The old "left out" note is replaced by the note
  after the table. As UCINET 6.850's LR-QAP (UCINET-ISSUES 47).

## LR-QAP by double semi-partialling (18 October 2026)

* `xlrqap()` gains `method = c("dsp", "yperm")`, the values `xmrqap()` uses,
  and the default is now `"dsp"`: Dekker, Krackhardt and Snijders' double
  semi-partialling, as UCINET 6.850's LR-QAP does by default (UCINET-ISSUES
  47; #38). Each predictor's OLS residual on the others is permuted in its
  place and the logistic model refitted; the predictor's z is compared with
  its permutation distribution. `method = "yperm"` gives the Y-permutation
  p-values of before. The model's significance is by Y permutation under both.
  The method is printed in the report header (`Method:`). **Changes results**
  for code that relied on the old default; `method = "yperm"` restores them.
  The new argument comes after `nperm`, as in `xmrqap()`, so a `seed` given
  by position must now be named.
* The logistic fit is Newton-Raphson to convergence, as UCINET's: T moves in
  the fourth decimal against glm()'s default stopping point. A permuted fit
  that does not converge in 20 iterations (complete or quasi-complete
  separation) is left out of the proportions and counted in
  `$summary$Failed` and the notes, under either method (superseded by the
  two p-values above, #39). A model that does not converge on the observed
  data is now an error.

## xsparsify(): local sparsification (3 October 2026)

* `xsparsify(net, e = 0.5, method = c("lspar", "value"))` is UCINET's
  Transform | Local Sparsification as fixed for 6.850 (UCINET-ISSUES 45;
  #37). Each node keeps its ceiling(d^e) best ties, ranked by the Jaccard
  similarity of the two nodes' neighborhoods (L-Spar; Satuluri, Parthasarathy
  and Ruan, 2011) or by tie value, and a tie is kept if either node keeps it.
  Directed data are ranked on the symmetrized network and a kept pair keeps
  both cells; missing cells stay missing; `e = 1` returns the input.
  1-mode only (2-mode projections: `xaffiliations(method = "sdsm")`). Book
  Section 5.5.2.

## Notes on a dataset; Supreme Court data corrected (2 October 2026)

* A dataset can carry dated notes (#35): `xnotes(x)` returns them as a data
  frame with columns `date` and `text`, and `xnotes(x) <- value` sets them (a
  data frame, a character vector dated today, or `NULL`). They are kept by
  subsetting, the transformations, `xunpack()`, `xcombine()` and
  `xmultiplex()`, and printing a network shows how many there are.
* The `.uci` format is schema 1.1 (`inst/schema/uci-1.1.json`), which adds an
  optional `notes` array; `xreaduci()`/`xsaveuci()` read and write it
  (`xsaveuci(notes =)`), and 1.0 files read as before. Writing `##h`/`##d`
  drops the notes without a warning, since that format has no room for them.
* `supremecourt`, `supremecourt_cases_attr` and `supremecourt_judges_attr`
  are rebuilt from the corrected 3e files (Steve): four coding errors fixed
  (E061 Scalia 0.5 -> 1 and Souter 1 -> 0.5; E116 Stevens 0 -> 0.5; E073
  Breyer 0.5 -> 1; E336 Kennedy and Ginsburg 1 -> 0.5), so 34 cells hold 0.5
  instead of 32; "Ginsberg" is "Ginsburg"; Majority Size and NoTimesMajority
  are recomputed. `xnotes(supremecourt)` records this, and `?supremecourt`
  now documents the cell codes (1 = voted for the Court's judgment, 0 =
  dissented, 0.5 = concurred in part and dissented in part, `NA` = took no
  part). The SDSM backbone of the justices
  (`xaffiliations(supremecourt, mode = "cols", method = "sdsm")`) keeps the
  same ten pairs.

## Valente-Foreman spelled correctly (2 October 2026)

* `xcloseness()` notes and help say Valente-Foreman (Valente and Foreman,
  1998), not Valente-Forman (#34). UCINET's closeness log has the same
  misspelling (dev/UCINET-ISSUES.md, entry 7).

## The ANOVA density test moves to xmixing() (27 September 2026)

* `xmixing(test = TRUE)` tests UCINET's three ANOVA density models (constant
  homophily, variable homophily, structural blockmodel), which it always fits
  and now returns beside its seven mixing tables; `nperm`, `seed`, `tails`
  come with it. `xdensitybygroups()` is the density table again and takes no
  `test` (Steve, asnr2e T3; issue #33). A model whose dummies are collinear
  comes back as NA with a note.
* `xsimilarities(mode = "matrices")` is `mode = "relations"` (asnr2e T4; #32).
* A report whose whole-network block is suppressed no longer prints its title.
* `xplot()` leaves room on the right for node labels, which were clipped at
  the edge of the plot (found drawing Figure 13.5).
* `xplot()` for print: `palette = "grey"` fills categories with grey shades;
  `labelpos = "auto"` (the default) places each label right, left, above or
  below its node, wherever it collides least, and the window is then fitted
  to nodes and labels together; a single number for `nodesize` or `labelsize`
  is a multiple of the default. Category shapes now go circle, square,
  triangle, diamond, down-triangle (book Figures 7.25-7.26, 13.5-13.6).

## Relation names in any case (27 September 2026)

* A relation named in `relation =`, `relations =`, `xunpack()` or an
  `xmrqap()`/`xlrqap()` formula is matched exactly first and then ignoring
  case, so `xdegree(wiring, relation = "games")` finds `Games`, as book 5.4.6
  writes it (asnr2e T23, T24). Two relations that differ only in case make a
  case-insensitive name ambiguous, and the error lists both. Reports name the
  relation as it is stored.

## Steve's decisions of 26 September 2026

* `xlouvain()` takes 2-mode data: UCINET's 2-Mode Bipartite Communities
  (Louvain), maximizing Barber's bipartite modularity, with communities that
  hold row and column nodes together. Random visiting order under `seed`
  (the same seed gives UCINET's run); the report ends with the blocked matrix.
  No dual projection (issue #18).
* `xcoreperiphery()` takes 2-mode data: UCINET's 2-Mode Categorical
  Core/Periphery, a row core and a column core found by a genetic algorithm
  and single flips; new arguments `popsize`, `stopafter`, `auxit`. Five defects
  in UCINET's code are not copied (UCINET issue 34, ledger 45). No dual
  projection (issue #25).
* `xblockoptimize()`, new: UCINET's blockmodel optimization, structural
  (binary or valued) and regular, a start and random starts improved by tabu
  search, with Delphi's generator so a seed gives UCINET's search. Five
  defects in UCINET's code are corrected (UCINET issue 35, ledger 46; issue
  #24).
* DL files: a nodelist may carry tie values, `alter:value`, with `alter:.` for
  a missing tie (book 5.3.3; UCINET issue 36, ledger 47).
* `xlouvain(order = "random", seed = )` visits nodes in a random order, for
  checking a partition's robustness; the default stays UCINET's fixed order
  (ledger 48).

## Chapter 7: visualization (issue #30)

* `xplot()`: network drawings in base graphics. Node colour, size, shape and
  label size from attributes, names or node-level results; tie width and
  darkness from values; several relations by colour and line style; tie
  cut-off with a rule (`op =`, so a ranking's top three can be drawn), node
  filtering, ego networks, isolates left out in place;
  `file =` writes png, jpg, tiff, pdf or svg. No underscores in argument
  names (Steve, design 7.2). Ledger 44.
* `xlayout()`: spring (Fruchterman-Reingold), Kamada-Kawai, classical and
  non-metric MDS of geodesic distances, circle, random, grouped by an
  attribute, bipartite; the result is reused by label in `xplot(layout =)`.

## Chapter 14: testing hypotheses (issue #27)

* One permutation engine (`R/permute-internals.R`): every test reports
  UCINET's three proportions and counts p = (1 + count)/(1 + nperm)
  (ledger 40).
* `xregression()` and `xcorrelation()`: Node-level Regression, Y permutation
  of t; `nperm = 0` for the classical test.
* `xqap()`: QAP Correlation, all seven of the detailed analysis's measures.
* `xmrqap()`: Double Dekker semi-partialling (default) or Y permutation;
  `xlrqap()`: LR-QAP. UCINET issues 31 and 32, ledger 41.
* `xdensitybygroups(test = TRUE)`: the ANOVA density models (constant
  homophily, variable homophily, structural blockmodel), always fitted, with
  permutation p-values on request. UCINET issue 33, ledger 42.
* `xautoregression()`: network effects (lag) and disturbances (error) models
  by maximum likelihood, wrapping `sna::lnam()`, since UCINET has no routine
  (issue #28, ledger 43). Needs `sna` and `numDeriv`.

## Chapter 13: two-mode networks (issue #26)

* `xaffiliations()`: Data | Affiliations, all thirteen of the dialog's
  methods, including the SDSM backbone (Neal 2014), rows or columns, opposite-mode
  normalization; covariance divided by n (UCINET issue 30, ledger 38).
* `xbipartite()`: Transform | Bipartite, with each node's mode in
  `$attributes`.
* `xbicliques()`: UCINET's `biclique()`, in its order, with participation and
  co-membership per mode and the clustering of the book's Figure 13.4.
* `xdegree()`, `xcloseness()`, `xbetweenness()` and `xeigenvector()` take
  2-mode data, with `mode = "both"`, `"rows"` or `"cols"`, and report UCINET's
  2-Mode Centrality scores (ledger 37).

## Chapter 12: equivalence, blockmodels, core/periphery (issue #23)

* `xstructuralequivalence()`: UCINET's Profile similarity, every relation
  stacked into one profile, rows and columns, the five diagonal treatments
  (reciprocal swapping by default), seven measures, and UCINET's
  weighted-average clustering (size-weighted, which is `xhclust()`'s
  `"average"`).
* `xblockmodel()`: a given partition as a blockmodel: the blocked matrix,
  block values, an image matrix and UCINET's autocorrelation fit (ledger 34).
* `xcoreperiphery()`: the categorical and continuous models in one function,
  ported from UCINET's current code; reproducible under `seed` (ledger 35,
  UCINET issue 29). 2-mode waits on a decision.
* `xrege()`: White and Reitz's REGE as UCINET runs it (`sStdrege`), all
  relations, 3 iterations, clustered like the profile routine (ledger 36).

## Level of analysis and closeness centralization (23 September 2026, issue #20)

* A function returns the same fields whatever its arguments; arguments choose
  what is printed (SPEC addendum, 23 September 2026). Ledger entry 32.
* `xreciprocity()` is whole-network only. The node table is the new
  `xegoreciprocity()` (Network | Ego Networks | Egonet Reciprocity), and
  `xegonet()` gains its `Symmetric` column.
* `xhomophily()` no longer returns the mixing matrix; it is `xmixing()`'s.
* `xtransitivity()` always returns the triplet and the triad measures (the
  triad ratio as `Triad Transitivity`); `xegoaltersimilarity()` always returns
  every continuous measure; `xhclust()` always has a `Cluster` column;
  `xstructuralholes()` returns the same eleven columns under both models.
* `xgirvannewman()` keeps every partition down to isolates; `k` sets which are
  printed.
* `xcloseness()$summary` has a closeness centralization, from UCINET's legacy
  Closeness routine (ledger entry 31), and `xcentralization()` returns all
  four centralizations, with `measure = "closeness"` now available.
* Report objects gain `show_summary`, `show_columns` and `show_matrix_columns`.
* `xcommunities(net, ...)` runs all five community methods and returns a
  node-by-method membership table, with clusters and modularity per method; it
  no longer takes `method =` (Steve, issue #21).
* 1e aliases: `xNegativeDegreeCentrality()` is withdrawn (use `xdegree()` on
  the negative relation); `xNegativeWeightedCentrality()` runs
  `xpncentrality()` on the negated matrix (issue #21).
* The six ego-network routines take `ties =` instead of `direction =`, and
  `"undirected"` is now `"any"` (Steve; SPEC addendum; issue #22).
  `direction` stays in the centrality routines.
* `xinverseweighteddegree()`: UCINET's Inverse-Weighted Degree, with the three
  faults of UCINET issue 28 corrected (ledger entry 33; issue #22).

## Chapter 11: subgroups (23 September 2026)

* igraph moves from Suggests to Imports (design answer G1).
* `xcliques()`: maximal cliques in the order UCINET finds them (a step-for-step
  port of its Bron-Kerbosch), participation scores, the co-membership matrix
  and its average-link clustering. Weak (a tie either way) by default.
* `xfactions()`: UCINET's Factions, the tabu search with its four fit
  measures (Hamming, Phi, Modularity, Entailment). Delphi's random number
  generator is ported, so `seed =` reproduces UCINET's run.
* `xgirvannewman()`: ported natively, so tied edges are removed together as
  UCINET removes them; one partition per new component count, each with its
  modularity.
* `xlouvain()`: a native, deterministic port of UCINET's Louvain Method,
  without its two bugs (UCINET issue 26, ledger entry 27). 2-mode input waits
  on issue #18.
* `xfastgreedy()` and `xlabelpropagation()` on igraph (ledger entry 28).
* `xcommunities(method = )` runs any of the five and returns the same shape.
  Every partition routine reports `Cluster` and a `Modularity` computed the
  same way.
* The 1e Walktrap aliases stop and name `xcommunities()`; Walktrap is not in
  2.0 (design answer 11.5).
* Report objects gain `hide` (a matrix kept but not printed) and `epilogue`
  (lines printed last).
* Ledger entries 27-30; UCINET issue 27.
* Faster, same answers (issue #19): `xgirvannewman()` takes edge betweenness
  from `igraph::edge_betweenness()`; `xlouvain()` scores moves by the change in
  modularity; `xfactions()` scores moves from group totals and takes its
  starting distances from `igraph::distances()`. On a 200-node network the
  three went from 5.4, 4.8 and over 11 seconds to 0.2, 0.1 and 0.4. Tests hold
  each to the partitions of the straightforward version.

## Steve's answers of 23 September 2026

* `xmixing()`, new: Network | Mixing Tables. The observed mixing table, and
  the expected table and observed/expected ratio under all three of UCINET's
  models (Density, Configuration, Fixed outdegree) in one call.
* `xdensitybygroups()` now returns the density table only: its `model`
  argument and its Observed, Expected and Ratio tables have moved to
  `xmixing()`. `test =` stays for chapter 14. Ledger entry 26.
* `xeigenvector()` reports the eigenvector centralization, as a percentage,
  and `xcentralization(measure = "eigenvector")` returns it. Closeness has none
  to return: UCINET's Closeness dialog reports no centralization.
* `xnormalize()` now follows `Xstdize.pas`, the unit the Normalize menu runs,
  rather than `uNormalize.pas`: `"mean"` subtracts the mean instead of dividing
  by it; `constant` replaces zeros instead of being added to every cell; a row
  or column whose divisor is not positive comes back missing; `diagonal =
  FALSE` leaves the diagonal missing; `by = "both"` starts with the columns,
  stops when every margin is within tolerance of its target, and targets
  `nrow/ncol` for the column sums. New `method = "correspondence"`.
* `xhomophily(weighted = FALSE)` dichotomizes before every measure, not just
  the mixing matrix (UCINET issue 21).
* `xdichotomize()` accepts `elsevalue =` for `otherwise =`.
* `xhclust()` no longer prints the partition matrix, which UCINET saves but
  does not print; it is still in `$nodes`.
* Ledger entries 23-26; UCINET issue 25.

## Chapter 8: ego networks (23 September 2026)

* `xegonet()`: the sixteen columns of Egonet Basic Measures - size, ties,
  pairs, density, reciprocal distance, diameter, weak components, two-step
  reach, brokerage and ego betweenness - for the undirected, out- or
  in-neighbourhood. The crosswalk's `include_ego` is gone: the dialog has no
  such option.
* `xstructuralholes()`: effective size, efficiency, constraint, hierarchy,
  ego betweenness and the rest, with the dyadic redundancy and dyadic
  constraint matrices. UCINET's ego-network model by default, its
  whole-network model with `method = "whole"`; ledger entry 17 sets both
  beside `igraph::constraint()`.
* `xtiecomposition()` and `xvaluedtiecomposition()`: how each ego's ties are
  spread over the relations of a multi-relation network, and what their values
  are.
* `xaltercomposition()` and `xegoaltersimilarity()`: one function each for
  UCINET's categorical and continuous menu items, deciding which from the
  attribute (design question G3) unless `type =` says. The 1e aliases
  `xAlterCompositionCat()` and the rest set `type` for you.
* One `direction` argument across the chapter says which ties define the ego
  network, each function offering its own dialog's choices and default.
* Four UCINET bugs found and not copied: `dev/UCINET-ISSUES.md` issues 17-20,
  ledger entries 18-20. Ledger entry 21 records that these routines report the
  first relation of a multi-relation dataset, as every node-level routine here
  does, where UCINET loops over them all.

## Chapter 10: whole-network measures (23 September 2026)

* `xcohesion()`: the 33-measure block of Network | Whole-Network Measures,
  golden-tested against the existing Phase 0 density fixtures. `Components`
  there counts **strongly** connected components, and the K-core index and
  `Deg Centralization` describe the underlying undirected graph whatever
  `directed` says, both as UCINET does.
* `xreciprocity()`: the dyad and arc ratios, always both, with UCINET's six
  node-level proportions. Valued data are not dichotomized; see ledger entry 16
  for why the two halves of the report can then disagree.
* `xtransitivity()`: the twelve triplet measures, including the centred ones of
  Dekker, Krackhardt and Snijders (2019), or the triad counts under
  `method = "triads"`. The overall clustering coefficient is folded in and
  there is no node-level one (design question 10.2).
* `xcyclicality()`: the same two-paths closed the other way.
* `xcomponents()`: weak or strong, with membership, sizes and UCINET's
  heterogeneity figures. `Normalized heterogeneity` is the fragmentation of
  the network, which is the identity UCINET's log points out.
* `xcentralization()`: hands back the centrality routine's own figure rather
  than recomputing it. Degree and betweenness only for now: UCINET reports a
  closeness and an eigenvector centralization that `xcloseness()` and
  `xeigenvector()` do not carry, and no golden holds either figure.
* `xhomophily()`: the seven measures of Homophily | Categorical. Note that
  `weighted` affects only the mixing matrix, which is UCINET's behaviour.
* `xdensitybygroups()`: the density, observed, expected and ratio tables of
  Mixing Tables w/ Expected Values, under the Density model. `test =` arrives
  with chapter 14.
* `xkeyplayer` is dropped (design question 10.6) and its crosswalk row with it.
* Differences ledger entry 16; `dev/UCINET-ISSUES.md` issue 16.

## Chapter 5: transformations (22 September 2026)

* `xtranspose()`, `xdichotomize()`, `xsymmetrize()`, `xnormalize()` and
  `xrecode()`: the first of the chapter 5 transformations. Each returns a
  `xucinet` dataset rather than a report (design question G2), titled the way
  UCINET names the dataset it saves, with a `history` attribute carrying the
  figures the UCINET log prints.
* `xdichotomize()` follows the Transform | Dichotomize menu form: six
  operators, configurable `then` and `otherwise` values, and five ways to
  treat the diagonal, defaulting to the else-value as the dialog does. It can
  also choose the cutoff itself, by target `density` or by `method = "maxcor"`.
* `xsymmetrize()` offers all sixteen of the dialog's methods.
* `xgeodesic()`: geodesic distances, with UCINET's reciprocal transformation and
  its rules for unreachable pairs and the diagonal, which move together as the
  dialog's do. It returns a dataset, so `xmds(xgeodesic(net), type = "d")`
  works.
* `xsimilarities()`: all nineteen measures of Tools | Similarities & Distances,
  eleven similarities and eight distances, comparing rows, columns or
  relations. Note that UCINET's covariance divides by *n*, so it is not
  `stats::cov()`.
* `xattributetomatrix()`: all ten methods, including the `"sender"` and
  `"receiver"` forms a QAP regression wants as predictors.
* `xcombinenodes()`: aggregate a network by a partition, six statistics.
* `xmatch()`: put any number of networks and attribute tables on one node set.
* `xjoin()`, `xunpack()`, `xcombine()`, `xmultiplex()`: build, split, collapse
  and code multi-relation datasets.
* `ximpute()`: the nine Znidarsic et al. methods, and `xreplacemissing()` for
  Transform | Replace Missing Values.
* `xread()` and `xfromedgelist()` gain `duplicates = c("sum", "last", "error")`.
  **This changes what a repeated edge means:** duplicates are now summed, as the
  chapter 5 text says, where the reader previously kept the last value. An
  unweighted pair listed twice therefore comes back as 2. Pass
  `duplicates = "last"` for the old reading.
* Projects are not implemented (design question 5.11). `xCreateProject()` and
  the other three 1e project names still resolve, and stop with an explanation
  of what to do instead.
* Differences ledger entries 13, 14 and 15; `dev/UCINET-ISSUES.md` issue 15.
* `dev/COVERAGE.md`, regenerated by `dev/make-coverage.R`: every crosswalk row
  against its 2.0 function and how far along it is.

## Chapter 6: multivariate techniques (18 September 2026)

* `xmds()`: classical and non-metric multidimensional scaling of a proximity
  matrix, ported from borgworld's `bclassicalmds()` and `bnonmetricmds()`.
  `type=` is required. `xshepard()` draws the Shepard diagram of a non-metric
  result.
* `xcorrespondence()`: correspondence analysis, ported from borgworld's
  `bcorresp()`, with the total inertia computed from the full spectrum.
* `xhclust()`: Johnson's hierarchical clustering, ported from borgworld's
  `bhiclus()`, reported in UCINET's layout: text cluster diagram, one partition
  per distinct merge level, measures of cluster adequacy, cluster sizes.
* `as_xucinet()` accepts `dist` objects.
* `new_xucinet_output()` gains `fields` (header lines) and `preamble`
  (preformatted lines printed before the tables).
* Differences ledger entries 6-12.
