# xUcinet 2.0 — Design Specification

*Draft 2026-07-27. Status of each decision is marked PROPOSED (my recommendation, act unless overridden) or OPEN (needs Steve's call).*

## 1. Vision

An R package that is UCINET's twin: same concepts, same routine names (conceptually), same
numbers, same-looking output. A UCINET user should be able to move to R — and back — without
relearning anything except R punctuation. An instructor should be able to teach a course where
half the class uses UCINET and half uses xUcinet and everyone's answers match.

Secondary goals, in priority order:

1. **Easy to learn for non-R users.** Guessable syntax, aggressive defaults, forgiving inputs,
   error messages that teach.
2. **Consistent interface.** Learning three functions teaches you the other three hundred.
3. **Minimal typing.** `xdensity(net)` should just work.
4. **Fidelity.** Outputs numerically identical to UCINET wherever UCINET's formula is defensible.
   Where xUcinet improves on UCINET, the improvement gets back-ported to UCINET so they re-converge.

## 2. Non-goals

- Not a general-purpose graph library (igraph exists). We wrap/reuse, we don't compete.
- Not a GUI (possible later: RStudio addin / menu helper — out of scope for 2.0).
- Not NetDraw. Provide good default plots via ggraph/visNetwork, not a full interactive editor.
- No promise of scaling to million-node graphs. Target: classroom through serious-research sizes
  (up to ~10⁴–10⁵ nodes for cheap measures), same as UCINET.

## 3. Guiding principles

1. **UCINET numbers win.** When igraph/sna/statnet compute a measure differently (constraint,
   normalizations, treatment of isolates, disconnected-graph closeness, etc.), implement UCINET's
   formula natively rather than adopting theirs. Every intentional deviation goes in a public
   "Differences from UCINET" ledger (vignette), with a plan to reconcile.
2. **Accept anything, return something rich.** Every analysis function accepts a matrix,
   data frame, igraph object, statnet `network`, tidygraph object, xUcinet network object,
   or a UCINET dataset filename — coerced internally by one shared function.
3. **Original node order everywhere.** Node-level results print and return in input order,
   never sorted by value (matches UCINET convention and keeps rows alignable across measures).
4. **Print like UCINET, return like R.** The printed report mimics UCINET's output log (title,
   assumptions made, aligned numeric columns, ~3 decimals); the returned object is a proper R
   structure you can compute on.
5. **Defaults mirror UCINET's dialog defaults.** If UCINET's Degree dialog defaults to
   "treat as symmetric: auto", so does `xdegree()`.

## 4. Core design decisions

### D1. Core data object — PROPOSED

