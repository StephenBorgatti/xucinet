# Community Detection Meta-Method: Specification

Oct 12, 2026 · @Steve Borgatti

## Purpose and scope

The meta-method generates candidate partitions of a network from several community detection algorithms, repairs them to satisfy user-selected constraints, scores them on several criteria, and returns the best partition together with the full table of candidates. It is to be implemented in the xucinet 2.0 R package and in Delphi (UCINET).

The rationale has two parts. First, modularity maximization and related problems are NP-hard, and each algorithm is a heuristic that may miss the optimum; running several algorithms with many random starts gives a better search. Second, the modularity landscape is typically degenerate (Good, de Montjoye and Clauset 2010): many structurally different partitions have Q close to the maximum. Choosing among these near-optimal partitions using additional criteria is therefore justified.

The first version handles undirected, unweighted networks with non-overlapping classes. Weighted and directed extensions are listed under open questions.

## Criteria definitions

Criteria are of two kinds. Scores are continuous measures of fit, used to rank partitions. Constraints are yes/no conditions that a partition either satisfies or not. Notation: A is the adjacency matrix, k\_i is the degree of node i, m is the number of edges, c\_i is the class of node i, and k\_iC is the number of ties from node i to members of class C (excluding i itself).

**Scores**

Modularity, with resolution parameter γ (default 1):

```latex
Q = \frac{1}{2m} \sum_{i,j} \left( A_{ij} - \gamma \frac{k_i k_j}{2m} \right) \delta(c_i, c_j)
```

Correlation: the Pearson correlation, over all unordered pairs i < j, between A\_ij and S\_ij, where S\_ij = 1 if c\_i = c\_j and 0 otherwise. This is undefined when every node is in one class or every node is in its own class; such partitions receive a missing value.

Node satisfaction rate: the proportion of non-isolate nodes that satisfy the node satisfaction constraint below. Reported as a score even when the constraint is not enforced.

Stability: for the selected partition, the mean over nodes of the proportion of candidate partitions in which the node is co-assigned with the same set of class-mates. A simpler alternative is the mean adjusted Rand index between the selected partition and all other candidates. See open questions.

**Constraints**

| Constraint | Definition | Default |
| --- | --- | --- |
| Node satisfaction | For every non-isolate node i, k\_i,own ≥ k\_iC for every other class C | On |
| Node satisfaction (strict) | For every non-isolate node i, k\_i,own > k\_i − k\_i,own | Off |
| Connected classes | Each class induces a connected subgraph | On |
| Class cohesion | For every class C, ties within C exceed ties from C to the rest of the network | Off |
| Minimum class size | Every class has at least min\_size members, isolates excepted | On, min\_size = 2 |
| Maximum number of classes | Number of classes ≤ max\_classes | Off |
| Minimum number of large classes | At least two classes contain at least 10% of non-isolate nodes | Off |

The connected classes constraint covers the case of classes containing members of different components. Isolates are handled separately (see Procedure).

## Procedure

The procedure has six steps, run in this order.

1. Preprocessing. Symmetrize and dichotomize the input. Identify isolates. Isolates are removed before candidate generation, placed in a single class labeled "isolates" in the output, and excluded from all scores and constraints.
2. Candidate generation. Run each selected algorithm on the network without isolates. Stochastic algorithms are run n\_starts times (default 20) with seeds derived from the user-supplied seed. Deterministic algorithms are run once. Partitions are relabeled to a canonical form (classes numbered in order of first appearance) and duplicates are removed.
3. Repair. Applied to a copy of each candidate. Both the original and the repaired version are kept as candidates. The repair steps run in the fixed order below, and the sequence is repeated until a pass makes no change or max\_repair\_iter passes (default 50) are reached.
   1. Split. If connected classes is on, split each disconnected class into its connected parts.
   2. Relocate. If node satisfaction is on, find the dissatisfied node with the largest deficit (max over other classes C of k\_iC, minus k\_i,own) and move it to the class to which it has the most ties. Ties between destination classes are broken by the larger gain in the primary score. Repeat until no node is dissatisfied. Each move strictly increases the total number of within-class ties, so this step terminates.
   3. Absorb. If minimum class size is on, move each member of a class smaller than min\_size to the class to which it has the most ties. A class that is an entire component smaller than min\_size is left as is, since merging it would violate connected classes.
