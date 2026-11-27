# Node attributes and node-level results: plan

24 Nov 2026, Claude Code, for Steve (and Cowork). Draws on Cowork's review of 23 Nov.
Status: step 1 done (#58). **Steve, 25 Nov: yes to 4a, 4b, 4c; 4d, drop the precomputed
betweenness and eigenvector columns.** Then: zachary's `Strength` is renamed
`supportstrength` in step 3. No code path confused it with the relation, but it read badly.
pv504 loses all four precomputed scores (Degree, Closeness, Betweenness, Eigenvector),
camp92 its Betweenness. **4e: Option A, and the names below (Steve, 25 Nov).** Nothing is
open.

## 1. The problem in one paragraph

Two kinds of node-level variable exist: **attributes** that come with the data (Club, Gender,
Age), and **scores** that xucinet computes (Degree, Eigenvector, Cluster). Today both are
awkward to use as variables. Attributes live in separate `_attr` data frames, so every call
needs `data = zachary_attr`. Scores live inside the report, so every use needs
`cent$nodes$Eigenvector`. Both use capitalised names, against the package rule that users
type only lowercase. And `cent$nodes$2StepReach` is not valid R at all.

## 2. What exists today (checked 23-24 Nov)

**Two kinds of object.**

| Object | Made by | Holds |
|---|---|---|
| Network (`xucinet`) | datasets, `xread*()`, transformations | `$data`: one or more relations (`zachary`: Connection, Strength), plus `$mode`, `$directed`, `$title`, `$notes`, and optionally `$attributes`, a data frame of node attributes |
| Report (`xucinet_output`) | every analysis routine | `$nodes`: the node table (NULL for whole-network routines such as `xdensity`), `$summary`, `$matrices`, `$assumptions`, `$call` |

**Attributes on networks.** The `$attributes` slot exists and works. `xattributes(net)` reads
it, `.uci` and `.vna` files fill it, and `xmatch(..., attach = TRUE)` fills it. Every routine
that takes an attribute by name (`attribute =`, `nodecolor =`, `partition =`) looks for it
there. But **none of the 33 shipped networks uses the slot.** Their attributes ship as 14
separate `_attr` data frames. Every one of them has exactly the network's labels in the same
order.

**Where attributes survive.** They are kept by `xsymmetrize()`, `xdichotomize()` and the
`.uci` round trip. They are **lost** by subsetting (`z[1:10]`) and by `xunpack()`. The `##h`
format has no room for them.

**Lookup order: fixed 24 Nov (#58).** A name is now looked for in `data =` first, then on the
network. Before the fix, a network with attributes made `data =` invisible: the network's
value won even after the user had edited the `_attr` table and passed it explicitly.

**Reports as data.** `as.data.frame(cent)` works, so `lm(Betweenness ~ Club, data = cent)`
already works, apart from the attributes. `cent$Eigenvector` returns NULL. Design note G2(c)
(20 Sep) planned for it to work, but it was never built.

## 3. The plan

### Step 1: `data =` wins over the network (done, #58)

What the user passes in the call beats what the network carries. A name missing from
`data =` is still found on the network, and the error message lists both tables.

### Step 2: reports answer `$` with their node columns (done, #60)

`cent$eigenvector` returns the column of `cent$nodes`. The report's own parts (`nodes`,
`summary`, `matrices`, `assumptions`, `call`, ...) come first, so the 86 places in the
package that read `x$nodes` do not change. A `.DollarNames` method makes RStudio's tab
completion offer the columns. `data =` accepts a report anywhere it accepts a data frame.

```r
cent <- xcentrality(zachary)
xplot(zachary, nodesize = cent$eigenvector)
xplot(zachary, nodesize = "eigenvector", data = cent)
lm(betweenness ~ club, data = cent)          # with step 4, club comes from the network
```

*Not chosen: making the report itself a data frame* (Cowork's alternative). It would give
`head()`, `merge()` and ggplot for free. But a third or more of the routines have no node
table (`xdensity`, `xtransitivity`, `xreciprocity`, every whole-network routine), so reports
would split into two kinds. The book's code says `$nodes` throughout. And the report parts,
stored as attributes of a data frame, are silently dropped by many common operations.

### Step 3: lowercase names for the data, UCINET headings for the printed report (done, #61)

Column names in every node table become lowercase, valid R names: `degree`, `eigenvector`,
`twolocal`, `betacent`, `twostepreach`, `kcoreness`, `cluster`. Each table carries its UCINET
headings ("Degree", "2StepReach") in an attribute, and `print()` shows those. **The printed
report does not change.** Name lookups ignore case, as relation names already do (#31), so
`"Eigenvector"`, `cent$Eigenvector` and the book's present calls keep working.

The same rule for the attribute tables: `club`, `gender`, `age`. The ugly pv504 names
(`HiEd#`, `Empl Class`, `Enterprise%`) become `hied`, `emplclass`, `enterprisepct`.
Variables a user reads from their own files keep the user's names. Case-insensitive lookup
covers them.

### Step 4: shipped networks carry their attributes (done, #62)

Each network with an `_attr` table gets it in `$attributes`, joined **by node label**
through `xmatch()`, never by row position. The build script checks that every label matches.
Then:

```r
xplot(zachary, nodecolor = "club")
xhomophily(zachary, attribute = "club")
```

The `_attr` objects keep shipping for the book's existing calls and for chapter 5 (see
4c). They are the same data, so the build script makes both from one source and a test
checks that they agree.

Fix at the same time: subsetting and `xunpack()` keep the attributes (subsetting keeps the
matching rows).

### Step 5: book and docs

Text changes in `asnr2e/docs/text-changes.md` for every chapter call whose form changes.
DIFFERENCES gets nothing, since UCINET has no equivalent. SPEC gets an addendum for steps 2-4.

## 4. Decisions for Steve

**4a. Step 2, `$` on reports: yes or no?** Recommended: yes. It is small, and nothing
breaks.

**4b. Step 3, lowercase names with printed headings: yes or no?** Recommended: yes, before
the book's code is final. Every later chapter edit costs more. Cost: snapshot tests that read
a column by name, and text changes wherever a chapter shows a column name.

**4c. Step 4, attach attributes to the shipped networks: yes or no, and how to teach it?**
Recommended (Cowork's split): yes, and use the short form (`nodecolor = "club"`) in most
chapters. Chapter 5 shows the separate table and `xmatch()`, because real data arrive as two
files joined by node ID. Readers then see both forms, each in its place.

**4d. Name clashes inside a dataset.**
- `zachary_attr` has a column `Strength`, which is also the name of one of zachary's
  relations. No function confuses them, but a reader might. Rename the column, for example
  to `strengthfaction`, or leave it?
- `pv504_attr` and `camp92_attr` carry precomputed centralities (`Betweenness`,
  `Eigenvector`, ...). They sit beside `xcentrality()`'s columns of the same name, which is
  harmless in code but confusing in `lm(betweenness ~ ...)`. Drop them from the shipped
  attributes, or keep them as in UCINET's files?

**4e. Two-mode networks.** `supremecourt` (9 judges by 376 cases) has two tables,
`supremecourt_judges_attr` and `supremecourt_cases_attr`. A 2-mode network needs row
attributes and column attributes. Proposed: `$attributes` holds one table over all nodes,
rows then columns, with a `mode` column, the form `xbipartite()` already produces, and
judge-only variables are NA for cases. The alternative is two slots. Neither is built yet.
The proposal changes nothing for 1-mode data.

*Cowork, 25 Nov:* users arrive with three objects (network, cases table, judges table), so
what matters is that they never have to build the stacked table themselves. Done and planned:
- **Done (#59):** xplot matches node values by label, and nodes without a value are drawn
  as missing. So `xplot(supremecourt, nodecolor = "Year", data = supremecourt_cases_attr)`
  works with the table as it comes. It failed before with "376 values but 385 nodes".
  Missing nodes that are not exactly one mode give a warning, and labels that match no node
  are an error.
- **For step 4:** attaching takes one table per mode, e.g.
  `xmatch(net, rows = cases_attr, cols = judges_attr, attach = TRUE)`, and builds the stacked
  table and its `mode` column itself.
- **For step 2:** `data =` accepts a list of tables, `data = list(cases_attr, judges_attr)`,
  for plots that use variables from both modes.

With these, Option A is only the stored form. Users and the book work with one table per mode.

## 5. Order of work

1. #58, the lookup order. **Done**, commit on 24 Nov.
2. Step 2. **Done** (#60, 25 Nov), with `data = list(...)` from 4e.
3. Step 3. **Done** (#61, 26 Nov). Node tables and `_attr` tables also accept the old
   names and the headings, so the book's code keeps working except in base R formulas.
4. Step 4 and the subsetting and `xunpack()` fixes. **Done** (#62, 27 Nov), with per-mode
   `xmatch(rows =, cols =)` from 4e. The datasets are re-saved with their attributes.
5. Book text changes for steps 3 and 4, in one pass, once both are in.

Steps 2 and 3 are independent of step 4. If 4c waits for the coauthors, 2 and 3 can go ahead.