An S3 class **`xucinet`** that mirrors a UCINET dataset (##h/##d) in spirit:

```r
structure(list(
  data      = <matrix | 3-D array | named list of matrices>,  # multi-relation stacks
  rownames  = ..., colnames = ...,       # node labels (kept on the matrices too)
  mode      = "1-mode" | "2-mode",
  directed  = TRUE | FALSE | NA,          # NA = not yet determined; auto-detected on use
  title     = "...",                      # dataset name, used in printed output headers
  notes     = data.frame(date, text)      # optional; absent when there are none
), class = "xucinet")
```

- Constructors/coercers: `as_xucinet()` from matrix, data.frame (adjacency or edge list —
  auto-detected by shape), igraph, network, tbl_graph, and from a ##h filename.
- Exporters: `as_igraph()`, `as_network()`, `as_tbl_graph()`, `as.matrix()`.
- Plain matrices remain first-class citizens: every function `f(net, ...)` calls
  `as_xucinet(net)` internally, so users who live in matrix-land never see the class.
- Attributes (node covariates) live in ordinary data frames, matched to networks by row name —
  not buried inside the network object. (See D2 for the project bundle.)
- **Notes (Steve, 2 Oct 2026; issue #35).** A dataset may carry dated notes: what was
  corrected and when, where the data came from. `$notes` is a data frame with character
  columns `date` (`YYYY-MM-DD`) and `text`, one row per note, oldest first; the element is
  absent, not `NULL`-valued, when there are none. Reached with `xnotes(x)` and set with
  `xnotes(x) <- value` (a data frame, a character vector dated today, or `NULL`). Kept by
  `as_xucinet()`, subsetting, the transformations (which edit the object in place) and the
  routines that rebuild a network of the same nodes (`xunpack`, `xcombine`, `xmultiplex`).
  `print()` shows `Notes: n (see xnotes(x))`. Read and written in `.uci` (schema 1.1, D6);
  the `##h`/`##d` pair has no room for them, so writing it drops them without a warning.
  The shipped `supremecourt` carries one (the 2026 corrections).

Why not igraph as the core: igraph objects hide the matrix, drop dimnames semantics UCINET
relies on, and make "identical output" harder. Why not bare matrices: no home for mode/
directedness/title/multi-relation metadata.

### D2. The "project" concept — RESOLVED (demoted)

Old xUCINET bundled networks + attributes into a "project" list (mirroring a UCINET folder of
files). Keep the concept but make it trivial: a project is just a named list with class
`xucinet_project`; `xcreateproject()`, `xaddtoproject()` survive as conveniences; **no function
requires a project**. All analysis functions take the network directly.

Steve confirmed that the project structure was friction. It is therefore supported for book
compatibility but not featured.

### D3. Function naming — RESOLVED (2026-07-27): all lowercase

**Package-wide invariant: everything the user types is lowercase — no shift key, ever.**
Function names, argument names, argument values, dataset names. Rationale: kills the #1
beginner failure (case errors → "could not find function"), matches UCINET's case-insensitive
CLI, matches Steve's typing preference; solid precedent in base R (`rownames`, `tolower`)
and igraph.

- **`x` prefix + run-together lowercase**: `xdensity()`, `xdegree()`, `xconcor()`,
  `xqapcorr()`. The prefix is the discoverability mechanism: type `x` + Tab and the whole
  package unfolds.
- **Keep names as short as guessability allows** (UCINET CLI names are the model) —
  run-together lowercase gets hard to scan when long, so brevity is part of the convention.
  Unavoidably long names just stay dense (`xstructuralholes`).
- Names track UCINET menu/CLI names, not igraph's: `xstructuralholes`, not `constraint`.
- One routine = one function. UCINET dialog checkboxes become arguments, not separate functions.
- No obligation to v0.x CamelCase names (clean break per D8).
- Datasets lowercase too: `campnet`, `davis`, `sampson`, `zachary`, `hightech`, plus the rest
  of the classic UCINET stable.

### D4. Argument grammar — PROPOSED

Fixed vocabulary, used identically everywhere. First argument is always the network.

| Argument | Meaning | Default |
|---|---|---|
| `net` | the network (any accepted form) | required |
| `relation` | which matrix in a multi-relation stack (index or name) | all / 1 as appropriate |
| `directed` | override auto-detection | `NULL` = auto-detect from symmetry, report assumption in output |
| `weighted` | use values vs. dichotomize | routine-appropriate UCINET default; auto-binarize **with the same warning UCINET prints** |
| `normalize` | normalized version of measure | UCINET's dialog default |
| `direction` | which version of a node measure: `"out"` or `"in"` (centrality routines) | UCINET's dialog default |
| `ties` | which of ego's ties define the neighbourhood or are counted (ego-network routines): `"out"`, `"in"`, `"reciprocated"`, `"any"`; the tie-composition routines add `"both"` and `"equal"` | UCINET's dialog default |
| `mode` | for 2-mode data: `"rows"`, `"cols"`, `"both"` | `"both"` |
| `attribute` | node attribute vector / column name / `data$column` | — |
| `nperm` | permutations for tests | UCINET's default (e.g. 5000 for QAP) |
| `seed` | RNG seed | `NULL` |
| `save` | dataset name → writes ##h/##d (and/or into project) like UCINET's Output dataset box | `NULL` = don't write |

Rules: no abbreviations users must memorize (`normalize`, not `norm`); all options are lowercase
strings matched with partial + case-insensitive matching (`mode="r"` works); logicals accept
TRUE/FALSE only. Every function's help page shows the corresponding UCINET menu path and the
default-laden one-liner first.

### D5. Output contract — AGREED (2026-07-27), with clarifications

Every analysis function returns an object of class `xucinet_output` (plus a routine-specific
subclass) containing, as applicable:

```r
res <- xdegree(net)
res              # autoprints the UCINET-style report
res$nodes        # node-level data frame, ORIGINAL node order
res$summary      # descriptive-stats block (mean, sd, min, max, ...)
res$matrix       # matrix-valued results (distances, similarities, permuted/blocked matrices)
res$assumptions  # what auto-detection decided (directedness, binarized, etc.)
res$call         # how it was produced
```

- **Autoprint semantics (confirmed):** `xcentrality(net)` typed alone auto-prints the full
  UCINET-style report (menu-interface feel); `x <- xcentrality(net)` is silent — typing `x`
  later replays the report. Standard R visibility rules; no extra machinery.
- **"Original node order" defined:** the storage order of the input dataset (matrix row
  1..n / label order in the ##h file). Node-level tables never sort by value by default;
  an optional `sort=` argument offers sorted display.
- **Multiple matrices:** `res$matrices` is a named list; `print()` renders each as its own
  titled section in UCINET-log order (e.g. structural holes: node table, then dyadic
  redundancy, then constraint; CONCOR: partition, permuted/blocked matrix, density tables).
  Multi-relation input → one labeled section per relation. `xsave()` writes same-dimension
  results as a multi-relation stack or as separate datasets with UCINET-style derived names
  (`campnet-geo`).
- `print()` reproduces the UCINET output log format: title line, input dataset name,
  assumption notes, aligned columns, 3-decimal rounding (display only — stored values full
  precision). Where feasible, byte-similar to UCINET's text output.
- Shared methods for the whole package: `print`, `summary`, `as.data.frame`, `plot` (where
  sensible), `xsave(res, "name")`.
- **Session log parity — OPEN:** UCINET appends every routine's output to a running log.
  Optional `xlogfile("mylog.txt")` that tees all printed reports to a text file. Cheap to build,
  very UCINET-ish. Recommend yes.

### D6. File interoperability — AGREED (the linchpin), plus new `.uci` format

**New single-file JSON format `.uci` (agreed direction 2026-07-27; schema to be drafted):**
Steve has long intended to move UCINET's native format to JSON; doing it now lets the schema
be defined once and implemented in both programs simultaneously. Contents: matrix payload
(dense, or sparse edge-list for large networks), labels, mode, directedness, multi-relation
stacks, node attributes, schema version, provenance. xUcinet reads/writes both formats from
day one with `.uci` as its default save; UCINET gets reader/writer in a future update
(XE7 System.JSON quirks known and workable, or a small dedicated writer for speed) and stays
backward compatible with ##h/##d forever. ##h/##d support in xUcinet remains mandatory
regardless — decades of existing datasets.

**Schema versions.** The schema is `inst/schema/uci-<version>.json`, with the worked example
`campnet-example.uci` beside it. A minor version only adds optional keys, so a reader of an
earlier minor version reads a later file whole except for the keys it does not know; a
reader refuses only a major version it does not know. xucinet reads any 1.x and writes the
current version. 1.0 was the first draft (Sep 2026). **1.1 (2 Oct 2026; issue #35)** added
the optional top-level `notes`: an array of `{"date": "YYYY-MM-DD", "text": "..."}`, oldest
first, omitted when there are none. Notes travel with the data from file to file, unlike
`provenance`, which describes the file. UCINET should read and write them when it gains
`.uci` support (dev/UCINET-ISSUES.md, entry 44).

- **Native, full-fidelity read/write of UCINET ##h/##d files in pure R.** This is what makes
  "switch back and forth" real. The exact binary format will be ported from the Delphi source
  (`utucdataset.pas` / G2Tools) — we own the reference implementation, so this can be exact,
  including labels, multi-relation stacks, and missing-value codes.
- Missing values: UCINET's `>= 1e37` convention maps to R `NA` on read; `NA` writes as `1e38`
  (bna) so UCINET reads it as missing. Users never see 1e37/1e38.
- Also read: DL (all the format families the Data Importer handles), VNA, Excel, edge-list CSV.
- Also write: DL, VNA, Excel.
- `xreaducinet("campnet")` / `xsaveucinet(net, "campnet-sym")`, plus filename-as-`net`
  convenience: `xdensity("campnet")` loads then computes, exactly like the UCINET CLI.

### D7. Formula fidelity & the differences ledger — PROPOSED

- Implementation strategy per routine, in order of preference:
  1. Delegate to igraph/sna **only after verifying numeric identity** with UCINET on the golden
     test suite (including edge cases: isolates, disconnected graphs, self-loops, valued ties,
     directed asymmetry).
  2. Otherwise implement natively in R (vectorized; Rcpp only if profiling demands it).
- Known danger zones to implement natively from the start: Burt constraint/structural holes
  (igraph differs), closeness on disconnected graphs (UCINET's options), betweenness
  normalization conventions, eigenvector scaling, flow betweenness, reciprocity definitions,
  E-I index, brokerage, CONCOR, core/periphery, REGE, all the QAP/MRQAP machinery
  (semi-partialling variants), and anything involving UCINET-specific options igraph lacks.
- The **Differences vignette** lists every place xUcinet ≠ UCINET or xUcinet ≠ igraph/sna,
  with formulas and citations. When xUcinet deliberately improves on UCINET, the entry carries
  a "UCINET catch-up planned" flag (per the stated policy of updating UCINET to match).

### D8. Backward compatibility with v0.x / the book — RESOLVED (2026-07-27)

Joint project: **Filip Agneessens is a coauthor.** The package targets the **next edition of
the book**, so the syntax may be redesigned freely — no obligation to preserve v0.x names or
signatures (keep them where they're already good). Old-edition readers stay on old xUCINET
0.x; new-edition readers use 2.0. Version 2.0.0.

Package name: **`xucinet`** (all lowercase, per the D3 everything-lowercase invariant).

### D9. Dependencies — PROPOSED

- **Imports (hard):** keep minimal — `Matrix` (sparse), maybe nothing else beyond base.
- **Used-if-verified (Imports or Suggests per routine):** `igraph`, `sna` (Butts's formulas
  often match UCINET's — check first, it saves native implementations), `blockmodeling`,
  `ergm` (only if we expose ERGM at all — OPEN; recommend deferring to statnet and just
  documenting the bridge), `ggraph`/`ggplot2`, `visNetwork`, `readxl`/`writexl`.
- No tidyverse hard dependency; pipe-friendly but base-R at the core. Works on a clean R
  install with one `install.packages()`.

### D10. Auto-transformation policy — PROPOSED

UCINET's habit of "this routine needs binary symmetric data — I dichotomized/symmetrized for
you (warning)" is a big part of its beginner-friendliness. Replicate it: routines that require
binary/symmetric input transform automatically, print the same notice UCINET does, and record
it in `res$assumptions`. Argument overrides (`weighted=`, `directed=`, `symmetrize=`) let users
take control.

### D11. Two-mode and multi-relation — PROPOSED

- 2-mode is a first-class citizen (as in UCINET): `mode="rows"/"cols"/"both"` argument,
  2-mode-aware variants where UCINET has them (2-mode centrality, bipartite core/periphery,
  dual projection, SDSM/backbone extraction, 2-mode Louvain — matching the recent UCINET
  additions).
- Multi-relation stacks (Sampson, KnokeBureaucracies): `relation=` selects; routines that
  operate per-relation loop and label output sections like UCINET does.

### D12. Randomness & tests — PROPOSED

All permutation/bootstrap routines: `nperm` defaults matching UCINET dialogs, `seed=` argument,
p-values defined exactly as UCINET defines them (proportion as extreme, same tail conventions —
including the recent 1-vs-2-tailed QAP options). Document that UCINET and R RNGs differ, so
p-values match in distribution, not digit-for-digit.

### D13. Visualization — PROPOSED

`xplot(net, node_color=, node_size=, edge_width=, layout=, interactive=FALSE)` — one function,
ggraph backend (visNetwork when `interactive=TRUE`), defaults chosen to look like a clean
NetDraw/UCINET-Draw picture (spring embedding, labels on, sensible sizes). Measure outputs plug
in directly: `xplot(net, node_size = xdegree(net))`. Not a NetDraw replacement.

### D14. Error handling & learnability — PROPOSED

- Argument checking up front with messages that say what to do:
  `"'net' has 3 columns and looks like an edge list; expected sender, receiver[, weight]. Did you mean xfromedgelist()?"`
- Misspelled argument detection (partial matching plus "did you mean `normalize=`?").
- `xhelp("degree")` — fuzzy finder from UCINET menu names / plain English to functions.
- Every example in every help page runs on a shipped dataset in one line.

### D15. Licensing & distribution — PROPOSED

- GPL-3 (ecosystem-compatible with igraph/sna/blockmodeling; no obstacle to porting logic from
  UCINET's own source since Steve owns it).
- Host at **github.com/stephenborgatti/xucinet**. pkgdown site on
  GitHub Pages; `remotes::install_github()` from day one; **r-universe** for binary installs
  without users needing Rtools (worth it — the target audience won't have Rtools); CRAN once
  the API stabilizes (end of Phase 5). Book website updated to point at GitHub.

## 5. Testing & fidelity infrastructure

The decisive advantage: we own UCINET and its CLI. So:

0. **Console CLI (`ucinetcl`) — agreed to pursue:** a new `{$APPTYPE CONSOLE}` Delphi target
   linking the existing CLI machinery (Xalgebra dispatch → Xdpmat/Xdpfunc/Xdpman), settings
   via tmeminifile, log stream redirected to stdout/file, commands fed from a script file.
   Compilable with dcc32 and runnable headlessly, which makes golden-fixture generation fully
   automated (Claude can regenerate and verify fixtures itself while porting routines).
   Risks: VCL linkage (fine if no form is shown) and CLI paths that secretly pop dialogs —
   flush out via a compile-and-run spike. UCINET-side task; the single best enabler for the
   fidelity program.
1. **Golden fixtures:** a UCINET CLI script runs every ported routine over a fixed battery of
   datasets (campnet, Sampson, Davis, Zachary, plus adversarial cases: isolates, disconnected,
   self-loops, valued, asymmetric, missing values, 2-mode, multi-relation) and dumps outputs.
2. **testthat** compares xUcinet values to fixtures at 1e-6 tolerance; a subset also compares
   *printed* output text near-verbatim.
3. Fixtures are versioned with the UCINET build that generated them; regenerating them is one
   script, so when UCINET catches up to an xUcinet improvement, tests re-sync.
4. Standard CI (GitHub Actions: R CMD check on win/mac/linux, oldrel/release/devel) runs value
   tests against stored fixtures; fixture generation itself stays a manual Windows-side step.

## 6. Decisions log & remaining open questions

Resolved 2026-07-27 (discussion with Steve):
- Joint project, Filip Agneessens coauthor; targets next book edition; syntax free to change
  (old edition → old xUCINET 0.x). Version 2.0.0. (D8)
- Core data object (D1/D2), argument grammar (D4), output contract incl. autoprint +
  original-order + multi-matrix sections (D5), formula-fidelity policy (D7), auto-transform
  with UCINET-style warnings (D10): agreed as specced.
- Original node order confirmed as the default everywhere; Steve: UCINET itself should
  probably stop sorting outputs by value ("it probably confuses people") — logged as a
  UCINET-side catch-up item (audit routines that sort node-level tables, switch to storage
  order, keep any sort option opt-in).
- New `.uci` JSON format: yes, now — schema defined jointly for UCINET + xUcinet (D6).
- Console CLI `ucinetcl` for automated golden generation: agreed in principle, **deferred** —
  Steve will schedule it later. Until then, golden fixtures are generated manually via the
  GUI/CLI on the Windows side.
- **Delphi upgrade planned:** Steve is buying a powerful new machine and installing current
  Delphi, which becomes the UCINET development machine (migration from XE7, with Claude's
  help). Runs in parallel with xUcinet; it's acceptable for UCINET-side changes (.uci
  reader/writer, unsorted outputs, catch-up items) to land later than the R package.
- xplot scope confirmed: plotting is a function (static ggraph / visNetwork widget), not a
  NetDraw-like interactive application.

- GitHub account: **stephenborgatti** → repo github.com/stephenborgatti/xucinet.
- Package name: **`xucinet`** — all lowercase, matching the D3 everything-lowercase
  invariant (function names, arguments, values, datasets, package). Confirmed by Steve.
- v0.x "project" structure: demote to supported-for-book-compatibility, not featured; Steve
  confirmed that the project structure was friction. (D2)

Still open:
1. Session log file feature `xlogfile()` (recommend yes).
2. ERGM/ALAAM exposure: wrap statnet minimally, or leave out of 2.0? (Recommend: out of 2.0,
   document the `as_network()` bridge.)
3. Scope confirmation for Phase 1 (see PLAN.md) — anything that must move earlier?

---

## Addendum, 6 September 2026 — output conventions for node-level routines (chapter 9)

Phase 0's only routine was whole-network, so nothing in it exercised `$nodes`. These are
Steve's decisions, taken before the chapter 9 centrality routines were written, and they
bind every node-level routine in the package rather than centrality alone.

1. **Column headings.** `$nodes` uses UCINET's own headings exactly as UCINET writes them,
   not tidied or expanded versions. For degree, from `store()` in `uc_DegreeCentrality.pas`,
   that is `Degree` for symmetric data and `Outdeg` / `Indeg` for directed, with the
   normalized pass calling `store('n')` — so `nDegree`, `nOutdeg`, `nIndeg`. Not
   `NrmDegree`, and there is no `Share` column in that routine at all. (My earlier note
   saying otherwise was from memory of an older UCINET; Steve confirmed the current
   spelling on 6 September 2026.)

   The normalized column is **always present**, not conditional on `normalize = TRUE`;
   `normalize` selects what is reported as the primary value, not whether the normalized
   column exists. Directed data yields **four** columns rather than a symmetric two.

   That is a **deliberate simplification** of the dialog, recorded as such. UCINET builds
   the table conditionally: the raw columns appear only if *Output raw totals* is ticked and
   the normalized ones only if *Output averages (normalized)* is, so the four-column table
   is the default tick state and not an invariant. We always emit all four and let the user
   ignore what they do not want, rather than making the shape of `$nodes` depend on
   arguments. Ledger entry 5.

2. **Order and statistics.** `sort = NULL`, the default, prints in original node order, per
   D5. `sort = "descending"` gives UCINET's conventional view. The descriptive-statistics
   block is computed on the **full table, before any sorting or subsetting**, so that
   changing `sort` never changes a reported mean or standard deviation.

3. **Centralization.** Goes in `$summary`, and is reported under UCINET's own conditions.
   It is not a `Network Centralization = x%` line: `uc_DegreeCentrality.pas` prints a second
   titled matrix, `Graph Centralization -- as proportion, not percentage`, with column
   `Centralization` for symmetric data and `Out-Centralization` / `In-Centralization` for
   directed, rendered at four decimals — `cz.displayasmatrix(log.stream, 0, 4)`. A
   proportion, not a percentage.

   UCINET's conditions include *when it is computed at all*: `runcentralization` is called
   inside the `raw.Checked` branch, so unticking raw totals produces no centralization.
   Since we always emit the raw columns (decision 1), we always have it for the measures
   UCINET has it for, and it is absent from `$summary` where UCINET has none rather than
   invented by us.

   For degree the formula is `(n·max − Σ) / (n−1)(n−2)` symmetric and `/ (n−1)²` directed,
   with an optional weighted variant that divides by the maximum observed value.
   Normalization divides by `n−1`, or `maxval·(n−1)` under *Weighted normalization*.

4. **Closeness.** *Answered by the 7 September 2026 golden run, and no longer open.*

   The dialog has no method selector: it reports all three measures together, and it prints
   the options it used, so nothing here has to be remembered or guessed. The defaults, from
   the log and confirming `uc_ClosenessMeasures.dfm` exactly:

   ```
   (Freeman) Set undefined distances to:       Max observed distance plus 1
   (Freeman) Output options:                   Divide totals into N-1 (Freeman normalization)
   (Valente-Forman) Handle undefined distances:Set reverse distance to zero
   (Valente-Forman) Output options:            Divide averages by diameter
   (Reciprocal) Handle undefined distances:    Set reciprocal distance to zero
   (Reciprocal) Output options:                Averages
   ```

   All three reproduce from the geodesics on `g9_disc`, to within the single precision the
   fixtures are stored at:

   - **Freeman** — undefined distances set to *max observed distance + 1*, then
     `(n - 1) / sum(d)`. For `g9_disc` the max observed distance is 3, so unreachable pairs
     count 4. `n1` has four neighbours at distance 1 and seven unreachable: `4 + 7·4 = 32`,
     and `11/32 = 0.34375`.
   - **Valente-Foreman** — reverse distance `diameter + 1 - d`, zero where unreachable,
     averaged over `n - 1`, then divided by the diameter.
   - **Reciprocal** — `1/d`, zero where unreachable, averaged over `n - 1`.

   Column headings are `FreeClo`, `ValClo`, `RecipClo` when the data are symmetric, and
   `OutClose`, `InClose`, `OutValClo`, `InValClo`, `OutRecipClo`, `InRecipClo` when they are
   not. Note the asymmetry in UCINET's own naming: the Freeman columns become `OutClose` and
   `InClose`, not `OutFreeClo`.

   Steve does not know which options the book's own chapter 9 tables were produced with. We
   do not need to: `xcloseness()` defaults to the six above, and any book table that
   disagrees can be identified by which of the four Freeman conventions reproduces it.

5. **Multi-relation input.** With `relation` omitted on a multi-relation dataset, a routine
   reports **one section per relation** — it does not pick the first, and does not refuse.
   `xdegree(net, relation = "negative")` is therefore the form the `xNegativeDegree` and
   `xNegativeTieDegree` alias messages promise, and it works.

6. **2-mode data.** `mode` selects the margin, and the normalization denominator is the size
   of the **opposite** mode. *Confirmed by the 7 September run:* in `g9m_2mode_davis`,
   EVELYN's degree is 0.571 = 8/14, normalized by the number of events, and E1's is
   0.167 = 3/18, normalized by the number of women. The routine reports rows and columns as
   two separate tables with columns `Degree`, `2-Local`, `Closeness`, `Betweenness`,
   `Eigenvector`, and notes that closeness and betweenness are computed on binarized data
   while the rest use values.

   Average degree in `xdensity()` moved twice and has settled on UCINET's own figure —
   ties over the number of nodes in both modes, 89/32 for davis — with the two per-margin
   averages printed beside it. See ledger entry 2 for the full history; it is worth reading
   before anyone re-opens the question.

7. **`xcentrality`** (UCINET's *Multiple Measures Suite*) returns **one `$nodes` table with a
   column per measure**, each computed by the individual routine rather than reimplemented,
   so the suite and the single-measure functions cannot disagree. A measure undefined for the
   input yields an **NA column plus a line in `$assumptions`** saying why, rather than being
   dropped from the table.

**Where the layout comes from.** Settled 6 September 2026, on Steve's challenge: from the
Delphi source, not from sampling an output log. Everything a centrality routine prints comes
from two shared places — the `tlogfile` header helpers, where `putstr` right-pads the label
to the single constant `pwidth`, and `tmat.display` in `utmat.pas`, which is the algorithm
`cat_uci_matrix()` reproduces (a six-wide row-index field, `binbywidth` chopping over-wide
column labels into value-width chunks, `pad` = `lpad` so the chunks are right-aligned,
per-column widths, then the dashed rule). A log shows one path through a routine that
branches on six dialog controls; the source shows all of them. The units involved are
vendored in `inst/reference/delphi/`, as the format units were for issue #3.

The golden logs are still wanted, for numbers at full precision and as a check that the
source tree matches the installed binary — but they are the oracle, not the specification.

Standing from the Phase 0 report and unchanged: eigenvector scaling and betweenness
normalization follow UCINET, pinned by goldens rather than argued from theory; all thirteen
chapter 9 routines are implemented natively, with igraph consulted only as a cross-check,
since D7 names closeness, betweenness normalization and eigenvector scaling as danger zones
and PN, induced, beta-reach and reach-betweenness have no igraph equivalent at all.

---

## Addendum, 18 September 2026 — proximity routines (chapter 6)

Steve's decisions for `xmds()`, `xcorrespondence()` and `xhclust()`, taken in a
Cowork session from `dev/design/ch06-questions.md` (answers recorded at the top
of that file), before the routines were written the same day.

1. **`x`, not `net`, for proximity input.** D4 says the first argument is `net`.
   Routines whose input is a proximity matrix rather than a network — a
   distance matrix, a correlation matrix, a table for correspondence analysis —
   name it `x`, because the thing passed in is often not a network at all.
   Everything else about D4 holds, including the `xnet(x, substitute(x))` first
   line, which keeps the caller's expression as the dataset title.

2. **Vocabulary added to D4.** `type` (`"similarities"` / `"dissimilarities"`,
   required where it appears, never inferred), `dim` (number of dimensions),
   `k` (number of clusters), `method` (the algorithm variant: linkage, or
   classical vs non-metric), `labels` (point labels for a plot). Later routines
   reuse these rather than inventing `nclusters`, `linkage` or `dims`.

3. **Source is borgworld, report is UCINET's.** The numbers come from Steve's
   borgworld code (vendored in `inst/reference/borgworld/` with the commit each
   file was copied from); the printed report follows UCINET's log, including
   the text cluster diagram ported from `Udendro.pas`. Where the two compute
   different things the choice is recorded in `inst/DIFFERENCES.md` (entries
   6–12).

4. **One conversion rule.** Similarities become dissimilarities as `max - x`
   with the maximum over the off-diagonal cells, in every routine.

5. **D13 narrowed.** `xplot()` is for networks (nodes, edges, layouts) and is
   ggraph-backed when it lands. Measure and scaling plots — MDS maps, CA maps,
   dendrograms, Shepard diagrams — are base graphics drawn through the shared
   `plot_coords()` in `R/proximity-internals.R`, so they need no dependency and
   render identically under Rscript, RStudio and knitr. `plot = TRUE` returns
   the result invisibly.

6. **Output object additions.** `new_xucinet_output()` gains `fields` (named
   header lines printed before `Input dataset:`, for UCINET's `Method:` and
   `Type of Data:` lines) and `preamble` (preformatted lines printed after the
   header, for the cluster diagram). Anything with one row per pair, such as
   Shepard data, lives in its own slot (`res$shepard`) rather than `$matrices`,
   which `print()` renders in full.

7. **`save =` deferred.** D4 lists it, no routine has it yet; it lands for every
   routine at once rather than starting with chapter 6.

---

## Addendum, 23 September 2026 — level of analysis

Steve's decision, 23 September 2026. It binds every exported analysis function.

1. **A function is named and placed by the level of its main result**: whole network,
   group, node (including ego network), or dyad. The pkgdown reference groups and
   `xhelp()` follow the same levels.
2. **A function may include short summaries of its main result at a higher level.**
   Examples: centralization in the `$summary` of a centrality routine (chapter 9
   addendum, item 3); the frequency distribution of distances beside the geodesic
   distance matrix; the descriptive-statistics block under a node table. These are
   computed from the function's own result, and they are short.
3. **A function never includes a table at a lower level.** A whole-network routine does
   not return a node table; a quantity at a lower level gets its own function at that
   level, or a column in an existing function at that level when it is the same number.
   This is why there is no node-level clustering coefficient in `xtransitivity()`
   (question 10.2; `dev/UCINET-ISSUES.md` issue 16).
4. **The slot structure never depends on arguments.** Which slots an object has, and
   the columns of each table, are fixed for a given function and type of input
   (1-mode or 2-mode, directed or not). No argument of the `type = "global"/"local"`
   kind that changes the shape of the result.

Consequences:

- A function that summarizes the output of another (for example `xcentralization()`)
  reads the summary from that function rather than computing it again, so the two
  cannot disagree (question 10.5). `xcentralization()` therefore covers a measure only
  when the centrality routine for that measure reports its centralization; `xcloseness()`
  and `xeigenvector()` are to gain theirs (Steve, 23 September 2026). `xeigenvector()`'s
  comes from the current Eigenvector dialog. `xcloseness()`'s comes from UCINET's legacy
  Closeness routine, since the current Closeness dialog prints none; it is checked against
  `runcentralization` in `Xdpmat.pas`, and the ledger records where it comes from.
- Where a UCINET routine returns results at a lower level than its menu position (the
  Clustering Coefficient routine's node column is the known case), xucinet does not
  reproduce it, and `inst/DIFFERENCES.md` records the difference.
- Each help page cross-references the functions for the same concept at other levels.

Further decisions, 23 September 2026 (Steve, on the audit in `dev/STATUS.md`, open
question 2):

5. **Arguments choose what is printed, not what exists.** An argument may change the
   values a function computes, or what its report prints, but not which slots or columns
   the object has. Where an argument chooses among several outputs, the function computes
   all of them and the argument controls only the printed report (or is dropped). Where an
   output is undefined for the data, its column is present and missing.
6. **Named exception: `xstructuralholes()`.** Its dyadic matrices (dyadic constraint,
   redundancy and the like) sit beside the node table. Burt's measures are defined through
   these dyadic terms, section 8.6.1 explains constraint through them, and D5 lists them
   as part of the routine's output. The exception covers the dyadic matrices only; rule 4
   and item 5 still apply to the function's columns. It is an exception, not a principle:
   "a lower-level table is allowed when the main result decomposes into it" would also
   readmit the node-level clustering coefficient, whose mean is the overall coefficient.
   Any further exception is added here by name.

   **Second named exception: `xcliques()`** (Steve, 23 September 2026, accepting Cowork's
   recommendation). Its actor-by-actor co-membership matrix (dyad level) sits beside the
   cliques. Chapter 11 uses it (the bimodal method and the clustering of the
   co-membership matrix), the crosswalk names `xcliques(net)$comembership`, and UCINET's
   Cliques routine computes it, saves it and clusters it, though it no longer prints the
   matrix itself. As with structural holes, the exception covers that matrix only.

Applications (23 September 2026):

- `xhomophily()` drops its mixing matrix; `xmixing()` provides it.
- `xreciprocity()` drops its node table. UCINET's node-level reciprocity table becomes
  `xegoreciprocity()`, and its Symmetric column is also a column of `xegonet()` (Steve,
  issue #20).
- `xreciprocity()` always returns both the dyad-based and the arc-based ratio (as design
  answer 10.1 said); `method` sets which is printed first.
- `xtransitivity()` always returns both the triplet and the triad version; `method` sets
  what is printed.
- `xegoaltersimilarity()` always returns a column for every measure; `method` sets what is
  printed.
- `xcentralization()` returns all four centralizations in one row, missing where a measure
  has none; `measure` sets what is printed.
- `xhclust()` always has a `Cluster` column, missing when `k = NULL`.
- `xstructuralholes(method)`: fixed columns; `method` changes values only.
- `xgirvannewman()` returns a partition column for every component count it reaches;
  `k` sets only which partitions are printed (Steve, 23 September 2026, accepting
  Cowork's recommendation).
- Input-driven differences are not affected: attribute type (`xaltercomposition`,
  `xegoaltersimilarity`), the set of relations (`xtiecomposition`), and `dim` (`xmds`,
  `xcorrespondence`).

---

## Addendum, 23 September 2026 — `ties` for the ego-network routines

Steve's decision, 23 September 2026 (STATUS open question 3). The ego-network routines
(`xegonet`, `xaltercomposition`, `xegoaltersimilarity`, `xstructuralholes`,
`xtiecomposition`, `xvaluedtiecomposition`) take `ties =`, not `direction =`. The argument
says which of ego's ties qualify, so `ties = "in"` means ego's incoming ties.

- `"out"`: ego's outgoing ties; `"in"`: ego's incoming ties; `"reciprocated"`: ties in
  both directions; `"any"`: a tie in either direction, counted once (the value called
  `"undirected"` until now).
- The two tie-composition routines also offer `"both"` (outgoing and incoming counted
  separately, so a reciprocated tie counts twice) and `"equal"` (reciprocated with the
  same value both ways). Their help pages spell out the difference between `"any"` and
  `"both"`.
- `direction` stays in the centrality routines (`xbeta`, `xreach`, `xbetareach`, ...),
  where it chooses between in- and out-versions of a node measure. The two names are both
  in D4.
- Defaults are unchanged: each follows its UCINET dialog (`"any"` for most, `"out"` for
  `xvaluedtiecomposition` and `xegoaltersimilarity`).

## Addendum 24 Nov 2026: attribute lookup order (Steve, #58)

An attribute given by name (`attribute =`, `partition =`, `nodecolor =`, ...) is looked up
first in `data =` and then in the network's own `$attributes`. What the user passes in the
call wins over what the network carries. This revises G3 of
`dev/design/remaining-chapters-questions.md`, which had the network first. A name found in
neither is an error that lists the columns of both. The wider plan for attributes and
node-level results is `dev/design/attributes-plan.md` (decided 25 Nov).

## Addendum 25 Nov 2026: node attributes (Steve, `dev/design/attributes-plan.md`)

- Reports answer `$` with their node columns after their own parts (`cent$eigenvector`);
  `data =` accepts a report.
- Node-table and attribute column names are lowercase valid R names; the UCINET headings
  are kept for printing; name lookups ignore case.
- Shipped networks carry their attributes in `$attributes`, joined by label; the `_attr`
  objects keep shipping, built from the same source.
- A 2-mode network's `$attributes` is one table over all nodes, rows then columns, with a
  `mode` column; a variable of one mode is NA for the other; labels are unique across modes.
  Users give one table per mode and never build the stacked table themselves.
- Node values given with labels are matched by label; a node without a value is missing
  (#59).

### Implementation of the lowercase names (26 Nov 2026, #61)

- `new_xucinet_output()` renames the node table's columns with `r_name()` (lowercase, `%` to
  `pct`, `*` to `star`, other symbols dropped, a single leading digit spelled out:
  `2StepReach` -> `twostepreach`) and keeps the UCINET headings in `attr(, "headings")`. Routines
  keep building their tables under UCINET's headings; a routine that wants a different R name
  sets the headings itself (`xhclust`: `level1`...; `xbeta`: `beta`).
- `print()` shows the headings; `sort =` and `show_columns` accept either.
- Node tables and the shipped `_attr` tables have class `c("xucinet_nodes", "data.frame")`.
  `$`, `[[` and `[` also find a column by any case of its name or by its heading. xucinet's
  formula routines rename a column to the formula's spelling when only that match exists.
  Base R formulas (`lm()`) need the lowercase names.
- Variables read from a user's own files keep the user's names.

### Implementation of attached attributes (27 Nov 2026, #62)

- `data-raw/attach-attributes.R` attaches each `_attr` table to its network with `xmatch()`
  (by label) and is sourced by every builder; `campnet` carries `camp92_attr`.
- `xmatch(net, rows =, cols =, attach = TRUE)` builds a 2-mode network's stacked table:
  `mode` first (`"row"`, `"col"`), then the union of both tables' columns; a table may be
  left out; a label used by both modes, or a column called `mode`, is an error.
- `new_xucinet()` takes `attributes =`. `[.xucinet`, `xunpack()`, `xcombine()`,
  `xmultiplex()` keep the rows of the nodes kept (`keep_attributes()`); routines built on
  `map_relations()` keep the table as is. `xtranspose()` reorders a 2-mode table and swaps
  its `mode` values; `xaffiliations()` keeps the projected mode's rows without `mode`;
  `xbipartite()` carries the table; `xcombinenodes()` drops it (its nodes are groups).
- `xsaveuci()` writes a network's attributes by default, as before; shipped networks now
  have some.

## Addendum, 5 December 2026 — the interface (Steve; asnr2e `docs/prompts/xucinet-interface-decisions.md`)

### Guiding principle

xucinet should be usable by people who do not understand R.

- A user should not need to know whether a routine returns a matrix, a data frame or a list.
  The obvious ways of using a result (`$column`, as `data =`, in a merge, in a save) should
  work whatever it is.
- Typing is kept to a minimum: the most common argument of a routine can be given by position.
- The way to reach a part of a result does not depend on the dataset: `deg$indegree` means the
  same thing for a single-relation and a multi-relation dataset.

### Argument order (A2, A4, A6)

The argument a routine cannot run without comes right after `net`; `relation` comes next. When
nothing else is required, `relation` is second (`xdegree(eies, "time_2")`, `xplot(eies,
"time_1")`); when an attribute is required, it is second and `relation` third
(`xhomophily(net, "gender", "advice")`). Arguments with defaults (`k`, `min`, `layout`) come after
`relation` and are given by name. A layout method given as `xplot()`'s second argument, or a
relation name given where the attribute belongs, stops with a message saying what to write.

### Relations (A3, A4)

Network-level routines report every relation, one row per relation (named by the relation, or by
the dataset for a single relation), and `relation =` restricts them (`relation_ids()`,
`rows_by_relation()`). Node-, dyad- and group-level routines use the first relation or the one
named, so the path to a column of their result does not depend on the dataset. Transformations
(`xgeodesic()`, `xsymmetrize()`, ...) map every relation, and `xrege()`/`xstructuralequivalence()`
combine them by design.

### Attributes (A5)

A dataset carries its node attributes (`$attributes`, a data frame keyed by node label); the
`<dataset>_attr` tables are not exported (their sources are in `data-raw/attributes/`). Printing a
network lists them. `xaddattributes()` and `xremoveattributes()` change them; `data =` still takes
a separate table. `xread()` of a nodes-by-variables file returns a data frame (text kept as text);
`xsave()` of a data frame or a result's node table writes an attribute dataset (`.##h` or `.csv`);
`.uci` and `.vna` save the network with its attributes unless `attributes = FALSE`;
`as_igraph()`/`as_network()` carry them as vertex attributes.

`$` on a network (A5c). `net$discipline` is an attribute column, matched ignoring case. The
network's slots (`data`, `mode`, `directed`, `title`, `notes`, `attributes`) share the `$`
namespace, and the stacked table of a 2-mode network has a `mode` column. Decision: for the user,
an attribute column takes priority over a slot of the same name; code inside xucinet always gets
the slot. `$.xucinet` tells them apart by the environment the call comes from
(`topenv(parent.frame())` is the package namespace or not), so the package's own reads of
`net$data`, `net$mode` and the rest are unchanged and a user's attribute called `mode` is reachable
as `net$mode`. Tests run outside the namespace and see the user's `$`; a test that needs a slot
reads it with `.subset2()`.
