# One reference algorithm per day

Every port implements the same algorithm for each day in its `part_one`/`part_two`, so the
"same algorithm" table in [`benchmarks.md`](benchmarks.md) compares languages, not solutions. Each
port's fastest solution, where it is faster than the reference, stays beside it as a best variant
for the "best per language" table (Rust `best::`, Go `best.go`, Swift `DayNNBest.swift`, Ruby `*_best`; Rattle has none).
Adopted on 2026-12-19.

**How a reference was chosen, in order:**

1. **Portable:** idiomatic in Rust, Go, Swift, Ruby (also Spinel's static subset) and Rattle's Rust
   dialect, with common data structures only (`Vec`, the default hash map and set, sort, a queue,
   a binary heap). No language-specific tricks: no FxHash, `math/big`, SIMD or wide-word bit
   tricks, no packed-integer keys.
2. **Best complexity** among the ports' solutions: a slow algorithm mostly measures itself.
3. **Readable and simple** (readability comes slightly before speed in this repo).
4. **The same work and contract:** the same parsing and validation, and no reliance on a property
   of only our input unless every port shares it.

## The references

| Day | Part | Reference | Why |
|---|---|---|---|
| 1 | 1+2 | Default map, then one pass keeping the top 3 by `(count, id)` | O(n + k), no assumption about the ID range |
| 2 | 1 | Sum of per-letter distances | Every port already did it (Ruby in an equivalent form that counts laps) |
| 2 | 2 | Closed form over the colour counts | Every port already did it |
| 3 | 1 | A tree lookup by cell + sorted tree columns per row, pairs within a row | Portable; per-row bit masks are faster but need wide words |
| 3 | 2 | The same lookup, a pruned search over the square's other corners | Masks with popcount are about 3× faster in Rust but need bignums in Ruby |
| 4 | 1+2 | Try p = 1, 2, …, check each residue class against its first legible colour | Simplest; parsing dominates everywhere |
| 5 | 1 | Three levels with the default set, one shared `press` | Simple and exact |
| 5 | 2 | BFS over 0..=9999 with a `bool` array | The puzzle bounds the domain, so the array is not a trick |
| 6 | 1 | Row-by-row layout of the grid (Rattle: two searches from corners) + a full grid check, then the middle cell | Parsing is O(V + E) anyway; the same validation everywhere |
| 6 | 2 | The 8 turns and flips of that layout | The puzzle allows them; 8 cases fit `i64` |
| 7 | 1+2 | One sparse solver: ±1 pivots, lazy back-substitution, exact fractions | The only scheme measured linear on an adversarial chain |
| 8 | 1+2 | Per letter, the step found by integer binary search | No float, isqrt or 128-bit integers |
| 9 | 1+2 | Edge states with degree-2 propagation, the loop rules, a fallback search that counts up to two loops | Reads better than shape-mask tables, same complexity |
| 10 | 1 | Each robot's nearest shelter in its own compartment; robots sharing one: unsupported (both parts) | Best complexity, simplest, the same contract as part two |
| 10 | 2 | A* with LIFO buckets, heuristic = max(single robot, pair tables of size product ≤ 4096), default map, the joint state packed in one integer | The pair tables cut the expansions; the packed state is plain arithmetic in every language |
| 11 | 1 | Direct simulation in checked 64-bit integers | Every port already did it |
| 11 | 2 | Forward list of boundary deltas | Its cost does not depend on how many preimage intervals there are |
| 12 | 1 | Per block a 4×4 matrix between the middle doors (a cell is a level-0 block), Dijkstra, refusal of other shortcuts | Bounded and simple; every port relies on doors in the middle of each side |

## Decisions that cut across days

- **Parsing inside the timed call**, from the raw text, with the same validation in every port.
- **Each language's default hash map and set**, keys as plain values or tuples, and no result or
  amount of work that depends on iteration order.
- **Dense arrays only where the puzzle bounds the domain** (day 5's 10 000 values).
- **Checked 64-bit integers in Rust, Go, Swift and Rattle**, overflow an error ("unsupported"); day 7's
  fractions are checked `i64` pairs there. Ruby keeps its exact integers and `Rational`, so on
  inputs beyond 64 bits it answers where the others refuse (Spinel's binaries stop with a
  `RangeError`).
- **One error contract** (no answer / malformed / unsupported) and one empty-input rule: an empty
  sum is 0; too few IDs (day 1) or a wanted light or location that is missing (days 6 and 7) is "no
  answer"; a missing field or room (day 8's seed, day 12's room `T`) is malformed.
- **Day 5's rules:** a multi-digit `[A->B]` replaces left to right without overlaps; `[/0]` and an
  unknown token are malformed.

## Contract differences that remain

The algorithms agree; these edges of the contract still differ between the ports:

- **Which error kind:** for ambiguous day 6 anchors, a non-integer day 7 result, and contradictory
  or non-unique day 9 boards, Go and Ruby report "no answer" where Rattle reports "unsupported" or
  "malformed". Swift sides with Go and Ruby.
- **Empty input:** day 3 gives 0 in Ruby and "no answer" elsewhere; day 6 is malformed in Rattle and
  "no answer" elsewhere; day 9 gives 0 in part one and "no answer" in part two in Go, Rattle and
  Swift, but raises in Ruby and panics in Rust; day 12 raises in Ruby, is malformed in Go and "no
  answer" elsewhere.
- **Number range:** day 5 works in `u64` in Rust and Rattle, in signed 64 bits in Go and Swift. A
  larger number on a button is malformed in Swift, unsupported in Go, Rust and Rattle, and exact in
  Ruby; Swift also limits both sides of `[A->B]`. On day 11 Go and Rust refuse the two values at each
  end of the 64-bit range as malformed; Swift and Rattle read them.
- **Day 4:** whitespace inside a line separates barcodes in Rust and Ruby, and is malformed in Go,
  Rattle and Swift.
- **Day 8 seeds:** Go and Swift accept upper case, Ruby any word characters, Rust and Rattle only
  lower case.
- **Day 9 part two:** Swift refuses a board without a search when a chessboard check rules a loop out
  ("no answer"), and stops at 2²⁰ guesses (unsupported).
- **Day 10:** Ruby refuses ragged regions, the others pad them with walls. Joint states beyond 64
  bits are unsupported except in Ruby; Swift also stops at 2²⁴ states, Rattle at 50 million.
- **Parsers:** Rust's day 9 still panics on an empty or ragged board and on an unknown tile.
- **Best variants** keep their own, older contracts (documented per day); they are not part of the
  same-algorithm comparison.