4. Scoring. Compute all scores for every candidate and record which constraints each candidate satisfies. Constraints that are switched off are still evaluated and reported, but not used for selection.
5. Selection. Apply the chosen strategy (below) to the candidates that satisfy all active constraints (the feasible set). If the feasible set is empty, return the candidate with the highest primary score, with a warning listing the constraints it fails.
6. Refinement (optional, default on). Starting from the selected partition, repeatedly move single nodes to whichever class most increases the primary score, accepting a move only if the result still satisfies all active constraints. Stop when no improving move exists. If refinement changes the partition, the refined partition is added to the candidate table and becomes the selected partition.

**Selection strategies**

- constrained (default). Select the feasible candidate with the highest primary score.
- near\_optimal. Find the highest primary score among feasible candidates, call it P\_max. Retain feasible candidates whose primary score is at least P\_max − tol × |P\_max| (default tol = 0.02). Among these, select the one with the highest secondary score. Remaining ties are broken by the primary score.
- pareto. Among feasible candidates, find the set that is non-dominated on the primary and secondary scores. Rescale each score to the range 0 to 1 within that set and select the candidate closest (Euclidean distance) to the point (1, 1). The whole non-dominated set is flagged in the output.

**Consensus strategy**

The consensus strategy does not select one candidate. It builds a partition from the agreement among an ensemble of candidates, and places nodes whose placement varies across the ensemble in an undetermined category. Under this strategy, steps 5 and 6 above are replaced by the following.

1. Ensemble. The user chooses which candidates enter the ensemble: near\_optimal (default; the feasible candidates whose primary score is within tol of P\_max), feasible (all feasible candidates), or all (every candidate). Each distinct partition counts once.
2. Co-assignment. Compute the matrix P, where P\_ij is the proportion of ensemble partitions that place i and j in the same class.
3. Cores. Nodes i and j are in the same core if P\_ij ≥ consensus\_threshold (default 1). At the default, this relation is transitive and the cores are the finest common refinement of the ensemble partitions. Below 1, the relation is not transitive, and cores are taken as the connected components of the graph in which i and j are linked if P\_ij ≥ consensus\_threshold.
4. Undetermined nodes. Nodes in cores with fewer than min\_core\_size members (default 3) are placed in a single class labeled "undetermined". Isolates keep their own label.
5. Ambiguity score. For each non-isolate node i, compute the mean of P\_ij over the members j of each retained core (excluding i itself), and take the largest of these means. The ambiguity score is 1 minus this value. A score of 0 means that, in every ensemble partition, i is placed with all members of some core.
6. Disagreement type. For each node i and each pair of ensemble partitions A and B, the disagreement is nested if i's class in A contains, or is contained in, i's class in B, and crossing otherwise. Report for each node the proportion of partition pairs in which its placement is crossing. Crossing disagreement indicates a position between groups; nested disagreement indicates that the methods differ in resolution.
7. Optional assignment. If assign\_undetermined = TRUE (default FALSE), each undetermined node is also assigned to the core with which it has the highest mean P\_ij. This assignment is reported in a separate vector, so that the undetermined label is not lost.

**Algorithms**

| Algorithm | R (igraph) | Delphi | Stochastic |
| --- | --- | --- | --- |
| Louvain | cluster\_louvain | To implement | Yes |
| Leiden (modularity objective) | cluster\_leiden | To implement | Yes |
| Fast greedy | cluster\_fast\_greedy | To implement | No |
| Leading eigenvector | cluster\_leading\_eigen | Optional | No |
| Walktrap | cluster\_walktrap | Optional | No |
| Label propagation | cluster\_label\_prop | Optional | Yes |
| Infomap | cluster\_infomap | Optional | Yes |
| Factions (correlation, tabu search) | To implement | Existing UCINET routine | Yes |

The Delphi version can start with Louvain, Leiden, fast greedy and factions. Algorithms that return a hierarchy (fast greedy, walktrap) contribute the level with the highest modularity.

## Interface and defaults

The R function signature below is a proposal; the name and argument style should follow existing xucinet conventions. The Delphi dialog should expose the same options with the same defaults.

```r
community_meta(
  x,                         # adjacency matrix or igraph object
  primary      = c("modularity", "correlation"),
  secondary    = c("correlation", "modularity", "satisfaction"),
  strategy     = c("constrained", "near_optimal", "pareto", "consensus"),
  tol          = 0.02,       # near_optimal, and consensus with ensemble = "near_optimal"
  resolution   = 1,          # gamma in Q
  algorithms   = c("louvain", "leiden", "fast_greedy", "walktrap",
                   "leading_eigen", "label_prop", "infomap"),
  n_starts     = 20,
  seed         = NULL,
  node_satisfaction        = TRUE,
  node_satisfaction_strict = FALSE,
  connected_classes        = TRUE,
  class_cohesion           = FALSE,
  min_size                 = 2,     # NULL to switch off
  max_classes              = NULL,
  min_large_classes        = NULL,  # e.g. 2
  large_class_share        = 0.10,
  repair       = TRUE,
  refine       = TRUE,       # ignored under consensus
  max_repair_iter = 50,
  # consensus strategy only:
  ensemble            = c("near_optimal", "feasible", "all"),
  consensus_threshold = 1,
  min_core_size       = 3,
  assign_undetermined = FALSE
)
```

