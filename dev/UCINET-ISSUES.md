# UCINET bugs and feature requests

Windows UCINET is the standard xucinet is measured against, so where the two
disagree, UCINET wins by default. That only works if the places UCINET is itself
wrong are written down instead of silently copied. This is that list.

Opened 7 September 2026 at Steve's suggestion. A working list for the UCINET
side, not a public document: it lives in `dev/` and is not shipped.

## The convention

Adopted 7 September 2026. It governs this file, `inst/DIFFERENCES.md`, the
golden fixtures and DESCRIPTION together, and none of the four makes sense
without the others.

**One reference version.** The package tracks a single UCINET build, declared in
DESCRIPTION as `Config/ucinet/reference` — currently **6.849**. Every family of
golden fixtures records the build that produced it in a `UCINET-VERSION` file
beside them, and `check_golden_version()` in `tests/testthat/helper-goldens.R`
fails the suite if a family and the declaration disagree. A fixture from another
build is not evidence about the build we claim to match.

*One departure from the letter of this, worth knowing:* the build number is
recorded per folder rather than inside each fixture, because UCINET's `##h`
header has no field for it — it records the file-format version (4010 … 6405)
and nothing about the program that wrote it, and it leaves the title of a result
dataset empty. Putting it in the header is request 9 below. `inst/goldens/ucinet`
is exempt outright: those are format inputs collected over many years, and being
older than the reference is the point of them.

**While a fix is pending.** xucinet implements the **correct** behaviour, not
UCINET's. The test that covers it is marked as expected to differ from UCINET
below the fixing version, and the matching entry in `inst/DIFFERENCES.md` says
*UCINET fix pending*. This inverts the usual "UCINET numbers win": a known bug is
not a number worth matching.

**When UCINET fixes it.** The entry here moves to **fixed in UCINET x.y** and
stays — entries are never deleted, because the old behaviour is still in every
earlier build and someone comparing against one needs to know. The affected
fixtures are regenerated from the fixing build, `Config/ucinet/reference` is
bumped, xucinet follows the fixed behaviour with **no compatibility option**,
and the corresponding ledger entry in `inst/DIFFERENCES.md` is **removed**, since
it is no longer a difference.

**How this differs from `inst/DIFFERENCES.md`.** The ledger records what xucinet
does and why, for users, and only while a difference exists. This file records
what UCINET should do, for us, permanently. Most entries here never reach a
user, because we match UCINET and say nothing.

## Status vocabulary

| status | meaning |
|---|---|
| **open — fix pending** | We implement the correct behaviour; a ledger entry says so; a test is marked as differing below the fixing version. |
| **open — no xucinet impact** | UI or workflow only. Nothing for us to implement. |
| **fixed in UCINET x.y** | We follow the fixed behaviour, fixtures regenerated from x.y, ledger entry removed. |

Severity is a judgement, not a promise: **bug** means a wrong or misleading
answer, **inconsistency** means two routes to the same measure disagree,
**request** means it works and could be better.

**Scheduled for UCINET 6.850 (Steve, 24 September 2026): every open entry**, including the
cosmetic ones and those with no xucinet impact, and any entry opened before 6.850 is built.
One version bump for the batch. Claude Code does the work in `C:\Dev\ucinet` and
`C:\Dev\tools` on branch `v6850`; the plan and Steve's decisions are in
`C:\Dev\ucinet\Planning\6.850-plan.md`. The per-entry "scheduled for 6.850" notes below
predate this and are kept.

---

## 1. A truncated DL file imports silently, padded with missing values

**bug** · **open — fix pending** · found 6 September 2026, `krebs.txt` · **scheduled for UCINET 6.850** (Steve, 23 September 2026)

xucinet already does the correct thing: it refuses the file and names both
counts. Ledger entry: *UCINET fix pending*.

`importfullmatrix` in `udlm.pas` loops `for i := 1 to m.nr` / `for j := 1 to
m.nc` with no end-of-file guard, and no check that the file held as many values
as the header declared. `fread` in `UtFile.pas` swallows the IO error at end of
file and returns `bna`:

```pascal
{$i-} read(f,x); {$i+}
if ioresult = 0 then fread := x else fread := bna;
```

`krebs.txt`, which ships in UCINET's own `Datafiles`, declares `N=56, NM=5` —
15,680 values — and holds 15,580. It imports without complaint, and the tail of
the last matrix is all missing. Anything ever computed from that file was
computed on a partly-missing matrix.

**Fix:** count the values read and refuse, or at minimum warn, when the count
falls short. xucinet refuses it and names both counts; ledger entry 4.

**Confirmed independently, 7 September 2026.** Steve pointed at the same data as
an `.rda` in the `zalmquist/networkdata` package. It holds all five relations at
56 x 56 under the names BUSINESS_1, BUSINESS_2, ADVICE, TECHNICAL and CUSTOMER,
so the DL header's `N=56, NM=5` was right and the file, not the declaration, is
at fault.

Every one of the 15,580 values the file does contain agrees with the `.rda`
exactly, which also says our DL parser is reading it correctly. The file stops
at **row 55, column 13 of CUSTOMER** - 100 values short, the last row and a half
of the last matrix.

**Second fix, on the data rather than the code:** the copy in `Datafiles` can be
rewritten from the `.rda`, and should be, since it is the copy everyone gets.


---

## 2. 2-Mode Centrality reports eigenvector centrality as negative

**bug** · **open — fix pending** · found 7 September 2026, `g9m_2mode_davis`

Nothing to implement yet — 2-mode centrality is a Phase 1 routine. When it is
written it will flip the sign positive, and its test will be marked as
differing from UCINET below the fixing build.

Every eigenvector value in both tables is negative, rows and columns alike:

```
     1    EVELYN  0.571  0.230  0.800  0.097 -0.335
     ...
     8        E8  0.778  0.290  0.846  0.244 -0.507
```

The sign of an eigenvector is arbitrary, but centrality is conventionally
reported with the principal eigenvector's sign flipped positive, and the
1-mode routines do that — `eigencent` on the same data returns positives. So
this is an inconsistency that reads as an error: a user comparing 1-mode and
2-mode output sees centrality "going the wrong way".

**Fix:** flip the sign when the majority of entries are negative, as the 1-mode
path already does.

---

## 3. `eigenvec()` ignores the output name it was assigned, for asymmetric input

**inconsistency** · **fixed in UCINET 6.849** · found 7 September 2026, PART A
of the centrality goldens; fixed and verified the same day

`g9_eigv_disc = eigenvec(g9_disc)` saved `G9_EIGV_DISC` and
`G9_EIGV_DISC-eig`, as asked. `g9_eigv_campnet = eigenvec(campnet)`, with an
asymmetric matrix, saved `CAMPNET-eval`, `CAMPNET-lvec`, `CAMPNET-rvec`,
`CAMPNET-lveci` and `CAMPNET-rveci` — names derived from the input, ignoring
the assignment entirely.

This matters for scripted work: a batch file cannot predict what it will get,
so a golden-fixture run silently produces files under names nothing is looking
for.

**Fix:** honour the assigned name in both branches, suffixing it for the extra
outputs (`<out>`, `<out>-eval`, `<out>-lvec`) as the symmetric branch already
does with `-eig`.

**Fixed and verified**, 7 September 2026. `regen_eigenvec.txt` was run and the
fixtures are in the repository.

The fix also tidied the output rather than merely renaming it. Where the bug
wrote five separate files named after the input, the assigned dataset now holds
the vectors as levels of one stack, and the eigenvalues go beside it under the
same `-eig` suffix the symmetric branch always used:

| input | output | shape |
|---|---|---|
| campnet (asymmetric) | `G9_EIGV_CAMPNET` | 18 x 18, four levels: `Right`, `Left`, `RightIm`, `LeftIm` |
| | `G9_EIGV_CAMPNET-eig` | 18 x 3 |
| g9_disc (symmetric) | `G9_EIGV_DISC` | 12 x 12, one level |
| | `G9_EIGV_DISC-eig` | 12 x 1 |
| baker_journals (asymmetric, valued) | `G9_EIGV_BAKER` | 20 x 20, four levels |
| | `G9_EIGV_BAKER-eig` | 20 x 3 |

So the naming rule is now `<out>` and `<out>-eig` in both branches, and the
harness can find them by the name the batch asked for. The five `CAMPNET-*`
strays have been deleted. Nothing else in the centrality folder was affected:
`eigencent()` honoured its assigned name throughout, so every `G9_EIGC_*`
fixture stands, and the reference build is unchanged at 6.849, so no other
family needed regenerating.

---

## 4. The CLI and the menu disagree about degree

**inconsistency** · **open — fix pending** · found 7 September 2026

xucinet follows the menu, which is the fuller of the two, and says so in the
chapter 9 addendum. No ledger entry: we match one of UCINET's two answers
exactly, so there is no difference to declare to a user.

`degree(campnet)` from the command line returns three columns headed `Degree`,
`Outdegree`, `Indegree`, and its `norm` keyword *replaces* the values with means
rather than adding columns. **Network | Centrality | Degree** on the same data
returns four columns headed `Outdeg`, `Indeg`, `nOutdeg`, `nIndeg`, plus a graph
centralization matrix the CLI never produces.

Same measure, same data, different headings, different shape, different
contents. Both are defensible; having both is not.

**Fix:** one of them should call the other. The menu routine is the fuller one,
so the CLI function is the natural thing to reimplement in terms of it.

The same split exists for density: the CLI returns `Ties`, `Density`, `AvgDeg`,
while the menu returns `Density`, `No. of Ties`, `Std Dev`, `Avg Degree`. The
CLI has no standard deviation at all.

---

## 5. Graph centralization is not computed if raw totals are unticked

**request** · **open — fix pending** · found 7 September 2026,
`uc_DegreeCentrality.pas`

xucinet computes centralization whenever UCINET has one for the measure,
independently of which columns are printed — the correct behaviour. Covered by
ledger entry on always-present columns, which says *UCINET fix pending*.

```pascal
if raw.Checked then begin store; runcentralization; end;
if normalized.checked then begin ... store('n'); end;
```

Centralization is computed inside the raw-totals branch. Untick *Output raw
totals* — a display preference — and the centralization matrix silently becomes
empty. Nothing in the dialog suggests the two are connected.

**Fix:** compute centralization unconditionally; it does not depend on which
columns are printed.

---

## 6. The header lines lose their closing parenthesis

**bug, cosmetic** · **open — no xucinet impact** · found 7 September 2026

Our reports name the dataset without its path, so there is no parenthesis to
balance. If we ever print the path we will close it.

```
Input dataset:                          campnet (C:\...\inst\goldens\centrality\campnet
```

`putfn` opens a parenthesis for the full path and never closes it. Every report
UCINET writes has this, on every line that names a file.

**Fix:** one character in `tlogfile.putfn`.

---

## 7. The Valente-Forman option group offers one option

**request** · **open — no xucinet impact** · found 6 September 2026,
`uc_ClosenessMeasures.dfm`

```
object ValenteMissing: TRadioGroup
  Caption = 'Handling undefined distances:'
  ItemIndex = 0
  Items.Strings = ('Set reverse distance to zero')
```

A radio group with a single item is a label wearing a control's clothes. Either
the other conventions should be offered, as they are for Freeman and reciprocal
distance, or this should be static text.

