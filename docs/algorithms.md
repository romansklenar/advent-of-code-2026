# One reference algorithm per day

Every port implements the same algorithm for each day in its `part_one`/`part_two`, so the
"same algorithm" table in [`benchmarks.md`](benchmarks.md) compares languages, not solutions. Each
port's fastest solution, where it is faster than the reference, stays beside it as a best variant
for the "best per language" table (Rust `best::`, Go `best.go`, Swift `DayNNBest.swift`, Kotlin `DayNNBest.kt`, Python `dayNN_best.py`,
Elixir `dayNN/best.ex`, Elm `DayNN/Best.elm`, Ruby `*_best`; Rattle has none).
Adopted on 2026-12-19.

**How a reference was chosen, in order:**

1. **Portable:** idiomatic in Rust, Go, Swift, Kotlin, Python, Ruby (also Spinel's static subset) and Rattle's Rust
   dialect, with common data structures only (`Vec`, the default hash map and set, sort, a queue,
   a binary heap). No language-specific tricks: no FxHash, `math/big`, SIMD or wide-word bit
   tricks, no packed-integer keys (one exception, day 10 part two, where the state of all robots is packed by plain
   arithmetic).
2. **Best complexity** among the ports' solutions: a slow algorithm mostly measures itself.
3. **Readable and simple** (readability comes slightly before speed in this repo).
4. **The same work and contract:** the same parsing and validation, and no reliance on a property
   of only our input unless every port shares it.

## The references

| Day | Part | Reference | Why |
|---|---|---|---|
| 1 | 1+2 | Default map, then one pass keeping the top 3 by `(count, id)`; of equally common IDs the smaller ranks first in both parts | O(n + k) with a hash map, O(n log k) with a tree; no assumption about the ID range |
| 2 | 1 | Sum of per-letter distances | Every port already did it (Ruby in an equivalent form that counts laps) |
| 2 | 2 | Closed form over the colour counts | Every port already did it |
| 3 | 1 | A tree lookup by cell + sorted tree columns per row, pairs within a row | Portable; per-row bit masks are faster but need wide words. Go keeps all trees in one sorted list and finds where to start in a row through a prefix count |
| 3 | 2 | The same lookup, a pruned search over the square's other corners | Masks with popcount are about 3× faster in Rust but need bignums in Ruby |
| 4 | 1+2 | Try p = 1, 2, …, check each residue class against its first legible colour | Simplest; parsing is the larger share in Swift and Kotlin, but under a fifth in Ruby and Python |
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
- **Dense arrays only where the puzzle bounds the domain** (day 5's 10 000 values). Elixir has no ordinary mutable array;
  its reference keeps a set there too. Elm's `Array` is a tree that is never changed in place.
- **Elm has no hash map.** `Dict` and `Set`, its only map and set, are balanced trees that compare their keys, in O(log n)
  and through one generic function. So its rows measure this choice of the language too, most of all on days 9, 10 and 12.
- **Checked 64-bit integers in Rust, Go, Swift, Kotlin and Rattle**, overflow an error ("unsupported"); day 7's
  fractions are checked `i64` pairs there. Ruby keeps its exact integers and `Rational`, so on
  inputs beyond 64 bits it answers where the others refuse (Spinel's binaries stop with a
  `RangeError`). Python does the same with its `int` and `Fraction`, Elixir with its integers and
  fractions of its own. Elm's `Int` is a JavaScript number, exact only up to 2⁵³ − 1: larger numbers in the input are
  malformed, larger results unsupported, and day 7's fractions are pairs within that range. The real inputs fit.
- **One error contract** (no answer / malformed / unsupported), which Ruby expresses as `nil`, `ArgumentError` and its
  subclass `Unsupported`, and where Rust has a single `None` for all three; and one empty-input rule: an empty
  sum is 0; too few IDs (day 1) or a wanted light or location that is missing (days 6 and 7) is "no
  answer"; a missing field or room (day 8's seed, day 12's room `T`) is malformed.
- **Day 5's rules:** a multi-digit `[A->B]` replaces left to right without overlaps; `[/0]` and an
  unknown token are malformed.

**One reference takes a shortcut:** on day 12 Elixir counts crossing a block and the step into the next one as one move, so
its queue holds only the doors to enter by. The other ports queue the facing door as a move of its own (checked in
their code, 2026-12-28). It halved Elixir's time (231 → 120 ms, provisional), so in that row a part of the difference
is the algorithm, not the language. Kept on purpose (user decision, 2026-12-28).

## Contract differences that remain

The algorithms agree; these edges of the contract still differ between the ports:

- **Which error kind:** for ambiguous day 6 anchors, a non-integer day 7 result, and contradictory
  or non-unique day 9 boards, Go and Ruby report "no answer" where Rattle reports "unsupported" or
  "malformed". Swift, Kotlin, Python, Elixir and Elm side with Go and Ruby. Contradictory lines on day 7 are "no answer" (nil) in Ruby
  and malformed in Go, Swift, Kotlin, Python, Elixir and Elm.
- **Empty input:** day 3 gives 0 in Ruby and "no answer" elsewhere; day 6 is malformed in Rattle and
  "no answer" elsewhere; day 9 gives 0 in part one and "no answer" in part two in Go, Rattle,
  Swift, Kotlin, Python, Elixir and Elm, but raises in Ruby and panics in Rust; day 12 raises in Ruby, is malformed in Go and "no
  answer" elsewhere.
- **Number range:** day 5 works in `u64` in Rust and Rattle, in signed 64 bits in Go, Swift and Kotlin. A
  larger number on a button is malformed in Swift and Kotlin, unsupported in Go, Rust and Rattle, and exact in
  Ruby; Swift and Kotlin also limit both sides of `[A->B]`. Go counts the leading zeros and all 19 digits of a number to
  append against its limit, where Swift and Kotlin only do so for the value. On day 11 Go and Rust refuse the two values at each
  end of the 64-bit range as malformed; Swift, Kotlin and Rattle read them, but in Rattle a condition `acc > Y` with the
  largest one is unsupported. In part two Kotlin refuses a program whose starts within reach do not fit 64 bits
  (twice the sum of all constants), also where Go and Swift still answer. Python has no range at all, as Ruby. Two of its
  days have a limit instead, both "unsupported": a replacement on day 5 that lengthens a number past 10 000 digits, and a
  location on day 7 that comes to depend on more than 100 others. Elixir has no range either, but two limits on time or
  memory, also "unsupported": a value of more than 1 000 digits in part one of day 5, and on day 8 a password whose length
  times the square of the digits of its start is beyond 2²⁸.
  Elm has the smallest range (2⁵³ − 1, see above). Its part two of day 11 refuses like Kotlin's, and in rare cases also
  where a sum on the way leaves the range (some 2⁵¹ locations that lead to one value).
- **Limits of Elm** on time, all "unsupported", each measured with made-up inputs of about 100 kB: 200 million pairs of
  trees on day 3, five million presses in either part of day 5, 50 free locations in one definition or line on day 7,
  2²⁰ steps on day 9, 2¹⁹ states with the tables on day 10, and on day 12 200 000 cells (one diagram of every room, once
  per level). The real inputs stay below all of them.
- **Day 4:** whitespace inside a line separates barcodes in Rust and Ruby, and is malformed in Go,
  Rattle, Swift, Kotlin, Python, Elixir and Elm.
- **Day 8:** a password that ends beyond position 2⁶⁰ (in Go also an empty one) is unsupported except in Ruby, Python
  and Elixir; in Elm already one beyond 2⁵³ − 1.
- **Day 8 seeds:** Go, Swift, Kotlin, Python, Elixir and Elm accept upper case, Ruby any word characters, Rust and Rattle only
  lower case. Go also reads a line without a blank after the colon (`Seed:abc`), which Elixir refuses.
- **Day 9:** in part two Swift and Kotlin refuse a board without a search when a chessboard check rules a loop out
  ("no answer"), and stop at 2²⁰ guesses (unsupported). Go has no such
  check and stops once its guesses have copied 2²⁵ cells (unsupported). Rust, Ruby and
  Rattle have no limit: an unfavourable board may not finish (an empty 9 × 9 one was stopped after 20 s), and a large empty
  one overflows Ruby's stack; see their `docs/day09.md`. Go accepts spaces around rows, Swift, Kotlin, Python,
  Elixir and Elm do not. Elixir and Elm have the chessboard check too and stop after 500 000 and 2²⁰ steps, one for each
  trace looked at.
  Python has the chessboard check only for a board with an undecided side, and stops after 2²¹ steps: decisions taken
  back and traces passed again.
- **Day 10:** Ruby refuses ragged regions, the others pad them with walls. Joint states beyond 64
  bits are unsupported except in Ruby, Python and Elixir; Swift also stops at 2²⁴ states, Kotlin at 2²² for the
  whole input, Rattle at 50 million, Python at 2²¹ including its tables. Kotlin, Python, Elixir and Elm ignore blanks at the
  end of a line, Go only at the end of the input, Swift never. Elixir stops at 2²³ units for the whole input: a queued
  position counts once per table that its estimate reads.
- **Day 5 part one:** these refuse to collect more than a million values: Kotlin and Elixir (all of them
  together), Python (after one press).
- **Day 6 IDs:** Swift, Kotlin, Python, Elixir and Elm accept a sign (`+7`), Go and Rust do not.
- **Day 6 anchors:** Swift refuses anchors whose coordinates overflow, Kotlin and Elm do not check. The anchors are constants
  of the puzzle, so no input can show the difference, only a test with other anchors.
- **Day 12 overflow:** Rust and Rattle count in `u64`, Go, Swift and Kotlin in signed 64 bits, Ruby, Python and
  Elixir exactly, Elm up to 2⁵³ − 1. Kotlin and Elm
  refuse only an answer beyond the range, the others also a detour on the way.
- **White space:** Swift, Kotlin, Python, Elixir and Elm treat every character up to the space as a separator (also NUL), and no other blank
  (U+00A0 is malformed); in Go it is the other way round. Day 2 has one rule everywhere: only a space, tab, line feed,
  carriage return and form feed are skipped.
- **Parsers:** Rust's day 9 still panics on an empty or ragged board and on an unknown tile.
- **Best variants** keep their own, older contracts (documented per day); they are not part of the
  same-algorithm comparison. So Rust's best gives 0 for an empty input on day 3 and in part two of day 4, where its
  reference has no answer.
