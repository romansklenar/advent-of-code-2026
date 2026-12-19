# One reference algorithm per day

Every port solved the puzzles its own way, so [`benchmarks.md`](benchmarks.md) compares whole
solutions. To compare the languages, every port implements the same algorithm for each day: the
references below, adopted on 2026-12-19 in Rust, Go, Ruby (and Spinel) and Rattle, with the open
questions decided as their proposals say.

The candidates come from each port's final version (and its naive one where that is a genuinely
different, simpler algorithm). They were surveyed from every port's code and docs; the claims
cited below were checked by that survey, not all of them again here.

**How the reference is chosen, in order:**

1. **Portable:** idiomatic in Rust, Go, Ruby (also Spinel's static subset) and Rattle's Rust
   dialect, with common data structures only (`Vec`, the default hash map and set, sort, a queue,
   a binary heap). No language-specific tricks: no FxHash, `math/big`, SIMD or wide-word bit
   tricks, no packed-integer keys.
2. **Best complexity** among the candidates: a slow algorithm mostly measures itself.
3. **Readable and simple** (readability comes slightly before speed in this repo).
4. **The same work and contract:** the same parsing and validation, and no reliance on a property
   of only our input unless every port shares it.

## The table

| Day | Part | Candidates (port: algorithm) | Reference | Why |
|---|---|---|---|---|
| 1 | 1+2 | Go: map, keep the best 3. Ruby: `tally` + `max_by(3)`. Rattle: map, then sort all pairs. Rust: dense array if IDs < 2^16, else FxHashMap, 3 slots | Default map, then one pass keeping the top 3 by `(count, id)` (Go) | O(n + k), no assumption about the ID range |
| 2 | 1 | All: sum of per-letter distances | The inline formula | Already shared |
| 2 | 2 | All: closed form over the colour counts | The same | Already shared |
| 3 | 1 | Rust: per-row bit masks. Go, Ruby: pairs within a row via sorted columns. Rattle: all pairs of trees | A tree lookup by cell (a `bool` grid, or Ruby's row strings) + sorted tree columns per row, pairs within a row | The portable form of the row-pair algorithm; Rattle's all-pairs scan is its 154× gap |
| 3 | 2 | Rust: masks for rows, columns and diagonals with popcount. Go, Ruby: canonical side, pruned. Rattle: all pairs | The Go/Ruby search with pruning | The masks are about 64× faster but need wide words and popcount (bignums in Ruby) |
| 4 | 1+2 | Go, Rattle: try p = 1, 2, …, check class by class. Ruby: the same. Rust: bit planes and period tables (part one), filtered chunk checks (part two) | Class-by-class check (Go/Rattle; Rattle's is proved) | Simplest and portable; parsing dominates everywhere |
| 5 | 1 | Go, Rattle: three levels with a set. Ruby: shared level search. Rust: bitmap below 4096 + FxHashSet | Three levels with the default set, one shared `press` | Simple and exact |
| 5 | 2 | Go, Rattle: BFS over 0..=9999 with a `bool` array. Rust: DFS + bitmap. Ruby: flag array | BFS with a `Vec<bool>` of 10 000 | The puzzle bounds the domain, so a dense array is not a trick here |
| 6 | 1 | Go: row-by-row layout + full grid check. Rattle: two BFS from corners. Ruby, Rust: walk the diagonal (Ruby without a grid check) | Row-by-row layout + full check (Go) | Parsing is O(V + E) anyway; the same validation everywhere |
| 6 | 2 | Go: similarity via Gaussian integers. Rust: matrix solve in `i128`. Ruby, Rattle: try the 8 orientations | The 8 orientations | The puzzle allows turns and flips; 8 cases are simplest and fit `i64` |
| 7 | 1+2 | Rust: propagation (part one), union-find + sparse elimination (part two). Go: incremental Gauss–Jordan with occurrence lists. Ruby: ±1 pivots, lazy back-substitution. Rattle: sparse Gauss–Jordan, scanning every row per pivot | Ruby's scheme, one solver for both parts, checked `i64` fractions | The only one measured linear on an adversarial chain (`ruby/docs/day07.md`, "Optimisations") |
| 8 | 1+2 | Rust: `u128` integer square root, runs in part two. Go: float `sqrt` ± 1. Ruby: `Integer.sqrt`. Rattle: integer binary search | Per letter, the block found by integer binary search | No float, isqrt or `u128` needed; an extra log factor in microseconds |
| 9 | 1+2 | Rust, Ruby, Rattle: edge states + degree-2 propagation, then the loop rules, DFS fallback. Go: shape masks + tables | The edge-state design; the fallback counts up to two solutions | Three ports already use it, and it reads better than mask tables |
| 10 | 1 | Go, Ruby: flood fill, each robot's nearest shelter. Rust: BFS + bitmask DP assignment. Rattle: Hungarian assignment | The Go/Ruby model | Best complexity, simplest, the same contract as part two (see the open questions) |
| 10 | 2 | All: A* with a bucket queue. Heuristic: Go, Rattle the max of single-robot and pair tables up to 4096 entries; Ruby pairs up to 1024; Rust the farthest robot only. Store: Rust and Go an array for small states, else a map; Rattle a map | A*, LIFO buckets, heuristic = max(single robot, pair tables of size product ≤ 4096), default map | The pair tables are what matters (about 37× fewer expansions in Ruby's notes); Rattle already matches |
| 11 | 1 | All: direct simulation (Rust in `i128`) | The same in checked `i64` | Already shared |
| 11 | 2 | Go: forward list of boundary deltas. Rust, Ruby, Rattle: backward over merged intervals | Go's forward deltas | Its cost does not depend on how many preimage intervals there are; Go's 30–50× lead |
| 12 | 1 | Go, Rattle: per block a 4×4 matrix between the middle doors, Dijkstra, refusal of other shortcuts. Rust, Ruby: general port summaries + pruning + all-pairs Dijkstra | The Go/Rattle model, a cell as a level-0 block (Rattle) | Bounded and simpler; every port relies on doors in the middle of each side |

## What each port changed (done on 2026-12-19)

| Day | Changes |
|---|---|
| 1 | Rattle: top-3 pass instead of the sort (small). Rust: drop the dense array, FxHash and the hand-written parser (moderate) |
| 2 | Contract only: Go accepts whitespace inside the program; Rattle uses ASCII whitespace only |
| 3 | Rattle: per-row lists instead of all pairs. Rust: grid + lists instead of masks (mostly deletion). Ruby: add validation |
| 4 | Rust: delete the planes, tables and chunk check. Ruby: add validation, measure without its `tally` dedup |
| 5 | Rust: default set, BFS instead of DFS. Go: general `[A->B]`, overflow checks. Ruby: `[/0]` is an error |
| 6 | Rust: new layout and the 8 orientations (moderate–large). Go: the 8 orientations. Ruby: grid check + layout |
| 7 | Rust: drop the propagation and union-find (medium). Go: lazy update instead of occurrence lists, no `math/big`. Rattle: no scan of every row |
| 8 | Rust: drop runs and `u128`. Go: binary search instead of float `sqrt`. Ruby: promote its binary search |
| 9 | Go: rewrite masks as edges (medium). Rust, Ruby: count up to two solutions |
| 10 | Rust: drop the DP assignment, add pair tables, default map (moderate). Rattle: drop the Hungarian assignment. Go, Ruby: drop the dense array; Ruby's pair limit 4096 |
| 11 | Rust, Ruby, Rattle: rewrite part two forwards (about 50 lines each, shorter than today) |
| 12 | Rust, Ruby: rewrite the summary layer (Ruby needs a plain binary heap, which Spinel lacks). Go: small |

## Decisions that cut across days

- **Parsing inside the timed call**, from the raw text, with the same validation in every port.
- **Each language's default hash map and set**, keys as plain values or tuples, and no result or
  amount of work that depends on iteration order.
- **Dense arrays only where the puzzle bounds the domain** (day 5's 10 000 values), never where
  only our input is small.
- **Checked 64-bit integers in Rust, Go and Rattle**, overflow an error: no `i128`/`u128`, `num-rational` or
  `math/big`; day 7's fractions are a checked `i64` pair in the 64-bit ports. Ruby keeps its
  exact integers and `Rational` (no 64-bit refusal: on inputs beyond 64 bits it answers where the
  others report "unsupported"; Spinel's binaries stop with a `RangeError` there).
- **One error contract** (no answer / malformed / unsupported) and one empty-input rule (an empty
  sum is 0; a missing required item is "no answer"), which differ on days 2–5 and 8 today.
- **Ruby:** the reference replaces the readable version; the `*_fast` twins leave the comparison.

## Open questions

1. **Day 10 state key:** every port packs the joint state into one integer, which criterion 1 calls
   a trick; a tuple key is portable but slower, especially in Ruby. Proposal: allow the packed
   `u64` here, since it is plain arithmetic in every language.
2. **Day 10 part one, robots sharing a compartment:** no port solves part two then, and the general
   assignment is unproved. Proposal: the Go/Ruby model, with a shared compartment unsupported in
   both parts.
3. **Day 3:** portability over masks that are about 64× faster.
4. **Day 4:** the class search over Rust's O(L) bit planes (part one).
5. **Day 8:** binary search over an integer square root (Rust and Ruby have an exact one; Go does
   not, Rattle's library may not).
6. **Day 7:** the lazy scheme's advantage was measured only in Ruby, on an adversarial chain; on
   our input every scheme is fast.
7. **Day 9:** Go's rewrite changes the representation, not the complexity.
8. **Day 12:** the narrow model refuses layouts that Rust and Ruby would solve, though both also
   rely on doors in the middle of each side.
9. **Day 5's contract:** one rule for multi-digit `[A->B]`, leading zeros, `[/0]` and overflow.

## Contract differences that remain

The algorithms agree; these edges of the contract still differ between the ports (found while
porting, 2026-12-19):

- **Which error kind:** for ambiguous day 6 anchors, a non-integer day 7 result, and contradictory
  or non-unique day 9 boards, Go and Ruby report "no answer" where Rattle reports "unsupported" or
  "malformed".
- **Empty input:** day 3 gives 0 in Ruby and "no answer" in Go, Rust and Rattle; days 9 and 12 raise
  in Ruby where the others give "no answer"; day 6 is malformed in Rattle and "no answer" in Go.
- **Number range:** Rattle's day 5 works in `u64`, the others in signed 64 bits; Go's day 8 accepts
  upper-case seeds, Rattle's only lower-case.
- **Parsers:** Rust's day 9 still panics on a ragged or unknown board; Spinel's binaries raise their
  own `RangeError` on overflow instead of `Unsupported`.