If secondary equals primary, the function stops with an error. If strategy is constrained, secondary is computed and reported but not used.

The defaults reflect the following choices. Modularity is the primary score because it is the most widely used and reviewers will expect it. The constraints that are on by default (node satisfaction, connected classes, minimum size 2) are those that most users would accept without argument. Class cohesion, the strict satisfaction condition, and the limits on number of classes are off by default because they encode stronger assumptions about what groups should look like.

## Output

The function returns a list (R) or a set of output datasets (UCINET) with four components.

| Component | Contents |
| --- | --- |
| partition | Class membership vector for the selected partition, isolates included and labeled |
| candidates | One row per candidate: source algorithm, start number, whether repaired or refined, number of classes, every score, one logical column per constraint, feasible (yes/no), pareto (yes/no), selected (yes/no) |
| memberships | Matrix of all candidate partitions, nodes by candidates, so that any candidate can be retrieved |
| settings | All argument values used, including the seed and the package version |

Under the consensus strategy, partition contains the core classes, with undetermined nodes and isolates labeled. Four further components are returned: coassignment (the P matrix), ambiguity (the ambiguity score for each node), crossing (the proportion of partition pairs in which each node's placement is crossing), and assigned (the optional assignment of undetermined nodes, or NULL). The candidates table flags which candidates were in the ensemble.

The print method should report the selected partition's source, its scores, the number of feasible candidates, and how far its primary score is from the highest primary score among all candidates (feasible or not). The last figure shows the user how much the constraints cost in terms of the primary score.

## Testing and cross-implementation consistency

The R and Delphi random number generators differ, so the two versions will not produce the same partitions from the same seed. Consistency is tested at the level of components that are deterministic given their inputs.

1. Scoring. For a fixed set of partitions supplied as input, both versions must return identical values (to 1e-10) for every score and identical results for every constraint. Test partitions should include edge cases: one class, all singletons, a partition with isolates, a partition with a disconnected class.
2. Repair. Given the same input partition, both versions must return the same repaired partition. This requires that tie-breaking in the relocate and absorb steps be fully specified, including a final tie-break by lowest class number and then lowest node index.
3. Selection. Given the same candidate table, both versions must select the same partition under each strategy. Under consensus, they must also return the same P matrix, cores, ambiguity scores and crossing proportions.
4. Refinement. Given the same starting partition, both versions must reach the same refined partition, which requires the same node visiting order (node index order) and the same tie-breaking.

Test datasets: Zachary karate club (check that the max-Q Louvain partition is flagged as failing node satisfaction and that repair produces a satisfying partition); a network with several components and isolates; LFR benchmark graphs with known planted partitions at several mixing levels, to compare selected partitions against the planted ones under each strategy. Reference outputs from the R version can be stored as files and read by the Delphi tests.

## Open questions

- Stability measure. Choose between the co-assignment measure and mean adjusted Rand index, or report both.
- Tolerance for near\_optimal. The fixed default of 2% is arbitrary. An alternative is to set it from the variability of the maximum Q across edge-perturbed copies of the network, so that near-optimal means not distinguishable from the maximum given the data. This is more defensible but slower.
- Class loss during repair. Relocation can empty a class. Decide whether this is acceptable or whether a class should be protected once it falls to min\_size.
- Significance testing. If added, null graphs (configuration model) must be run through the same meta-procedure, not a single algorithm, or the test will be biased toward finding structure.
- Description length (Infomap map equation or SBM) as a third primary score, which would give a principled penalty for the number of classes.
- Weighted and directed networks: which criteria generalize directly (Q, correlation, satisfaction with weighted ties) and which need new definitions.
- Whether the minimum-large-classes constraint should use a share of nodes or a share of total degree.

* Consensus ensemble weighting. Each distinct partition currently counts once. An alternative weights partitions by how often they were found, or downweights partitions from closely related algorithms so that they do not count as independent opinions.
* Consensus threshold below 1. Connected components of the threshold graph can chain dissimilar nodes into one core. Requiring cores to be cliques in the threshold graph avoids this but may not give a unique answer.
* Whether to restrict the consensus ensemble to partitions with similar numbers of classes, to reduce nested disagreement before it reaches the ambiguity score.