The name is also misspelled: the group caption (`Valente-Forman options`) and both
log lines (`(Valente-Forman) Handle undefined distances`, `(Valente-Forman) Output
options`, `uc_ClosenessMeasures.pas` lines 89-90) should read Valente-Foreman
(Valente and Foreman, 1998). xucinet prints Valente-Foreman since 2 October 2026
(xucinet #34).

---

## 8. Node-level output is sorted by value

**request** · **open — fix pending** · raised by Steve, 27 July 2026

UCINET sorts node-level tables by the measure. Steve's own view is that it
"probably confuses people", since the row order stops matching the dataset and
two measures on the same nodes come back in different orders.

**Fix:** print in storage order by default and make sorting an option. xucinet
already does this: `sort = NULL` is original order, `sort = "descending"` is
UCINET's view, and the descriptive statistics are computed before any sorting so
the choice cannot move a mean. SPEC decision 2 for chapter 9.

---

## 9. The header records no UCINET build number

**request** · **open — no xucinet impact** · raised 7 September 2026

A `##h` header records the file-format version — 4010 through 6405 — and nothing
about the program that wrote the file. UCINET also leaves the title empty on the
result datasets its routines save. So a fixture cannot say which build produced
it, and a golden-fixture suite has to record that out of band, in a file beside
the fixtures that nothing enforces except our own test.

**Fix:** write the build into the header, or failing that into the dataset title
of anything a routine saves. Either would let a reader check provenance from the
file itself.

---

## 10. The build number does not change when behaviour does

**request** · **open — fix pending** · raised 7 September 2026

Issue 3 was found and fixed on the same day, and both the buggy binary and the
fixed one report **6.849** from Help | About. Two builds that produce different
output share a version string.

That is a problem for us specifically, because of the convention this file
opens with. `Config/ucinet/reference` and the `UCINET-VERSION` manifests exist
to make "which UCINET produced this fixture" answerable, and the whole scheme
rests on the build number changing when the behaviour does. Here it did not, so
the centrality fixtures went from wrong to right while every recorded version
string stayed the same. Nothing in the test suite could have caught it; only the
file names changing gave it away.

**Fix:** bump the build number on any change that alters output, even a small
one. Concretely, in `Source/Uci.dproj`, three places that have to move together:

```xml
<VerInfo_MinorVer>849</VerInfo_MinorVer>
<VerInfo_Build>849</VerInfo_Build>
<VerInfo_Keys>...FileVersion=6.849.0.849;...</VerInfo_Keys>
```

*Not* a fourth component, which was my first suggestion and is wrong. The
displayed version is major-dot-**build**, not major-dot-minor:

```pascal
function majorbuild(fn:string): string;
begin
  s:= getversionstring(fn);
  decodeversionstring(s,major,minor,release,build);
  result:= major + '.' + build;
end;
```

`VerInfo_Release` is 0 and unused, so a 6.849.1 would not appear in the About
box or in the footer of any output log — the two places we actually read the
version from. `VerInfo_Build` is the number that shows, so `VerInfo_Build` is
the number to bump. `VerInfo_MinorVer` is kept equal to it by convention and
should move with it.

Until then, the manifests are honest about the build but not sufficient to
identify it, and `Notes:` in each one carries the date and script as a partial
substitute. This is also the strongest argument for request 9: a build stamp
written into the file at least records *something* the fixture cannot lose.

---

## 11. mcent's "Closeness" column holds farness

**bug** · **open — fix pending** · found 7 September 2026, `G9_MC_ISO`

`mcent()` labels a column **Closeness** and fills it with the total geodesic
distance from each node, unreachable pairs counted as `n`. Bigger means further
away, so the column runs in the opposite direction to its own name — and in the
opposite direction to the Closeness routine one menu item above it, which for
`g9_iso` reports 0.191, 0.214, 0.209 where the suite reports 47, 42, 43.

Anyone reading the suite's table as centrality reads it backwards, and anyone
comparing the suite against Closeness finds them disagreeing about the same
nodes on the same data.

**Fix:** rename the column Farness, or divide into it. Either resolves it; at
present the heading and the number say opposite things.

xucinet puts `xcloseness()`'s Freeman score in that column. Ledger entry 5.

---

## 12. mcent and the Beta Centrality dialog normalize differently

**inconsistency** · **open — fix pending** · found 7 September 2026

`mcent()`'s `BetaCent` column and the Beta Centrality dialog give different
numbers for the same measure on the same data at the same beta. For `g9_iso`
the ratio is a constant 546.5, so the scores agree in shape and differ only in
scaling — the dialog normalizes to *ssq = n*, the suite to something else.

This is the same shape of problem as issue 4, where the CLI and the menu
disagree about degree: two routes to one measure, two answers.

**Fix:** have the suite call the same normalization the dialog does.

xucinet follows the dialog, which is the documented measure, so its suite
disagrees with `mcent()` here too. Ledger entry 5.

---

## 13. The Induced Centrality footnote list has ten entries for nine columns

**bug, cosmetic** · **open — no xucinet impact** · found 7 September 2026

`uc_ContributionCentrality.pas` writes nine columns and then ten footnotes:

```pascal
log.writeln(' 5. No. of transitive triples');
...
log.writeln(' 9. No. of transitive triples');
```

Item 9 repeats item 5 word for word, and there is no ninth column for it to
describe, so from item 9 on the numbering no longer lines up with the table.
The `cycles` field is computed in `calcmatrixmeasures` but never written to the
output, which is probably where the stray line came from.

**Fix:** delete the duplicate, or add the cycles column the footnote implies.

---

## 14. The Induced Centrality reversal note is missing its minus sign

**bug, cosmetic** · **open — no xucinet impact** · found 7 September 2026

```pascal
log.writeln('Measures 2 and 6 are calculated in reverse: X(G-k) = X(G)');
```

It prints `X(G-k) = X(G)`, which says the two are equal. The code does
`v1.sumdist - v.sumdist`, so it should read `X(G-k) - X(G)`.

The sentence is doing real work -- SumDist and Fragmentation genuinely run the
opposite way from the other seven columns, because for those two an increase is
the damage -- so a reader who takes it literally gets the sign wrong.

**Fix:** one character.

---

## 15. RAND imputation overwrites observed ties, and can impute a missing value

**Status:** reported here, not yet reported to Steve. xucinet implements the
correct behaviour; the differences ledger says so.

`timputation.runrandom` in `G2Tools\uimputemissing.pas` has two defects, one
in each branch.

The binary branch rewrites the whole matrix:

```pascal
procedure runbin;
begin
  den:= d.getaverage(false);
  for i:= 1 to d.n do
    for j:= 1 to d.n do if i <> j then
      if random < den
        then y.cell[i,j]:= 1
        else y.cell[i,j]:= 0;
end;
```

There is no `if d.isna(i,j)` test, so every observed tie is thrown away and
replaced by a coin flip. The other eight methods all test it. An imputation
routine that discards the data it was given cannot be what was meant.

The valued branch builds its pool without checking validity:

```pascal
for i:= 1 to d.n do
  for j:= 1 to d.n do if i <> j then
    list.Add(d.cell[i,j]);
```

Missing cells go into the list, so a cell drawn at random may itself be
missing and the "imputed" matrix still has holes in it.

**What xucinet does:** `ximpute(method = "random")` fills only the missing
cells, and draws from the observed ties. Ledger entry 15.

**Fix:** a validity test in each branch.

---

## 16. The node-level clustering coefficient should be withdrawn

**Status:** Steve's decision, 22 September 2026 (design question 10.2), recorded
here so the UCINET side follows. Not a defect in the arithmetic.

UCINET's Clustering Coefficient routine reports an overall coefficient, a
weighted overall coefficient, and a coefficient per node. Steve's instruction
for chapter 10 was to keep the overall figure, fold it into the transitivity
report, and **not** compute the node-level one; and to note here that it should
come out of UCINET too.

The reason is that the per-node coefficient invites a reading it does not
support. It is the density of ego's neighbourhood, so it falls as degree rises
almost mechanically, and a node with fewer than two neighbours has none at all.
Ranking nodes by it, which is what a per-node column invites, mostly ranks them
by inverse degree.

**What xucinet does:** `xtransitivity()` carries `Clustering Coefficient` in its
`$summary`, and there is no node-level column and no `xclustering()` export.
*Changed 18 November 2026 (Steve):* `xtransitivity()` now follows the command-line
`transitivity()` and has no clustering coefficient; the coefficients are
`xclusteringcoefficient()` (overall and weighted overall, one row per relation, no
node-level values). See issue 41.

**Fix in UCINET:** drop the per-node column from the Clustering Coefficient
routine's output, or move it behind an option that is off by default.

**Decided, 24 September 2026 (Steve):** drop the per-node column from the whole-network
routine, and add a node-level routine, Network | Ego networks | Clustering Coefficient.
Steve's reason for offering both: users do not realize that the weighted overall
coefficient equals transitivity, or that the node-level coefficient is the density of
ego's network. For 6.850 only, the whole-network routine's log says where the node-level
coefficient went. The same rule applies to Reciprocity's node table and the E-I Index's
node scores (plan, decisions 5-8).

---

## 17. Egonet Basic Measures reports zeros for an ego with no alters

**Status:** reported here 23 September 2026 (chapter 8, issue #14). **Scheduled for
UCINET 6.850** (Steve, 23 September 2026). xucinet implements the correct behaviour;
ledger entry 18.

`densitydsl` in `Xegonet.pas` handles the empty ego network like this:

```pascal
if m.rdsl.n = 0 then begin
  npairs:= bna; avgdist:= bna; avgrdist:= bna; diam:= bna;
  numweak:= bna; pweak:= bna; efficiency:= bna; cratio:= bna;
  goto cleanup;
  end;
```

and the sixteen `x.cell^[ego]^[k] := ...` assignments come after the label it
jumps past. So the missing values are set and never stored; the output row
stays as `allocsize` left it, all zeros. An isolate gets Density 0, Diameter 0,
nBroker 0 and so on, which read as measured values rather than undefined ones.

A smaller case of the same thing: with one alter there are no pairs, and
`avgrdist` is set to 0 before the loop and never divided, so AvgRecipDist is 0
where it is undefined.

**What xucinet does:** counts (Size, Ties, Pairs, nWeakComp, 2StepReach,
2StepPct, Broker, nClosed, EgoBetween) are 0 for an isolate; the ratios
(Density, AvgRecipDist, Diameter, CompRatio, ReachEffic, nBroker, nEgoBetween)
are missing. AvgRecipDist is missing with one alter.

**Fix:** store the row before `cleanup`, or fill it with the missing values in
the early exit.

A related wording point, not a bug in the numbers: column 14, nClosed, is
documented in the log as "the number of closed triads ego is involved in" but
holds `nties`, the directed tie count among alters, which on symmetric data is
twice the number of closed triads. xucinet reproduces the number; either the
footnote or the value should change.

---

## 18. Egonet Tie Composition ignores "Include ties to self"

**Status:** reported here 23 September 2026. **Scheduled for UCINET 6.850** (Steve,
23 September 2026). xucinet implements the correct behaviour; ledger entry 19.

`TEgonetTieComposition.run` declares `diagok` and never reads the
`DiagonalOk` checkbox into it, and calls
`etc.addmat(net, whichties.ItemIndex, op, cut)` without the fifth argument, so
`addmat`'s `diagok` is always its default, `false`. The checkbox does nothing.
The valued-tie form next to it does read its own checkbox.

**What xucinet does:** `xtiecomposition(diagonal = TRUE)` counts ties to self.

**Fix:** `etc.addmat(net, whichties.ItemIndex, op, cut, diagonalok.Checked)`.

---

## 19. Egonet Valued Tie Composition, "Both in and out", uses the wrong cell

**Status:** reported here 23 September 2026. **Scheduled for UCINET 6.850** (Steve,
23 September 2026). xucinet implements the correct behaviour; ledger entry 19.

In `analyzer` in `uc_egonetvaluedtiecomposition.pas`, case 0:

```pascal
if net.istie(i,m,op,cut) then uni.addcase(net.cell[i,m]);
if net.istie(m,i,op,cut) then uni.addcase(net.cell[i,m]);
```

The second line tests the incoming tie `x(m,i)` and then adds the outgoing
value `x(i,m)`, which is usually zero or missing when the tie is one-way. Case
2 (incoming only) correctly adds `net.cell[m,i]`.

**What xucinet does:** `xvaluedtiecomposition(direction = "both")` adds the
incoming tie's own value.

**Fix:** `uni.addcase(net.cell[m,i])` on the second line.

---

## 20. Egonet Alter Composition | Continuous: the SD filters never filter

**Status:** reported here 23 September 2026. **Scheduled for UCINET 6.850** (Steve,
23 September 2026). The filters are left out of `xaltercomposition()`; ledger entry 20.

Three defects in `uc_EgoNetStrength.pas`, all in code the default settings do
not reach:

1. `runfilteredstats` contains a local `qualifies` function and never calls
   it; its body is a copy of `runstats`. Ticking either filter changes nothing.
2. Both edit boxes are parsed into the same variable:
   `trystrtofloat(sdabove.Text, highsd)` and then
   `trystrtofloat(sdbelow.Text, highsd)`, so `lowsd` is never set.
3. With *Ignore tie strengths*, `meas.setdim(meas.nr, nvar-1, ...)` keeps
   seven of the nine columns, dropping `Num` and `WtdNum`. `nvar` is 8, a
   leftover from before `CV` was added; the intent was evidently to drop
   `WtdNum` alone.

**What xucinet does:** no filter arguments, since there is no behaviour to
reproduce; all nine columns always.

**Fix:** call `qualifies` in `runfilteredstats`, parse the second box into
`lowsd`, and use `setdim(meas.nr, meas.nc - 1, ...)`.

---

## 21. Whole-Network Homophily: "Treat data as" changes only the mixing matrix

**bug** · **open — fix pending** (Steve, 23 September 2026: add to the bug list)

`calcwhomophily` takes the raw cell value for the internal and external totals
whatever the *Treat data as* radio group says, and branches on it only when
filling the mixing matrix `mrs`. So `h`, `h*`, `Corr`, `Yules Q` and the
`E-I Index` are identical for binary and valued treatment; only the mixing
matrix changes. The dialog reads as though the choice applies to everything.

**What xucinet does:** since 23 September 2026 (issue #16), `xhomophily(weighted
= FALSE)` dichotomizes before every measure. Ledger entry 24.

**Fix:** use the dichotomized value in the internal and external totals when
the data are treated as binary.

---

## 22. Mixing Tables: an attribute taken from a row of the attribute file is not read

**bug** · **open — no xucinet impact** · found 23 September 2026 (Cowork)

In `TMixingTables.getattr` (`uc_MixingTables.pas`), the branch for
`dimension.itemindex = 1` loops over `j` but assigns `attr.cell[i]`:

```pascal
1: begin
     if not attr.allocsize(m.nc) then goto cleanup;
     for j:= 1 to m.nc do
       attr.cell[i]:= round(m.cell[k,j]);
     end;
```

`i` is not set in that branch, so the partition vector is not filled. Choosing
a column of the attribute file (the default) is unaffected.

**What xucinet does:** `xmixing()` takes the attribute as a vector or a named
column, so it has no row/column choice to get wrong.

**Fix:** `attr.cell[j]:= round(m.cell[k,j]);`

---

## 23. Normalize: Correspondence with Dimension = Matrix does nothing

**bug** · **open — fix pending** · found 23 September 2026 (Cowork)

In `Xstdize.pas`, method 8 (Correspondence) is handled in `runrowcols`, which
computes x(i,j)/sqrt(R_i·C_j) from the row and column totals whatever the
dimension (Rows, Columns or Both give the same result). `runmatrix`, which
handles Dimension = Matrix, has no branch for method 8, so every cell passes
through unchanged and the output equals the input without a warning.

**What xucinet does:** `xnormalize(method = "correspondence")` gives the same
result for every `by`. Ledger entry 23.

**The same gap for SQRT-Marginal** (method 7), found 23 September 2026 by
Claude Code porting the fix: `runmatrix` has branches for methods 1 to 6 only,
so SQRT-Marginal under Dimension = Matrix also returns the input unchanged.
`xnormalize(by = "matrix", method = "sqrtsum")` divides by the square root of
the matrix total, as the Rows and Columns dimensions do for their margins.

**Fix:** route method 8 to `runrowcols` for every dimension, or refuse
Dimension = Matrix for it; add a method 7 branch to `runmatrix`.

---

## 24. A headless batch driver for menu routines

**request** · **open — no xucinet impact** · **scheduled for UCINET 6.850**
(Steve, 23 September 2026)

Menu routines (the `uc_*.pas` forms) can only be run through their dialogs, so
golden fixtures for them are made by hand. SPEC section 5, item 0 describes the
console target (`ucinetcl`) that would run them from a script. Until it exists,
each goldens batch is a manual Windows session.

---

## 25. Mixing Tables sums missing cells as 1e38

**bug** · **open — fix pending** · found 23 September 2026 (Claude Code, issue #16)

Every loop in `G2Tools/unetmixingmodels.pas` guards a cell with

```pascal
val := AdjMatrix.cell[i,j];
if val <> ucommon.na then ...
```

but a missing cell is stored as `bna = 1e38`, and `na = 1e37` is the threshold
(`tsmat.isna` is `cell >= na`). The test is never false for a missing cell, so
each one is added into the observed table and the expected-value totals as
1e38. A network with a single missing cell gives a Mixing Tables report of
astronomically large numbers.

**What xucinet does:** `xmixing()` skips missing cells. Ledger entry 25.

**Fix:** `if val < ucommon.na`, or `if not AdjMatrix.isna(i,j)`.

---

## 26. Louvain: moves are tested against the Q from before the pass, and the reported Q can be wrong

**bug** · **open — fix pending** · found 23 September 2026 (Claude Code, reported by
Cowork after reading the unit)

`G2Tools/utlouvain.pas`, class `tlouvain`, used by Network | Subgroups | Louvain
(`uc_Louvain.pas`) and the CLI `louvain` command.

1. *The move test.* `getbestmove` starts from `result.deltaq := currentq` and moves the
   node to a neighbouring cluster whenever the full Q with the node there (`getdeltaq`,
   which calls `getq` on the current partition) exceeds that value. `currentq` is set
   once, before `movenodes`, and is not updated as nodes move during the pass or between
   sweeps of the `while anymoved` loop. So each node is compared with the Q from before the
   pass, not with the Q of leaving it where it is. The two differ whenever the node's own
   cluster is not among its neighbours' clusters, which is every node on the first pass,
   since the default start is the identity partition. Once earlier moves have raised Q, a
   node can be moved to a cluster that lowers Q, provided the result still beats the
   pre-pass value. Standard Louvain compares against staying put.
2. *The reported Q.* At the end of `movenodes`, `currentq := best.deltaq`, the value from
   the evaluation of the last node visited. If that node did not move, it is the stale
   pre-pass Q; if it moved, it is the Q after its move, which is the final Q only if no
   later sweep changed anything. The Q written into each level's label by `storepart`
   (`nclus|Q`) is therefore not reliably the modularity of that level's partition. The
   comment above the assignment says "calculating full q, not deltaq".
3. Because the acceptance threshold does not rise during a pass, it is not clear that the
   `while anymoved` loop always terminates; not observed, not tested.

**What xucinet does:** `xlouvain()` is a native, deterministic port (nodes visited in
order, as UCINET does, which igraph cannot reproduce), with the move tested against the
current Q (a move is made only if it raises Q) and Q recomputed from each level's final
partition. Ledger entry 27, "UCINET fix pending" (written 23 Sep, issue #17). The golden
fixtures for Louvain should come from a fixed build; until then the golden test is marked
as expected to differ.

**Fix:** in `getbestmove`, initialise `result.deltaq := getq` (the Q of the current
partition, or equivalently the Q with the node in its own cluster); after the loop in
`movenodes`, `currentq := getq`.

---

## 27. Factions and Louvain read a missing cell as a tie of 1e38

**bug** · **open — fix pending** · found 23 September 2026 (Claude Code, issue #17)

A missing cell is stored as `bna = 1e38`. Two chapter 11 routines do not test for it:

- `uc_factions.pas`, `dichotomize`: `if rowp[j] > 1 then rowp[j] := 1`, so a missing cell
  becomes a tie, and `buildedgelist` then counts it.
- `utlouvain.pas`: `resetneighbors` takes `net.cell[i,j] > 0` as a neighbour, and `getq`
  adds `net.cell[ii,jj]` unguarded, so a missing cell enters modularity as a tie of
  weight 1e38. (`getrowsum` does skip it, so the degrees and the total do not match the
  cells.)

**What xucinet does:** `xfactions()` and `xlouvain()` treat a missing cell as no tie.
Ledger entry 29.

**Fix:** test `isna` (or `< na`) before using a cell, as `getrowsum` already does.

---

## 28. Inverse-Weighted Degree: an unset diagonal flag, totals carried across relations, and a doubtful normalization

**bug** · **open — fix pending** · found 23 September 2026 (Cowork, reading the unit)

`uc_iwdcentrality.pas`, `Tiwdcentrality.run` (Network | Centrality | Inverse-Weighted
Degree).

1. `diagok` is a local boolean that is never assigned, and both loops test
   `(i<>j) or diagok`. Delphi does not initialize local variables, so whether the diagonal
   counts is undefined. The dialog has no diagonal option.
2. The row and column totals `r` and `c` are allocated once, before the loop over
   relations, and never reset inside it. For a multi-relation dataset every relation after
   the first is weighted by totals accumulated over all earlier relations. `maxval` is reset
   per relation; the totals are not.
3. The normalized scores are `maxval * raw / (n-1)`. Each term `x(i,j)/c(j)` or
   `x(i,j)/r(i)` is at most 1 whatever the scale of the data, so the maximum possible
   raw score is n-1 and `raw/(n-1)` would normalize it. Multiplying by `maxval` leaves
   binary data unchanged but scales valued data up by its largest value. Steve,
   23 September 2026: the normalized score is `raw/(n-1)` for binary and valued data
   alike; the `maxval` factor is a bug.

What the routine computes, for the record: column 1 (`OutIWD`) is
sum over j of x(i,j)/c(j), i's ties weighted by the inverse of each alter's indegree;
column 2 (`InIWD`) is sum over i of x(i,j)/r(i), the column sums of the row-stochastic
matrix. For symmetric data only the first is reported, as `IWD`. Missing cells are recoded
(`recodena`) before summing. The default output is normalized.

**What xucinet does:** `xinverseweighteddegree()` excludes the diagonal, computes the totals
per relation, and normalizes as `raw/(n-1)`. Ledger entry with the code.

**Fix:** `diagok := false` (or a dialog option); zero `r` and `c` at the top of the loop
over relations; drop `maxval*` from the normalization.

---

## 29. Categorical core/periphery: off-diagonal blocks lose cells when their density is set

**bug** · **open — fix pending** · found 23 September 2026 (chapter 12, issue #23)

`G2Tools/utcpcat.pas`, `tcatcp.evaluate`, local procedure `addcases`
(Network | Core/Periphery | Categorical | Borgatti & Everett).

```pascal
for i:= 0 to list1.count-1 do
  for j:= 0 to list2.count-1 do if (i <> j) or diagok
    then corr.addcase(x,mat.cell[list1[i],list2[j]]);
```

`i` and `j` are positions in the core and periphery lists, not node numbers.
For the core-core and periphery-periphery blocks that is harmless (the same
list, so equal positions are the same node). For the off-diagonal blocks,
used only when *Desired density for core to periphery ties* or *periphery to
core* is set, it drops the cell pairing the k-th core node with the k-th
peripheral node, for every k, although those are different nodes. The fit is
then computed on an arbitrary subset of each off-diagonal block. With the
default (both densities NA) the code is not reached.

Also: the local `diag` is computed and never used; the test reads `diagok`
directly, so with the diagonal allowed the off-diagonal blocks are whole.

**What xucinet does:** `xcoreperiphery()` counts the off-diagonal blocks whole
and says so in its notes when `c2p` or `p2c` is given. Ledger entry 35.

**Fix:** test `(list1[i] <> list2[j]) or diagok`, or skip the test when
`list1 <> list2`.

---

## 30. Affiliations: "Covariance" is the sum of cross-products of deviations

**bug** · **open — fix pending** · found 24 September 2026 (chapter 13, issue #26)

`G2Tools/ug2simdis.pas`, procedure `Covariance` (used by Data | Affiliations,
Method "Covariance"):

```pascal
if nxy < 1 then z:= bna else z:= sxy;
```

`sxy` is the running sum of `(x - mean x)(y - mean y)`; it is never divided by
`nxy`. So the value reported as a covariance is `n` times the covariance (the
population form), and a projection by covariance scales with the number of
events. `utsimilarity.pas`, which Tools | Similarities uses, divides by n.

**What xucinet does:** `xaffiliations(method = "covariance")` divides by the
number of cells both vectors have. Ledger entry 38.

**Fix:** `z:= sxy/nxy`.

---

## 31. Double Dekker MRQAP: the fast path permutes b / SE² rather than t

**bug** · **open — fix pending** · found 24 September 2026 (chapter 14, issue #27)

`G1Tools/umrqapdekker.pas`, `tmrqapdekker.regressresidual`. With no missing
data (the optimized path) the observed and permuted statistics are

```pascal
se_sq := mse_val * inv_kk;          // the variance of b[k]
ot := ob.cell[k] / se_sq;           // and likewise ts := bk / se_sq
```

that is b divided by its variance, not by its standard error. Since the
variance changes from one permutation to the next, b / SE² does not rank the
permutations as t does, and the p-values differ from those the same data give
on the fallback path (any missing cell), which divides by `se_fb`, the
standard error. The dialog's "Statistics to track: T-Statistics" is therefore
not what the fast path tracks.

Also on the fallback path: the design matrix is built over the cells that are
not missing, but the permuted column is written with its own counter, skipping
cells whose *permuted* source is missing, so the column's rows fall out of
step with the other columns whenever a missing cell is permuted into place.

**What xucinet does:** `xmrqap()` uses t = b / SE on every path, and each
permutation keeps the cells present in Y, the other X's and the permuted
residual. Ledger entry 41.

**Fix:** `ts := bk / sqrt(se_sq)` and `ot := ob.cell[k] / sqrt(se_sq)`; in the
fallback path, rebuild the design matrix per permutation over the cells valid
after permuting.

**More evidence (18 October 2026, testing entry 49):** on a 6-cycle against a function of its
distances the fast path's coefficient p is 0.231 and on its directed version 0.038, where the
exact p of b / SE² (and of t) over all 720 permutations is 1/60 and 1/120. Its permuted
statistics average -5.4 and -1.1 where b / SE² averages 0.0, so the fast path computes
something other than b / SE² as well; not yet traced. The R-square test is right on both.
Tests: `C:\Dev\ucinet\Planning\tests\ties\`.

**Traced and fixed on a branch (18 December 2026; tools branch `fix-mrqap-dsp`, not yet in
a release):** the "something other" was the fast path's rank-1 update of X'X, which put
permuted × unpermuted X_k on the diagonal instead of the sum of squared permuted values; with
that and t = b / SE every permutation matches a direct regression. The missing-data path now
follows one rule, decided by Steve and shared with xucinet (#75): Y and each X have their own
missing cells; X_k is residualized over the cells with every X observed, whether or not Y is;
only that mask moves with the permutation; a permutation keeps (i,j) when Y and the other X's
are observed there and the permuted residual is; mse from that permutation's rows; a
permutation with rows ≤ coefficients or a singular design is not counted. The R-square test
(`trqapcorr`) permutes fitted values over the cells with every X observed and does not count
a permutation with an undefined correlation or 2 pairs or fewer. A cross-program test feeds
the same permutations to both programs and they agree on every permutation (rows, b, t and
decision; pairs, r and decision for R-square): `C:\Dev\ucinet\Planning\tests\mrqap-dsp\`.
The legacy Double-Dekker routine (Legacy Routines menu) has the same misalignment and is
unchanged pending Steve's decision.

---

## 32. MRQAP (Y permutation): symmetry is decided without looking at Y

**bug** · **fixed in UCINET 6.850** · found 24 September 2026 (chapter 14, issue #27); fixed 19 October 2026 with entry 50 (Steve: "yes")

`xmrqapna.pas`, `readdata`: `tmp.checksymmetry(temp); symmetric:= temp;` runs
on `tmp` before anything has been loaded into it, and Y itself is never
checked; `symmetric` then depends on the X matrices only. With symmetric X's
and an asymmetric Y, only the lower triangle is used and half of the dyads are
dropped.

**What xucinet does:** one triangle only when Y and every X are symmetric.
Ledger entry 41.

**Fix:** `ymat.checksymmetry(temp)` in place of `tmp.checksymmetry(temp)`. Done (6.850). Test:
`ucinet\Planning\tests\ties\` (an asymmetric directed 6-cycle on a symmetric X: 30 dyads, and
p within Monte Carlo error of the exact one).

---

## 33. ANOVA density models: adjusted R-square off by one, seed ignored, missing cells read as values

**bug** · **open — fix pending** · found 24 September 2026 (chapter 14, issue #27)

`XCatC2.pas`, `autocorranova`:

1. `adjrsqr:= rsqr - (1.0-rsqr)*(nx-1.0)/(nobs-nx)`, with `nx` the number of
   predictors, is R² − (1 − R²)(k − 1)/(n − k); the adjusted R-square is
   R² − (1 − R²)k/(n − k − 1).
2. `randseed:= seed` reads a unit-level `seed`, not `seedvalue`, the number
   the dialog shows and the user can type, so the seed box has no effect.
3. The matrix is used as loaded: a missing cell enters the regression as the
   missing-value code (1E37).

(Node-level regression has the same seed problem: `getypermsig` is passed
Delphi's global `randseed`, and the dialog's seed box is never read.)

**What xucinet does:** the standard adjusted R-square, R's generator under
`seed`, missing cells dropped. Ledger entry 42.

**Fix:** the standard formula; `randseed:= seedvalue`; skip cells `>= na`.

---

## 34. 2-mode categorical core/periphery: five defects in the search and the density table

**bug** · **open — fix pending** · found 26 September 2026 (chapter 13, issue #25)

`x2mcatcp.pas` (`run2modecategoricalcp`, `initialpartition`, `corrfit`), with
`genetic2` in `G1Tools/Ugenetic.pas` and `blockdensity` in `G1Tools/uag.pas`
(ucinet c7b4956, tools 207958a):

1. `initialpartition` sums the rows and columns with `if (i<>j) or diagok`, a
   1-mode rule: on 2-mode data it leaves out the cells whose row and column
   numbers happen to be equal (on davis, 14 cells). Only the start is affected.
2. `genetic2` never updates `prevfit`, so `samevalue(prevfit, bestfit)` is true
   only while the best fit is 0, and *Stop after ___ generations with no
   improvement* has no effect: the search runs to *Max generations*.
3. `genetic2` fills population member 1 with the starting partition but scores
   only members 2 onwards, and resets `bestfit` to `minfloat`. The start has
   fitness 0, so it is never selected and can never be the answer; the
   starting partition is computed for nothing.
4. `blockdensity(d, den, rp, cp, 2, 2, diagok)` with `diagok = false` drops the
   same equal-numbered cells from the density table. (`blockrsq`, beside it in
   `uag.pas`, sets `diagok` for non-square matrices; `blockdensity` does not.)
5. `corrfit` returns `(b.corr + 1) / 2`; when the scored cells are all equal
   the correlation is `bna`, the missing-value code, and the fitness becomes
   about 5e37, the best there is, so a degenerate partition wins.

(The routine also calls `randomize`, so runs cannot be repeated. That is a
design choice, not a defect; xucinet takes a seed, as for 1-mode core/periphery.)

**What xucinet does:** every cell counts in the start and the density table;
the start is scored and competes; the search stops after `stopafter` generations
in a row without improvement; an undefined correlation scores 0. Ledger entry 45.

**Fix:** `diagok := true` for non-square data in both places; score member 1
and keep the incoming `bestfit`; `prevfit := bestfit` after each generation (and
reset the count on improvement); treat `corr >= na` as fitness 0.

---

## 35. Blockmodel optimization: the start's distance, the valued starts, the regular moves, the diagonal

**bug** · **open — fix pending** · found 26 September 2026 (chapter 12, issue #24)

`xsbmb.pas` (Structural Equivalence | Optimization | Binary), `xsbmv.pas`
(| Valued) and `xrbm.pas` (Maximal Regular Equivalence | Optimization), ucinet
c7b4956:

1. Both structural routines build the starting partition from a profile
   distance summing `sqr(d[i,k] - d[j,k]) + sqr(d[k,i] * d[k,i])`: the column
   term is `d[k,i]` to the fourth power, not `sqr(d[k,i] - d[k,j])`.
2. The valued routine, after each random start, computes
   `fit := sqr(corr(bestp))` (the old best, not the start `p`) and keeps the
   start `if fit < bestfit`, although R-square is better when higher. No
   random start is ever used; the log prints `bestfit` for every iteration.
3. The regular routine's `simpleoptimization` loops
   `for j := 1 to nb do if j <> nb`: a node never moves into the last block
   (`j <> p[i]` is meant).
4. *Diagonal valid?* does not reach the costs: the binary structural cost
   (`hammingdistance`) always leaves the diagonal out, and the regular cost
   (`hamming`) always counts it; R-square and the densities do follow it.
5. Missing cells are read as values: a missing cell (1E38) is a tie in both
   binary costs and enters the valued block means.

(The regular dialog's *Cut-off* feeds only `costof`, which nothing calls. Not
a defect in the results; the argument is not offered.)

**What xucinet does:** the column difference in the distance; the start's own
R-square, higher kept; every other block tried; the diagonal in every count
only when valid; missing cells left out. Ledger entry 46.

**Fix:** as above, each a one-line change.

---

## 36. DL import: valued nodelists (alter:value)

**request** · **open** · 26 September 2026 (Steve; book 5.3.3, asnr2e T5)

The book describes a valued nodelist, each alter followed by a colon and the tie
value (`Chandler Joey:2 Monica:3 Phoebe:1`), with a value that can mark a missing
tie. UCINET's DL readers do not take it: the nodelist formats carry no values, and
`udlm.pas` lists `:` among the delimiters, so `Joey:2` would read as two alters.

**What xucinet does:** `xread()` / `xreaddl()` read `alter:value` in NODELIST1 and
NODELIST2 data, `alter:.` as missing; a colon not followed by a number is part of the
label. Ledger entry 47.

**Request:** the same in UCINET's DL importer, so the two read the same files.

---

## 37. Scatter Plot Viewer: saved and copied plots ignore the font size

**bug** · **open — no xucinet impact** · found 27 September 2026 (Steve)

In the Scatter Plot Viewer (seen with the correspondence analysis output on the
`doctorates` data), the Style panel's Font setting changes the label size on
screen, but File | Save and the clipboard button (Cp) produce a plot with labels
at the default small size. In the example, Font was 18 and the saved image had
labels of roughly 8 points. The point markers also look smaller in the saved
image than the Size setting (4) gives on screen, so the export probably redraws
the plot with default style settings instead of the ones in the panel.

The viewer's unit is not yet identified: `PlotOut.pas` and `uc_tempscatter.pas`
are older scatter forms without the Style panel.

**Fix:** make the save and copy routines draw with the current Style settings
(font size, point size, and any other panel option that affects the picture),
so the exported plot matches what is on screen.

---

## 38. REGE reads a missing cell as a tie of 1E37

**bug** · **open — fix pending** · confirmed for UCINET 6.850 30 September 2026 (Steve)

REGE (`Urege.pas`, `sStdrege`) reads the matrix as stored, so a missing cell enters
its sums as the missing-value code, 1E37, a tie far stronger than any real one.

**What xucinet does:** `xrege()` sets missing cells to 0 and says so in its notes.
Ledger entry 36.

**Fix:** treat a missing cell as no tie (0) before the iterations, and say so in the
log when the input has missing cells.

---

## 39. The CLI `dichot` and the menu Dichotomize disagree about the diagonal

**inconsistency** · **open — fix pending** · confirmed for UCINET 6.850 30 September
2026 (Steve)

`G2Tools\udichotomize.pas`, used by the CLI, applies the rule to the diagonal by
default. The menu form (`uc_Dichotomize.pas`) has a five-way Diagonals option whose
default (ItemIndex 3) writes the "else" value on the diagonal. The same data therefore
dichotomize differently from the command line and from the menu. Same kind of problem
as issue 4.

**What xucinet does:** `xdichotomize()` follows the menu form, `diagonal = "else"` by
default. Ledger entry 13.

**Fix:** the CLI default follows the menu's (the "else" value on the diagonal), with
the rule still available as an option. The 6.849 fix stays: the pseudo-diagonal of
non-square (2-mode) data is never touched. The Phase 0 density fixtures made with the
CLI change with this and are regenerated in the 6.850 goldens sweep.

---

## 40. Whole-network routines print and save node-level output

**request** · **open — fix pending** · step 3 of the 6.850 plan, audit of 2 October 2026
(Claude Code); decisions by Steve, 2 October 2026

The rule (Steve, 2 October 2026): a routine under the whole-network menus does not print or
save node-level (or dyad-level) output; group-level tables stay. Every routine under
Network > Whole-Network Measures, and the other whole-network items, was run on campnet
(`C:\Dev\ucinet\Planning\tests\level-audit\`). The moves:

1. **Reciprocity** (`uc_reciprocitydlg.pas`): the six-column node table (printed, and saved
   as "Output node dataset") goes to Network > Ego Networks > Egonet Reciprocity, which
   becomes its own routine (it opens the whole-network dialog now). The block-by-block table
   given with a row/column partition stays.
2. **Clustering Coefficient**: the node column had already gone from the menu routine before
   6.850 (its log points to Ego Networks > Node-level Clustering Coefficients). The dialog's
   output field is still labelled "(output) Node-level coefficients"; relabel it. The
   definitions are entry 41.
3. **E-I Index** (`uc_EiIndex.pas`): the Individual Level E-I table (printed, and saved as
   "Individual E-I scores") goes; Egonet Homophily (categorical) has the EI column. The
   group density matrix and the Group level E-I table stay. The CLI `ei()`, which returns
   only node-level scores, is left as it is.
4. **Whole-Network Homophily**: the within/between mixing matrix goes (plan decision 15 of
   30 September), pointing to Network > Mixing Tables w/ Expected Values. This is not a
   level-of-analysis move: the table is group-level, but Mixing Tables already gives it, so
   printing it here is redundant (Steve, 2 October 2026).
5. **Density (legacy)**: the actor-by-actor pre-image matrix ("Output pre-image matrix",
   n x n) is dropped.

Each routine that loses output prints, in 6.850 only, a line saying where it went.

Not in scope, and unchanged: Balance Counter (network and node counts, by design), P1 (a
model with node parameters and dyadic expected values), and Mixing Tables and Density by
Groups (group-level routines).

**What xucinet does:** whole-network functions return no node table (SPEC addendum,
23 September 2026).

---

## 41. Clustering coefficient on directed data: three routines, three definitions

**inconsistency** · **open — fix pending** · found 2 October 2026 (step 3 audit); decided by
Steve, 2 October 2026

On campnet (directed), the overall and weighted overall coefficients are:

| routine | overall | weighted | node coefficient |
|---|---|---|---|
| menu, both Clustering Coefficient items (`xclusteringcoefficient.pas`); CLI `oldcc()` | 0.473 | 0.411 | density of ego's network, direction kept (= Egonet Basic Measures Density / 100) |
| CLI `cc()` (`OpsahlPanzarosaCC`, tools `G2Tools\uclusteringcoefficient.pas`) | 0.526 | 0.484 | Opsahl-Panzarasa: of the two-paths j->i->k, the share closed by j->k |
| xucinet `xtransitivity()` | 0.569 | | density of ego's network on the underlying (symmetrized) graph |

Each was checked against an independent computation in R; none has an arithmetic error. On
symmetric data all three give 0.569 and 0.505. `oldcc()`'s procedure is named `fagiolo`, but
it computes the directed ego density, not Fagiolo's (2007) coefficient, which gives a mean of
0.509 on campnet.

**Decision (Steve, 2 October 2026):** for directed data, report three coefficients side by
side, each as overall (mean of node values) and weighted overall:
- the underlying graph (direction ignored), the value igraph and xucinet report;
- Fagiolo (2007);
- Opsahl-Panzarasa (2009), whose weighted overall equals triplet transitivity.

The node-level routine (Ego Networks > Node-level Clustering Coefficients) gives the same
three columns. On undirected data the three are equal. The directed ego density is no longer
reported as a clustering coefficient: it is the Density column of Egonet Basic Measures, and
in 6.850 the log says so. The CLI `cc()` is changed to match the menu routine; `oldcc()` is
deprecated.

**Valued data (Steve, 2 October 2026: every option available, the canonical one the
default):** Opsahl-Panzarasa offers the four triplet values (arithmetic mean, geometric
mean, minimum, maximum), default arithmetic mean, as in Opsahl's tnet (`cc()` defaults to
the geometric mean now). Fagiolo uses his weighted form, cube roots of the weights divided by
the largest weight, with dichotomizing as the option. The underlying-graph coefficient is
binary (ties above 0) by default, with the average tie value among ego's neighbours (the
menu routine's present valued form) as the option; pairs are symmetrized by the larger value.

**What xucinet does:** the underlying-graph value only; Fagiolo and Opsahl-Panzarasa to be
added on the R side. *Done 18 November 2026 (Cowork):* `xclusteringcoefficient()` reports
all three, overall and weighted overall, with `Density`; valued data follow the decision
above (`weighted = NULL` canonical defaults, `FALSE` dichotomizes all three, `TRUE` uses
values in all three; `omega` for Opsahl-Panzarasa, default arithmetic mean). On campnet:
underlying 0.569 / 0.505, Fagiolo 0.509 / 0.452, O-P 0.526 / 0.484, matching the values
above and the CLI `cc()`. Goldens wait for the 6.850 build of the menu routine and `cc()`.

---

## 42. Balance Counter crashes when the attribute has a different number of nodes

**bug** · **open — fix pending** · found 2 October 2026 (step 3 audit)

`uc_BalanceCounter.pas`. GAMA (16 nodes) with campattr (18) as the attribute dataset gives
an access violation (read of address 00000009) instead of a message.

**What xucinet does:** not applicable (no balance counter yet).

**Fix:** check that the attribute vector has one value per node, and refuse with both
counts when it does not.

---

## 43. Transitivity (experimental) and DenVar do not save their output dataset

**bug** · **open — no xucinet impact** · found 2 October 2026 (step 3 audit)

`uc_NetworkTransitivity.pas` (Network > Extras > Transitivity (experimental)) and
`uc_denvar.pas` (Network > Whole-Network Measures > DenVar Clumpiness, a hidden menu item)
print their results and name the output dataset in the log, but neither has a `save` call,
so the dataset named in the dialog is never written.

**Fix:** save the results table under the output name.

---

## 44. Supreme Court data corrected; Datafiles.zip stale; .uci notes

**data / request** · **open — fix pending** · 2 October 2026 (Steve; Cowork corrected the
files, Claude Code committed them; xucinet issue #35)

Four coding errors in the Supreme Court (Rehnquist Court) voting data were corrected on
2 October 2026 in UCINET's own copies, `C:\Dev\ucinet\Datafiles\SupremeCourt`,
`supremecourt case attributes` and `supremecourt judge attributes` (committed in the ucinet
repository; the corrections are listed in `Datafiles\SupremeCourt corrections.txt`):
Lew96 (Lewis v. Casey) Scalia 0.5 -> 1 and Souter 1 -> 0.5; Bou98 (Bousley v. United
States) Stevens 0 -> 0.5; U.S96 (United States v. Armstrong) Breyer 0.5 -> 1; Vir03
(Virginia v. Black) Kennedy and Ginsburg 1 -> 0.5. "Ginsberg" is spelled "Ginsburg", and
the derived attributes (Majority Size, NoTimesMajority) were recomputed. The cells holding
0.5 go from 32 to 34. The cell codes are 1 = voted for the Court's judgment (including
concurring in the judgment only), 0 = dissented, 0.5 = concurred in part and dissented in
part, missing = took no part.

**Still to do on the UCINET side:**

1. `Datafiles.zip` in the ucinet repository, which exists twice (the root and
   `Datafiles\`), still holds the old files. Rebuild both from `Datafiles\` for the 6.850
   installer.
2. When UCINET gains `.uci` support, it reads and writes the optional `notes` key of
   schema 1.1 (`inst/schema/uci-1.1.json`; SPEC D6): an array of
   `{"date": "YYYY-MM-DD", "text": "..."}`, oldest first, kept when a dataset is saved
   again and dropped when it is written as `##h`/`##d`, which has no room for it.

**What xucinet does:** `supremecourt` and its two attribute tables were rebuilt from the
corrected 3e files and carry the corrections as a note (`notes(supremecourt)`). The `.uci`
reader and writer handle `notes`. The fixture `inst/goldens/ucinet/supremecourt.##h` is a
reader test of UCINET's file format and keeps the old values.

---

## 45. Local Sparsification (L-Spar) departs from the published method

**bug** · **fixed in UCINET 6.850** (branch `v6850`, ucinet #44, 3 October 2026) · decided
3 October 2026 (Steve)

Transform > Local Sparsification (`uc_lspar.pas`; computation in `G2Tools\ulspar.pas`)
implements L-Spar (Satuluri, Parthasarathy and Ruan, 2011). For each node it ranks the
node's ties by the Jaccard similarity of the two endpoints' neighborhoods, keeps the top
ones, and keeps a tie if either endpoint keeps it; kept ties keep their values. Five
problems:

1. **Keep rule.** Each node keeps ceil(epsilon * d_i) ties, and the dialog calls epsilon the
   "fraction of edges to keep per node". The paper keeps ceil(d_i^e) ties, 0 < e <= 1, so
   that high-degree nodes lose a larger share of their ties (e = 0.5: degree 100 keeps 10,
   degree 4 keeps 2). That is the point of the method.
2. **Citation.** The unit header says CIKM 2011. The paper is in the Proceedings of the 2011
   ACM SIGMOD International Conference on Management of Data, pp. 721-732.
3. **Directed data.** The ranking uses each node's row (its out-ties), but the retention
   test `retain[i][j] or retain[j][i]` treats "j keeps i", which refers to the tie j->i,
   as a reason to keep i->j.
4. **Missing cells** are written as 0 in the output.
5. **Ties in the Jaccard score** are broken by node order (stable insertion sort), so the
   result depends on the order of the nodes, and this is not documented.

**What xucinet does:** nothing yet. `xsparsify(net, e = 0.5, method = c("lspar", "value"))` will
follow the fixed routine, both methods.

**Done in 6.850 (3 October 2026):** fixes 1-6 in tools `G2Tools\ulspar.pas`, the dialog
`uc_lspar.pas`/`.dfm` and the CLI `lspar(<net> [<e>] [lspar|value])` in `Xdpmat.pas`.
Neighborhoods are those of the symmetrized network without the diagonal; the keep count is
ceil(d^e) taken with a 1e-9 tolerance (so 4^0.5 keeps 2); the log counts ties as pairs of the
symmetrized network and states the tie-break rule (the routine has no help page). Tested
through the dialog driver against an R reference, 37 checks, all passing:
`C:\Dev\ucinet\Planning\tests\lspar\`.

**Fix (Steve, 3 October 2026):**
1. Each node keeps ceil(d_i^e) ties, 0 < e <= 1, default 0.5; e = 1 keeps every tie.
   Dialog label: "Exponent e (each node keeps its d^e highest-scoring ties)". The log
   reports e.
2. Correct the citation in the unit header and in the help.
3. L-Spar is defined for undirected graphs. Degrees, Jaccard scores and the keep decision
   are computed on the symmetrized network (a tie between i and j if either cell is
   non-zero). A kept pair keeps both of its original cells, x(i,j) and x(j,i), so directed
   values survive. When the input is not symmetric, the log says that the ranking used the
   symmetrized network.
4. A missing cell counts as no tie in the ranking and stays missing in the output.
5. Ties in the score are broken by the larger tie value (the larger of x(i,j) and x(j,i)),
   then by node order; the help says so.
The log keeps the counts of original and retained ties and the percentage retained.
6. **New option (Steve, 3 October 2026): rank by tie value.** A dialog choice "Rank ties
   by: Neighborhood overlap (L-Spar) / Tie value". With tie value, each node keeps its
   ceil(d_i^e) ties with the largest values (on the symmetrized network, the larger of
   x(i,j) and x(j,i)); everything else as in 1-5: a tie is kept if either endpoint keeps
   it, both cells of a kept pair are written, missing cells are no tie and stay missing,
   ties in value are broken by node order. On binary data every tie has the same value, so
   the log warns that the result depends only on node order. Default stays L-Spar.

---

## 46. Non-respondents, isolates and missing ties in edgelists and nodelists

**design** · **fixed in UCINET 6.854** (ucinet #48, 6 December 2026) · decided 3 October 2026 (Steve), for UCINET 6.850 and xucinet

Neither program has a stated rule for marking a node that did not respond in a list format, and
the ASN3e text (Table 5.3) said the program "will automatically create a row of missing values"
for such a node, which neither does. The convention, the same in both programs and in every
list reader (spreadsheet import, DL edgelist and nodelist formats, `xread()`):

1. A row with only a node name: the node exists and has no outgoing ties from this row (an
   isolate if no one names it). Not missing.
2. A node name followed by the missing-value code in the second position: a non-respondent.
   Its row of the matrix is missing (the diagonal follows the usual diagonal rule, 0), and ties
   to it from other rows are kept. Edgelist `john NA`; nodelist `john NA`.
3. A missing-value code as a tie value: that one cell is missing. Edgelist third column
   (`bill jane NA`); valued nodelist (`bill jane:NA`).
4. A node that appears only as an alter, or not at all: as now, its row is 0s. The format cannot
   tell a respondent who named no one from a non-respondent who was not marked, so the
   documentation says to mark every non-respondent explicitly.
5. Contradictory lines are errors that name the line: `john NA 3` in an edgelist, `john NA jane`
   in a nodelist, a non-respondent line for a node that also has tie lines of its own.
6. Missing-value code: NA by default; other codes declared by the user (xread `na =`, like
   `read.csv`'s `na.strings`; in UCINET a field in the import dialog, and DL's existing
   missing-value keyword if it has one).
7. Layout detection (xucinet, and UCINET's spreadsheet importer if it detects layouts): a ragged
   file whose third entries are all numbers or missing codes is a valued edgelist; otherwise a
   ragged file is a nodelist. When the node names themselves are numbers this is ambiguous: keep
   the nodelist reading and say so, suggesting `layout =`. Always report the layout used and the
   nodes coded as non-respondents.

**What xucinet does:** rules 1-7 since 5 December 2026 (#71): `xread(na = )`, `xfromedgelist()`,
`xfromnodelist()` and the DL edgelist and nodelist readers (`nodelist_pairs()`,
`mark_nonrespondents()` in R/io-delim.R). DL has no missing-value keyword of its own (G1Tools
`udlm.pas` has none), so DL takes `NA`, `.` as a value, and `xreaddl(na = )`. A contradictory line
is an error naming the line of the file. Directed by default for node lists; with `directed =
FALSE`, a tie reported by one side stands against a non-respondent's missing cell, and a 0 against
it stays missing.

**What UCINET does (6.854, ucinet #48):** rules 1-6 in the Data Importer's Edgelist and Nodelist
formats (1- and 2-mode; a "Missing-value code" box under the options, default `NA`, several codes
separated by commas or spaces), in Data > Import > DL (edgelist1, edgelist2, nodelist1, nodelist2;
`NA` only, since DL has no keyword) and in the Data Importer's own DL route. One shared unit, tools
`G2Tools\ulistmissing.pas`. "Absent ties --> zero" now applies to absent pairs only; a code stays
missing. A contradictory row is refused with "Row n (...)" (Data Importer) or "Data line n (...)"
(DL), and nothing is saved; the log lists the non-respondents. Rule 7 does not apply: the Data
Importer asks for the format. Not in UCINET: valued nodelists (`jane:NA`), which wait for entry 36.
Tests: `C:\Dev\ucinet\Planning\tests\lists\` on `inst/goldens/lists/`, identical to `xread()`
in all 18 cases.

**Fix:** as above in both programs; ASNR 2e ch05 (5.3.2, 5.3.3, 5.4.2, 5.4.3, Tables 5.2-5.3)
already describes this convention.

---

## 47. LR-QAP offers only Y-permutation; double semi-partialling should be the default

**design** · **open — fix pending** · found 18 October 2026 (asnr2e `docs/prompts/ch14-dsp-default.md`; xucinet #38, ucinet #45), for UCINET 6.850

ASN 3e chapter 14 recommends Dekker, Krackhardt and Snijders' (2007) double
semi-partialling (DSP) for MRQAP, and MR-QAP's first menu entry is Double Dekker
semi-partialling, but LR-QAP (`uc_lrqap.pas`, tools `G1Tools/ulrqap.pas`) permutes Y
only, and its caption and log say so. Its Table 14.4 model has three correlated
predictors, the case DSP was designed for.

The rule, the same in both programs:

1. LR-QAP has a method choice, Double Dekker semi-partialling (default) and
   Y-permutation. In UCINET a *Permutation method* radio group; in xucinet
   `xlrqap(method = c("dsp", "yperm"))`, the values `xmrqap()` takes.
2. DSP for predictor k: regress X_k on the other predictors by OLS (with intercept)
   over the off-diagonal cells the observed model uses; permute the residual
   matrix's rows and columns together, put it in X_k's place, refit the logistic
   model, and compare z_k = b_k / SE_k (or b_k, "Statistics to track: Betas") with
   the observed. The observed b_k, SE_k and z_k are those of the original model,
   since the residual differs from X_k by a combination of the other predictors.
3. The model's significance stays a Y-permutation test of the log-likelihood (the
   pseudo R-square with missing data) under both methods: its null hypothesis is
   that no predictor matters, under which Y is exchangeable.
4. A permutation whose Newton-Raphson fit does not converge in 20 iterations, or
   whose information matrix is singular (complete or quasi-complete separation), has
   failed. Those permutations are not a random subset (separation is likeliest where
   the predictor looks strong), so leaving them out can make p too small. Every
   p-value (each coefficient's, under either method, and the model's) is reported as
   two bounds (Steve, 18 Oct 2026, xucinet #39): `Sig`, failures left out,
   (1 + count) / (1 + permutations that converged); `Sig.Upper`, failures counted as
   at least as extreme, (1 + count + failures) / (1 + permutations). Failures are
   counted per term under DSP (each term has its own permutations) and once under
   Y-permutation (the model's test is the Y-permutations under both). With no
   failures the two are equal and only `Sig` is shown, exactly as before; with
   failures both are shown, in the model-fit and the coefficient tables, and a note
   after the coefficient table gives the counts and says what they mean. The saved
   datasets always carry `Sig.Upper` (and `Failed`), so their columns do not depend
   on the run. A model that fails on the observed data is an error.
5. Missing cells are dropped listwise as in the observed fit; the diagonal is never
   used.
6. Release note: LR-QAP now defaults to double semi-partialling; Y-permutation
   remains available.

Found while doing it (18 Oct 2026), in 6.849's LR-QAP:

- `ulogisticregressionnr` inverts X'VX by SVD, and the pseudo-inverse drops the tiny
  singular values of a separated fit, so the steps shrink and the fit "converges" with
  coefficients near -16: separated permutations were kept, not detected.
- `tunivariate.addcase` counts with exact comparisons, so permuted statistics equal to the
  observed one up to rounding (automorphisms; common on small networks) count as smaller.
  On the 5-node test the DSP p-value was 0.118 against an exact 0.236.
- The Y-permutations depended on the thread layout: `tlrqap.runperm` shuffled the workspace's
  previous permutation in place instead of the identity, so a draw depended on the draws its
  thread made before it, and the same seed gave other results serially, in parallel or on
  another number of cores (still uniform permutations, so the p-values were valid).
- With missing cells the predicted-values matrix was misplaced: the fitter wrote the fitted
  probabilities in valid-row order and `saveresiduals` read them by cell.

**What xucinet does:** as above since #38 (18 Oct 2026); the two p-values since #39 (18 Oct
2026: `Sig.Upper` in `$summary` and the coefficient table, a `Failed` column per term, the
note as the report's epilogue); ledger entry 49. Values within 1e-10 (relative) of the
observed statistic are ties (perm_summary).

**Fix (done in 6.850, tools `G1Tools/ulrqap.pas`, ucinet `uc_lrqap.pas`/`.dfm`,
`Xdpmat.pas` `runlrqap`; ucinet #45):** the method choice as above; LR-QAP fits with its own
Newton-Raphson (`lrfit`: from zero, 20 iterations, every step <= 1e-4, pivoted elimination,
SE at the final coefficients; the same fit as xucinet's `lr_fit`); permuted values within
1e-10 of the observed count as ties; predicted values indexed by cell; failed fits counted and
reported as two p-values (rule 4: `Sig.Upper` and `Failed` columns in the saved fit and
coefficient datasets, shown in the log and the CLI output only when some fit failed, with
the note); the CLI command `lrqap(<y> <x1> [<x2> ...] [dsp|yperm] [sym] [<nperm> [<seed>]])`.
Each Y-permutation drawn from the identity (Steve, 18 Oct 2026).
Tests: `C:\Dev\ucinet\Planning\tests\lrqap\` (49/49 against xucinet since #39).

---

## 48. Report layout: one huge value widens every column; dataset paths lose their ")"

**display** · **fixed in UCINET 6.850** · found 18 October 2026 (Steve, an LR-QAP log of campnet on its dyadic constraint)

- `tmat.display` gives every column of a matrix the width of its widest value (`getwdbycol`
  as well, despite its name, calls `getminwidthfstr`, which looks at the whole matrix), and
  `fstr` prints any value in fixed form. A near-separated logistic model's odds ratio,
  exp(71.869) = 1.6E+31, printed as 33 digits and 3 decimals, so all eleven columns of the
  LR-QAP coefficient table were 36 characters wide. The CLI's `lrqap` printed it the same way.
- `tlogfile.putfn`, which writes every "Input dataset:"-style line of every log, opens a
  parenthesis before the full path and never closes it.
- LR-QAP's log printed "Dependent variable: :" again before the tables (`putstr` adds a
  colon to a label that ends in a space), and labelled the fit table's row "Statistics:".

**Fix (6.850; tools `G2Tools/utmat.pas` `dispfstr`, `G2Tools/utlogfile.pas` `putfn`; ucinet
`uc_lrqap.pas`, `Xdpmat.pas` `runlrqap`):** a value of 1E10 or more in size prints in
exponent form with four significant digits (1.631E+31), in every matrix display; the saved
datasets keep the value. `putfn` closes its parenthesis. The repeated line is gone and the fit
table's row is the dependent variable, as in xucinet. Columns still share one width (now 9 in
that table).

**What xucinet does:** the same rule in `format_values()` (R/output.R) since 18 Oct 2026.
Found with it: a whole-number column holding a value above 2^31 printed NA (`formatC(format
= "d")`); now fixed. Tests: `C:\Dev\ucinet\Planning\tests\lrqap\` (run (6), 54/54);
xucinet `test-output.R`.

---

## 49. Permutation counts compare exactly: rounding-level ties count as smaller

**bug** · **fixed in UCINET 6.850** · found 18 October 2026 (on #39), decided the same day (Steve: "yes")

Every permutation test counts a permuted statistic as at least as large as the observed one
with an exact `>=`. A permutation that reproduces the observed arrangement (an automorphism,
or any permutation that keeps the statistic, common on small networks) computes the same value
from the cells in another order, and in floating point it can land a hair below; it is then
counted as smaller and p comes out too small. On LR-QAP's 5-node test the DSP p-value was
0.118 against an exact 0.236; on a 6-cycle against a function of its distances (see Tests),
Double Dekker MR-QAP's coefficient p went from 0.187 to 0.231 when ties were counted.

**Rule (Steve, 18 Oct 2026):** values within 1E-10 * max(1, |observed|) of the observed
statistic are ties, as xucinet's `perm_summary` has always done.

**Fix (6.850, tools):** `utunivariate` gains `permge`, `permle`, `permext` and an optional
`tie` argument on `tunivariate.addcase`; used by QAP correlation (`utqapsim`, Fast and
Detailed, parallel and serial), MR-QAP by Double Dekker semi-partialling (`umrqapdekker`, both
paths) and its R-square test (`urestrictedqap`), MR-QAP by Y permutation (ucinet `xmrqapna`)
and node-level regression (`uMtxvecRegression.getypermsig`). LR-QAP has done it since #39
(entry 47).

**Extended 19 October 2026 (Steve: "yes")** to every other live permutation test with a
real-valued statistic, found by a survey of ucinet and tools: one-way ANOVA (`Xanova`), t-test
(`Xttest`), ANOVA density models (`XCatC2`), Relational Contingency Table analysis
(`xloglinassoc`), Moran/Geary (`UQap.genericqap`, also `fastgenericqap`), QAP correlation (old)
(`Xqap`), QAP relational crosstabs (`utqaptab`), Compare Aggregate Proximity Matrices
(`xcompagprox`, both), Profit (`uc_profitdlg`, which counted only strictly larger values), the
legacy Regression (`Xregress`) and Double-Dekker regression (`xmrqapdekkersemipartial`), the
hidden semi/full-partialling MRQAP (`utqapcorr.runpermutations`), and the CLI's `spatial`
(`ucountrelative`), `groupden` (`utdensities`) and `rectqap` (`utrectqapcorr`). Left as they
are: join-count, E-I index and Delia, whose statistics are integers; the density comparisons
(`xcomparedensity`, `utcomparestats`, `@density1/2`), which are bootstraps; and units no menu
or command reaches (no ego-network or live homophily routine has a permutation test). Tests:
`C:\Dev\ucinet\Planning\tests\ties2\` (15 of 15 against the exact p-values: ANOVA, t-test,
ANOVA density, Moran, Geary, old QAP correlation, crosstabs; the CLI routines, RCT, Profit,
aggregate proximities and the legacy units are built but not run).

**Ties in decimal arithmetic: tolerance widened to 1e-6 (Steve, 19 Oct 2026).** UCINET stores
data in single precision. A permutation that reproduces the observed statistic only in decimal
arithmetic (sums like 0.1 + 0.7 = 0.8, not a rearrangement of the same terms) gives a value
about 1e-8 (relative) away in single precision, beyond the 1e-10 rule, and landed either side.
Moran's I of (0.1, 0.2, 0.3, 0.7, 0.8, 0.9) on the valued 6-cycle: exact p 0.2 in decimal, 1/6
from the stored values with the 1e-10 rule; UCINET 0.186 (40000 permutations). The rule is now
values within **1E-6** * max(1, |observed|), in both programs: tools `utunivariate.permtol`
(which every test above uses; LR-QAP's `snap` now calls it instead of its own 1E-10) and
xucinet's `perm_summary`. A false tie can only raise p, by a permutation or two, so the error
is conservative; a missed tie lowers it. One tolerance whatever the data's source, so a result
does not depend on how the data were read.

**What xucinet does:** the rule, in every permutation test (`perm_summary`).

Tests: `C:\Dev\ucinet\Planning\tests\ties\` (`compare_ties.R`, against the exact p-values
from all 720 permutations and against xucinet).

---

## 50. MR-QAP (Y permutation), symmetric data: each permutation uses a random subset of the dyads

**bug** · **fixed in UCINET 6.850** · found 18 October 2026 (testing entry 49); fixed 19 October 2026 (Steve: "yes")

`xmrqapna.pas`. With symmetric data `readdata` marks only the lower-triangle cells valid
(`ijok`), but `createcolumnvars` reads the X's at the permuted cell (`dsl[i], dsl[j]`) and
keeps it only if `valid` is set there, so every cell whose permuted pair lands in the upper
triangle is dropped. Each permutation's regression runs on a random subset of the dyads and
the permutation distribution is wrong. On a 6-cycle against a function of its distances (15
dyads; exact p 1/60) the coefficient's p is 0.051 and R-square's 0.069; on the directed
version of the same data (both triangles) the routine is right (0.009 against an exact
0.0083).

**What xucinet does:** permutes the whole matrix (`mrqap_yperm`). Its own DSP R-square test
had the same flaw (the fitted values were stored in one triangle) and was fixed the same day.

**Fix:** set `valid` in both triangles when the data are symmetric (or look `valid` up at
`max(ii,jj), min(ii,jj)`). Done (6.850): `readdata` copies the lower triangle's flags to the
upper. On the 6-cycle the coefficient's and R-square's p are now 0.012 (exact 0.0167, 2000
permutations), and no permutation is skipped (54 of 2000 were, for having fewer than 3 dyads
left). The saved `mrqap-valid` now has both triangles set for symmetric data. Fixed with
entries 32 and 52; test: `ucinet\Planning\tests\ties\`.

---

## 51. QAP correlation (Detailed, parallel) and MR-QAP's R-square test are not reproducible

**bug** · **fixed in UCINET 6.850** · found 18 October 2026 (testing entry 49); fixed 19 October 2026 (Steve: "yes")

- QAP correlation, Detailed, parallel (`utqapsim.runpermutations`, `runparallel`): the counts
  use `tinterlocked`, but `s[i].addcase` updates the shared `tunivariate` from every thread
  without a lock, so the N Obs, Average and Std Dev columns vary from run to run with the same
  seed (4999 and 4998 instead of 5000). The p-values are not affected.
- Double Dekker MR-QAP's R-square test (`urestrictedqap`, called by
  `tmrqapdekker.runrsquaredpermutations`) does not use the dialog's seed reproducibly: the same
  seed gave 0.014, 0.022 (parallel) and 0.015, 0.014 (serial) in four runs of the same data.

**Fix:** a lock (or per-thread accumulators) around `s[i].addcase`; seed the R-square
permutations from the dialog's seed, one per permutation, as the coefficients' are.

Done (6.850, tools): `utqapsim.runpermutations`' parallel loop keeps each permutation's
measures and adds them to the summaries afterwards in permutation order, so the Average, Std
Dev and N Obs columns are the serial run's; `tmrqapdekker.runrsquaredpermutations` sets
`trqapcorr.seed` from the dialog's seed (as advanced by drawing the coefficients' seeds), and so
does the legacy Double-Dekker routine (ucinet `xmrqapdekkersemipartial`). Test
`ucinet\Planning\tests\ties\`: two parallel Detailed runs give the same table with N Obs 5000
throughout, and the R-square p is 0.0145 in the parallel, serial and Betas runs and in a repeat
(it was 0.021, 0.017 and 0.0165). The R-square test still permutes serially and does not use
the per-permutation seeds; the seed now fixes its draws.

---

## 52. MR-QAP (Y permutation): the saved expected values are wrong; the mediation p counts each permutation k+1 times

**bug** · **fixed in UCINET 6.850** · found and fixed 19 October 2026 (fixing entry 50)

`xmrqapna.pas`, `networkregressionNA`:

- `lineartransformofmatrix` built the expected values (the `mrqap-predicted` dataset, "Expected
  values" in the dialog) from `x`, the design matrix, which after the permutation loop holds the
  last permutation's rows and only the cells used (one triangle for symmetric data, none with a
  missing X), read in the order of every off-diagonal cell. The saved values were wrong whenever
  more than one permutation was run: on the 6-cycle off by up to 0.91 (symmetric; the lower half
  of the matrix 0) and 0.80 (directed).
- With "Run mediation" checked, the indirect effect's `geindirect` was incremented inside the
  loop over the k+1 coefficients, so its count, and p, were multiplied by k+1; p was divided by
  `nperm` rather than the number of regressions run.

**Fix (6.850):** the expected values from the observed X's (`xmats`) and coefficients, missing
where an X is; `geindirect` counted once per permutation and divided by the regressions run.
Test `ucinet\Planning\tests\ties\`: the saved expected values match the fitted values to 4e-7
for symmetric, directed and asymmetric-Y data. The mediation change is not tested (it needs two
X's).

**What xucinet does:** `xmrqap()` does not save expected values and has no mediation option.

---

## 53. Permutation tests: how the observed arrangement is counted, and other counting defects

**bug** · **fixed in UCINET 6.850** · found 19 October 2026 (the survey for entry 49); decided and fixed the same day (Steve: "every routine should use the xucinet version"; "fix all, including legacy routines")

The routines did not agree on whether the observed arrangement counts as one of the
permutations, how many permutations they ran, or what their summaries included:

- **Counted twice:** QAP Relational CrossTabs (`utqaptab`) counted the observed table before
  the loop and again in `(1 + count) / (1 + nperm)`, so a proportion could exceed 1, and added
  it to the summaries.
- **Observed not counted** (p = count / nperm, which can be 0): ANOVA density models
  (`XCatC2`), MR-QAP by Y permutation (`xmrqapna`), QAP correlation (old) (`Xqap`),
  Moran/Geary (`Xiatc`), the legacy Regression (`Xregress`), the CLI's `densitydiff`.
- **nperm - 1 permutations run:** one-way ANOVA, the t-test, ANOVA density, MR-QAP by Y
  permutation, QAP correlation (old), Double Dekker MR-QAP (`umrqapdekker`), LR-QAP
  (`ulrqap`), node-level regression (`uMtxvecRegression.getypermsig`) and the CLI's `spatial`
  counted the observed as the first of nperm draws. ANOVA and the t-test then divided by
  nperm + 1.
- **Observed in the summaries:** Double Dekker MR-QAP (Perm Avg and Perm SD, serial path; the
  parallel path divided the SD by one too many), LR-QAP (Avg, SD, Min, Max, the coefficients'
  covariance), QAP correlation (old) (NPerm, Avg, SD, both biased toward 0), crosstabs, and
  the CLI's `groupden` (min, mean, max, SD).

**Rule (Steve, 19 Oct 2026):** xucinet's. Every routine runs the number of permutations asked
for; p = (1 + count) / (1 + permutations), the observed arrangement counted as one of them;
the summaries of the permutation distribution (mean, SD, min, max, N) hold the permuted values
only. LR-QAP's Sig.Upper (#39) is (1 + count + failed) / (1 + permutations).

Other defects, all fixed (6.850):

- Division by zero with fewer than 10 permutations in Join-Count, the E-I Index and QAP
  correlation (old), and with fewer than 100 in the legacy Double-Dekker regression, from the
  progress counter.
- Join-Count computed the E-I row and its p-values but hid them (`jc.nr:= 3`).
- Compare Densities > Against theoretical parameter (`xcomparedensity.rundensityparam`): the
  two-tailed count compared `abs(d - mean + param)` with `den1`; now `abs(d - mean)` with
  `abs(den1 - param)`.
- Legacy Regression (`Xregress`): the intercept's counts were never made; its proportions
  printed 0.000.
- Double Dekker MR-QAP, current (`umrqapdekker`) and legacy: a permuted coefficient below
  `doubleprecision` was set to 0 and the observed one was not; the snap is gone (the tie
  rule's tolerance covers rounding). Legacy: an observed t of `bna` (SE 0) is no longer
  compared.
- MR-QAP by Y permutation, mediation: the confidence interval read index 0 when nperm < 20 and
  zeros left by skipped permutations; it now runs over the permutations' indirect effects only.

Left as it is: Delia (`uc_randombinaryfixeddlg`) reports, for each pair, the share of random
matrices the observed co-occurrence strictly exceeds ("Positive") or falls below
("Negative"). That is the measure, not a p-value, so the convention does not apply.

Tests: `C:\Dev\ucinet\Planning\tests\ties2\` (25 of 25: with one permutation every summary
has SD 0 and min = max and every p is 0.5 or 1, in Double Dekker serial and parallel, MR-QAP
by Y permutation, QAP correlation (old), ANOVA density and LR-QAP; crosstabs' one-permutation
p is 1, was 1.5; Join-Count and the E-I Index with 5 permutations, Join-Count's E-I row; the
legacy Double-Dekker with 50; the legacy Regression's intercept against the exact values);
`ties\` 29 of 29 and `lrqap\` 54 of 54 (its Sig.Upper check counts the observed fit among the
draws). Not run: the CLI's `groupden`, `spatial`, `densitydiff` and Compare Densities against
a parameter.

**What xucinet does:** the rule (`perm_summary`).

---

## 54. Moran/Geary: always NaN since the July 2026 port; more than 32767 permutations wrap

**bug** · **fixed in UCINET 6.850** · found and fixed 19 October 2026 (testing entry 49)

Tools > Testing Hypotheses > Mixed Dyadic/Nodal > Continuous attributes > Moran/Geary
statistics (`Xiatc.intervalautocorrelation`):

- The G2 port of `numberlist` (tools `ug2dsl`, 10 July 2026) kept G1's test of `allocsize`
  (an error code, so nonzero meant failure); G2's `allocsize` returns true on success, so the
  list of attribute columns was never filled and every column number read as 0. The
  similarity matrix was all zeros and the statistic, its average and its standard error
  printed NaN, with p 1.000, for every input. `Xiatc` is `numberlist`'s only caller.
- The column list was bounded by the network's number of nodes, not the attribute file's
  columns, so "ALL" (an attribute file named without a column) read past the last column.
- `nperm` and the seed were `smallint`: 32768 permutations or more wrapped negative, none ran,
  and p printed NaN.

**Fix (6.850):** `if not dsl.allocsize(...)`; the column list re-read after the attribute file
is loaded, bounded by its columns; `nperm` and the seed `integer`. Test
`C:\Dev\ucinet\Planning\tests\ties2\`: Moran's I and Geary's C equal the formulas, and their p
values (40000 permutations) are within Monte Carlo error of the exact ones.

**What xucinet does:** has no Moran/Geary routine.

---

## 55. Legacy Regression and E-I Index: three display and dialog defects

**bug** · **open** · found 19 October 2026 (testing entry 53); not looked into

- Tools > Legacy Routines > Regression (legacy): Cancel in the dialog raises an access
  violation (not traced).
- The same routine's log prints the correlation matrix under "INVERSE OF CORRELATION MATRIX"
  and "Determinant = 1.00000000" (one predictor, r = 0.663; the inverse has 1.786 and -1.185),
  though its coefficients are right (0.1607 and 0.8344, as `lm`).
- E-I Index: the attribute's translation table shows "3 => 1" and "3 => 2" for an attribute
  coded 1 and 2 (the group sizes, it seems, in place of the old codes).

---

## 56. MtxVec objects not returned to the pool: a message box when UCINET closes

**bug** · **fixed in UCINET 6.850** · found 19 October 2026 (Steve: a "Ucinet 6 for Windows"
box after a run, "MtxVec.Controller.Pool[0].TMtx.Cache[2].Used = true, Item.RefCount = 1")

MtxVec checks its object pool when the program ends and shows a message box for every object
taken with `CreateIt` and never given back with `FreeIt`. In a headless run (`batch:`) the box
arrives after the script has finished, so the run hangs until killed. Found and reproduced:

- Node-level regression's permutation test (`uMtxvecRegression.getypermsig`, every run with
  permutations, menu and CLI `regress ... perm`): `partialcopy` links the observed copy's `A`
  to the regression's own, so freeing the copy returned the regression's `A` (which its
  destructor returned again) and never the copy's own. The copy was also not freed when the
  permutations raised an error.
- Eigenvector centrality (`ug3la.eigen`, menu and CLI `eigencent`, connected networks): its
  working matrix was never freed.
- Not reproduced but the same kind: `ug3la`'s `SVD`, `ginvert`, `solve`, `eigenasym` and
  `eigensym` returned nothing when an error was raised (no `try/finally`); the CLI's `regress`
  kept its regression object when the matrices differed in size; `uc_NodeRegression.calculate`
  (unused) never freed its object.

**Fix (6.850, tools `G3Tools/ug3la.pas`, `G2Tools/uMtxvecRegression.pas`; ucinet `Xdpmat.pas`
`regress`, `uc_NodeRegression.pas`):** every `CreateIt` paired with a `FreeIt` in a `finally`;
`getypermsig` gives the copy back its own `A` before freeing it. Tests: `eigencent(campnet)`
and the node-level regression lines of `Planning\tests\ties\` now exit without the box;
`ties` and `ties2` give the same results. Also `ucinet-cli.sh run`: a timed-out run's process
is now stopped by path as well, since the PID kill could miss it and the stray process then
locked `Uci.exe` against the next build.

**What xucinet does:** nothing to do (R has no such pool).

---

## 57. Factions: a last step that ignores the measure, and a fit from before it

**bug** · **fixed in the source after UCINET 6.856, not yet released** (ucinet #51) · found 1 January 2027 (Steve and Cowork, in xucinet's port; xucinet #80)

`factionsoptimize` in `uc_factions.pas` (ucinet 524f52d) sets `bestcost` from the search and then,
on symmetric data, calls `adjustpendants(resultpart)`, which moves every node with exactly one tie
into its neighbour's group. The cost is not recomputed, and `runfactions` prints it ("Final
proportion "correct"", "Final correlation (phi)", "Final modularity", "Final entailment"). The
partition printed and saved is the one from after the step, so the fit is not that partition's.
The CLI calls the same procedure. Read from the source, and seen in xucinet's port of it, seed 1:

- zachary, 4 factions, Hamming: 0.8182 printed; the partition's own figure is 0.8146.
- zachary, 2 factions, Entailment: 0.9872 printed; the partition has every node in one group, 1.

**Fix (Steve, 1 January 2027, xucinet #81):** the step is removed, with no option to keep it, so the
fit printed is the partition's own. It ignored the chosen measure, usually lowered the fit on
Hamming and phi, and could empty a group. Polish (via Label Propagation) moves such nodes on
request. Factions (legacy), `XFaction.pas`, still has the step. Test: `Planning\tests\polish\`
(48 dialog runs against `xfactions()`: 46 the same partition and fit; the other two are xucinet
#84, on networks with no node of one tie).

**What xucinet does:** the same: no such step. `xfactions()` also names the nodes that have ties but
none to their own group, and points to `xpolish()`.

---

## 58. MOCA: Q is wrong for directed data and counts the diagonal it was told to ignore

**bug** · **open** · found 1 January 2027 (porting; xucinet #79); read from the source, not run

Tools > Cluster Analysis > Measures of Clustering Adequacy (`uc_mocadlg.pas`, ucinet 524f52d) takes
Q from `umodularity2.modularity`, a unit whose own header says "do not use for production code" and
"all assume symmetric d".

- It subtracts the square of each group's row total; for directed data Newman's Q needs the row
  total times the column total, as `umoca.pas` (Johnson's clustering) and `umodularity3.pas`
  (Homophily) have. The dialog does not symmetrize by default and gives no warning.
- It includes the diagonal in the row totals and in the within-group sums whatever "Ignore diagonal
  values" says; the other measures obey the box.
- Yules multiplies cell counts as 32-bit integers (`fa*fd`, `fb*fc`), which overflow on large
  networks; `umoca.pas` uses `int64`.

**What xucinet does:** `xmoca()` uses the directed form of Q and ignores the diagonal; it does not
report Yules.

---

## 59. Polish (via Label Propagation) and `polishpart()`: five defects

**bug** · **fixed in the source after UCINET 6.856, not yet released** (ucinet #52) · found 1 January
2027 (Steve and Claude Code, porting; xucinet #83);
seen in 6.856 unless noted

`uc_PolishPartition.pas` (menu) and `runpolishpart` in `Xdpmat.pas` (ucinet 524f52d).

- **Identity** (menu): the code makes each node its own group when the partition box is empty or
  says Identity, but OK first requires a file of that name and stops with "Unable to find one or
  more input files"; past that, `run` goes on to `partmat.loadhdr(inputpartfn.Text)` anyway.
- **Number of changes** (both): the result, renumbered 1, 2, ..., is compared with the original
  codes. With groups coded 10 and 20 on zachary, 34 changes are reported for 34 nodes.
- **Several relations** (both): every relation is polished and logged, but the saved dataset
  holds only the first relation's result.
- **Several relations** (menu): the input partition is overwritten by the first relation's result,
  which is where the second relation then starts.
- **Missing ties** (menu; read from the source): `segregate` on a matrix counts any cell above 0, and
  a missing cell is stored as 1e38. The command leaves missing cells out.

Not a defect: the output of `polishpart()` is allocated with one column per relation, not per
partition, but `copyvec2col` enlarges the array; three partitions come back right.

Request: neither has a random number seed, so a run cannot be repeated.

**Fix (1 January 2027, `polishonepartition` in `uclustools.pas`, used by both):** all five, and a seed
("Random number seed" in the dialog, `seed:` in the command; printed in the log). The saved dataset
has one level per relation and one column per partition. The log lists the nodes moved, those
placed by the lower group number, and the modularity before and after. A partition with
missing values is not polished. The rule is unchanged, and so are the results of the other routines
that call `segregate` (QuickClus and Factor-Based Community Detection, compared on the old and new
builds; `tfactions.runpolish` is reached by no menu item or command).

**What xucinet does:** `xpolish()` polishes one partition on one relation, counts the nodes
that moved, does not count missing ties, and takes a `seed`. With the same seed the fixed UCINET gives
the same partition and the same log lines (304 of 304 partitions, `Planning\tests\polish\`).

---

## 60. Factions by modularity: rounding decides between equally good moves

**bug** · **fixed in the source after UCINET 6.856, not yet released** (ucinet #53) · found 1 January
2027 (xucinet #84)

`modularity` in `uc_factions.pas`, through 6.856, adds up `eii/numedges - sqr(ai/numedges)` in floating point. Moves that
give exactly the same modularity can then differ in the last digit, and the search, whose rule is to
take the last of the best moves, takes another one and can end in a different partition. The result is
a legitimate one, but it depends on rounding, and so possibly on the build (32- or 64-bit; not
tested). Hamming, phi and entailment are computed from the same few counts each time and are not affected.

Seen in 8 of 120 runs by modularity (zachary, campnet and a random network, 2 to 6 factions, seeds 1
to 8) against xucinet, which compares whole numbers.

**Fix (1 January 2027, Steve):** compute the cost from integers: with m = `numedges`, (m*m - sum of (m*eii - ai*ai)) / (m*m), the
sum in `int64`, one division at the end. All 120 runs now agree with `xfactions()`, and the 45 runs by
Hamming, phi and entailment are the same as before the fix (`Planning\tests\polish\`).

**What xucinet does:** the same (it had the same defect until #84).

---

## Fixed since this list started

- **Local Sparsification (L-Spar)** — **fixed in UCINET 6.850** (entry 45): the d^e keep rule,
  symmetrized ranking, missing cells, tie-breaks, the SIGMOD citation, and ranking by tie value.
  `xsparsify()` follows it.
- **`dichot()` zeroed the diagonal** — **fixed in UCINET 6.849**. It now keeps
  it, which is what we argued for: on 2-mode data zeroing the pseudo-diagonal
  deleted 12 of davis's 89 attendances. The special case is gone from
  `dichotomize()`, the density fixtures were regenerated on 6.849, and the
  ledger entry has been removed.
- **2-mode average degree divided by the column count** — **fixed in UCINET
  6.849**, which divides by the number of nodes across both modes: davis reports
  89/32 = 2.781 rather than 89/14 = 6.357. xucinet follows it. The ledger entry
  about the denominator has been removed; what remains in the ledger is only
  that we print two extra per-margin lines beside UCINET's figure, which is an
  addition of ours and not a UCINET defect.
- **`eigenvec()` ignored its assigned output name for asymmetric input** —
  **fixed in UCINET 6.849**, same day it was reported. Issue 3 above has the
  detail; the fixtures were regenerated and the strays deleted.
