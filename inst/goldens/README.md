# Golden fixtures

UCINET's own output, kept so the test suite can prove xucinet returns the same
numbers. Three families live here.

| folder | what it holds |
|---|---|
| `ucinet/` | `##h`/`##d` files in every header version, for the format reader (issue #3). Inputs, not results. |
| `density/` | the Density goldens (issue #7): the four input datasets, the UCINET batch that measures them, and the results it writes. |
| `centrality/` | the chapter 9 goldens: seven input datasets, `make_inputs.R` that writes them, the batch that measures them, and the 42 fixtures plus two logs it produced on 7 September 2026. |
| `lists/` | edgelists and nodelists (csv and DL) with non-respondents, missing ties and contradictory rows (UCINET-ISSUES 46). Inputs, not results: ucinet `Planning/tests/lists/compare_lists.R` imports them with UCINET and checks that `xread()` agrees. |

## Regenerating

Each family has a `make_goldens.txt`, a UCINET CLI script. From UCINET's command
line box:

```
->cd <package>\inst\goldens\density
->run make_goldens.txt
```

Commit whatever it writes. Also save the output log next to it as
`make_goldens.log`: the saved datasets carry the numbers, but only the log shows
the printed format, which is what the report renderer is matched against.

Regenerate whenever UCINET changes, and note the build that produced them.

## Why results are datasets, not scraped text

Each measure is assigned to a dataset, so UCINET writes a `##h`/`##d` pair:

```
g_campnet_den = density(campnet)
```

`xreaducinet()` then reads it exactly. Scraping the log would mean parsing text
and rounding everything to the three decimals UCINET displays, which is far
short of the 1e-6 the tests compare at. `parse_golden_log()` is still available
in `tests/testthat/helper-goldens.R` for the log, and for any routine whose CLI
form will not hand back a dataset.

## Adding a routine

Roughly ten lines. Say the routine is `xdegree`:

1. Make `inst/goldens/degree/`, and copy in the input `##h`/`##d` datasets it
   should be measured on.
2. Write `make_goldens.txt` there, assigning each result to a dataset whose name
   starts `g_`:
   ```
   dec 8
   g_campnet_deg = degree(campnet)
   dsp g_campnet_deg
   ```
3. In `tests/testthat/test-goldens.R`:
   ```r
   test_that("degree of campnet matches UCINET", {
     skip_if_no_golden("g_campnet_deg", "degree")
     expect_equal(xdegree(campnet)$nodes$Degree,
                  as.vector(golden_matrix("g_campnet_deg", "degree")),
                  tolerance = 1e-6)
   })
   ```
4. Run the batch in UCINET, commit the `g_*` files.

`skip_if_no_golden()` means step 3 can be committed before step 4 happens: the
test skips until the fixture exists, so CI stays green in between and turns into
a real comparison the moment the files land.

## Status

`density/` was run in UCINET on 4 September 2026. All nine fixtures were
produced, no line failed, and `tests/testthat/test-goldens.R` compares against
them for real.

## What the run established

`density()` returns two columns, **Density** and **AvgDeg**, one row per matrix
in the stack, row-labelled by relation. `cohesion()` returns 33 whole-network
measures as rows, one column per relation. Neither reports a standard deviation,
so the `Std Dev` in our own report has no golden behind it yet.

It also caught two real bugs in `xdensity()`, both in the 2-mode case, which is
exactly what davis was in the battery for:

- We were excluding a pseudo-diagonal from an 18 x 14 matrix, where cell (i, i)
  is woman i at event i and means nothing. Density came out 0.324 against
  UCINET's 0.353.
- Average degree divides by the number of **columns**. Only 2-mode data tells
  the denominators apart: UCINET reports 89/14 for davis, not 89/18.

Average degree has since been settled the other way: we report both margins for
2-mode data, `Avg Degree (rows)` and `Avg Degree (cols)`, so UCINET's 89/14 is
still there but no longer stands alone (Steve, 6 September 2026; ledger entry 2).

It also settled how dichotomising treats the diagonal. UCINET's `dichot()`
zeroes it; we now do the same for 1-mode data, so `g_baker_bin` reproduces cell
for cell. We do **not** zero it for 2-mode data, where cell (i, i) is row-node i
tied to column-node i and dropping it would delete real ties: 12 of davis's 89
attendances. Both halves are pinned by tests, and the reasoning is in
`inst/DIFFERENCES.md`, which is also where average degree on 2-mode data is
logged.

## The menu routine's report

`density/density_menu_log.txt` is UCINET's output from **Network | Whole
Networks | Density | Density Overall** on campnet, 5 September 2026, UCINET
6.847. It is a different surface from `log_make_goldens.txt`, which is the CLI
session: the CLI's `density()` is a function whose result `dsp` prints as a bare
matrix, while the menu routine prints the titled report our `print()` method
imitates.

`test-goldens.R` compares our printed report against it line for line. Two lines
have no counterpart on our side and are dropped before comparing: UCINET appends
the path of the file it read, and names an output dataset because it was asked
to save one. Our assumptions block is an xucinet addition (SPEC D4/D5) and is
dropped too. Everything else, all fifteen lines, matches exactly.

That log is also what confirmed the standard deviation. UCINET prints 0.381 for
campnet, which is the population form; `stats::sd()` gives 0.382.

## `centrality/`

The chapter 9 battery, run in UCINET 6.849 on 6-7 September 2026. Seven inputs:
campnet (directed), davis (2-mode), sampson (ten relations), baker_journals
(valued), newguinea (Alliance and Opposition, for the negative-tie case), and
two networks built by `make_inputs.R` because the package ships nothing like
them - `g9_disc`, three components of different size and shape, and `g9_iso`, a
seven-node core plus three isolates. Those two are the cases that tell closeness
conventions apart, which is why they were built rather than borrowed.

`make_goldens.txt` there is for **numbers, not layout**, and that division is
worth understanding before adding any chapter 9 routine.

The printed layout is derived from the Delphi instead. Everything a centrality
routine prints comes from two shared places: the `tlogfile` header helpers,
where `putstr` right-pads each label to the single constant `pwidth`, and
`tmat.display` in `utmat.pas`, which is the algorithm `cat_uci_matrix()` in
`R/output.R` reproduces — a six-wide row-index field, `binbywidth` chopping
over-wide column labels into value-width chunks, `pad` (= `lpad`, so the chunks
are right-aligned), per-column widths, then the dashed rule. Those units are
vendored in `inst/reference/delphi/`.

The reason is that a log is one path through a routine that branches. Degree
alone branches on six dialog controls, and reading the source rather than a
sample immediately corrected three things: the headings are `Degree` / `Outdeg`
/ `Indeg` with an `n` prefix for the normalized pass, not `NrmDegree`, and there
is no `Share` column; graph centralization is a second titled matrix at four
decimals, a proportion and not a percentage; and both the raw and the normalized
columns are optional, so a four-column table is the default tick state rather
than a fixed shape. That last one is ledger entry 5.

PART B is therefore four menu runs, not a checklist. One of them, Degree on
campnet, exists purely to confirm that the source tree matches the installed
binary; the other three are the dialog-only measurements we need numbers for
now. Only six of the thirteen routines exist as command-language functions —
closeness, reach, beta reach, hubs and authorities, induced, 2-mode centrality
and reach betweenness have no keyword in `Xdpfunc.pas` and their run procedures
take no parser argument — so the rest of the dialog-only numbers will be
collected when their routines are written.

### What the centrality run established

**The source is the binary.** PART B run 1 reproduced the layout predicted from
`uc_DegreeCentrality.pas` exactly: the title, all nine header lines, the
`Degree Measures` table headed `Outdeg` / `Indeg` / `nOutdeg` / `nIndeg`, and
the `Graph Centralization -- as proportion, not percentage` matrix at four
decimals. So the remaining chapter 9 routines can be written from the Delphi,
and UCINET is needed only for numbers.

**`log_menu.txt` is a paste, not a log**, and its Degree block is shifted one
character left of what UCINET wrote. It was assembled by hand under the
impression that UCINET's log recorded only output and not commands; it records
both, so the paste was never necessary. Everything in it is correct except the
leading whitespace on the data rows. Until those four menu runs are repeated and
UCINET's own log saved, the layout test for `xdegree` compares against
`log_make_goldens.txt`, which UCINET wrote itself, and checks landmarks rather
than bytes. Both batch files now say to save the log rather than paste it.

**Closeness is settled.** The dialog prints the options it used, so nothing had
to be inferred. All three measures — Freeman, Valente-Forman, reciprocal —
reproduce from the geodesics in `G9_GEO_DISC` under the printed defaults. The
formulas and headings are in the chapter 9 addendum of `dev/SPEC.md`.

**`mcent()` exists in 6.849**, with `undef:n|max1|zero|avg`, and the four
`G9_MC_DISC_*` fixtures are the raw distance sums under each convention. That
is an independent check on closeness that does not go through the dialog.

**Two UCINET behaviours changed under us**, both caught by regenerating the
density goldens on the same day: `dichot()` no longer zeroes the diagonal, and
2-mode average degree is now ties over the nodes of both modes. Ledger entries 1
and 2. Anything measured against an older UCINET needs re-checking.

Four smaller things went into `dev/UCINET-ISSUES.md` rather than being copied:
negative eigenvector values from 2-Mode Centrality, `eigenvec()` ignoring its
assigned output name for asymmetric input, the CLI and menu disagreeing about
what `degree` returns, and centralization not being computed when raw totals are
unticked.

### The 2-mode betweenness normalization

Worth recording because it is a discrepancy with a published paper rather than
with a program. Borgatti and Everett (1997), *Social Networks* 19, 243-269, give
the maximum betweenness in a bipartite graph on p. 256 as two branches:

- `n_o <= n_i`: `n_i(n_i-1)/2 + (n_o-1)(n_o-2)/2 + (n_o-1)(n_i-1)`
- `n_o > n_i`: `2(n_o-1)(n_i-1)`

UCINET computes neither branch. `getmax()` in `uc_twomodecentrality.pas` uses one
general formula, and the fixtures agree with it.

The `n_o <= n_i` branch is **correct**: it is the general formula at `s = 0`,
which the test confirms algebraically for every shape up to 10.

The `n_o > n_i` branch is **not**, and the failure is systematic rather than
occasional. Over every shape up to 20 by 20 the two disagree on 136 of 361, and
every disagreement has `n_o > n_i` and has UCINET larger. It gets worse as the
modes get more lopsided: at 7 by 2 the paper gives 12 where UCINET gives 16.

It does coincide sometimes, which is what makes it awkward. For davis, 18 rows
by 14 columns, they differ -- 442 against 445 -- but for the 5 by 3 network in
the second batch they agree, both giving 16. So a spot check on one dataset can
easily pass.

The direction of the error matters. UCINET's value is the larger, so the paper
**understates** the maximum, and a betweenness score normalized by it can exceed
1 -- which is impossible for a normalization and is the cleanest way to show the
branch is wrong without re-deriving it.

**An explicit counterexample.** On 7 rows by 2 columns, put `a1` on both column
nodes and split the other six three and three:

```
      b1  b2
 a1    1   1
 a2    1   0
 a3    1   0
 a4    1   0
 a5    0   1
 a6    0   1
 a7    0   1
```

`a1` scores 16: nine pairs across the divide, three to each column node, one
between the column nodes. The paper's maximum for `n_o = 7, n_i = 2` is 12, so
normalizing by it gives 1.33 -- and a maximum that can be exceeded is not one.
UCINET's `getmax(7,2)/2` is 16.

16 is also the true maximum, not merely a value that beats 12: an exhaustive
search of all 16,384 bipartite graphs on 7 by 2 finds nothing above it, and the
graph attaining it is the one below up to relabelling.

That graph is the paper's own. Page 256 describes the extremal construction as
"a node connected to all nodes in the opposite set, the remaining nodes are then
connected pairwise so as to avoid concentrating ties on a single opposing node",
which is exactly the above. The paper identifies the right graph and reports the
wrong count for it, so it reads as a mis-derivation rather than a wrong idea.
UCINET's `s` and `t` are that even spread: `s = (n_o-1) div n_i` on each node of
the other set, with `t` of them taking one extra.

**The case split was checked against the page**, not paraphrased: the branches
are `2(n_o-1)(n_i-1)` for `n_o > n_i` and the three-term expression for
`n_o <= n_i`, with `n_o` defined there as "the size of the node's own vertex
set". The counterexample node is in the 7-set, so `n_o = 7 > n_i = 2` and the
first branch is the one that applies.

Building that construction across 21 shapes from 3x2 to 9x4 matches UCINET at
all 21 and the paper at 13.

The paper says a proof "will be the subject of a separate paper", so UCINET is
presumably carrying the corrected result. Anything in the 3e that quotes the
1997 branch should quote UCINET's formula instead.

This is held here as a note rather than as a ledger entry: `inst/DIFFERENCES.md`
records where xucinet and UCINET differ, and on this they agree.
