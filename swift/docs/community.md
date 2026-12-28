# Our Swift solutions compared with community solutions

On 2026-12-28 we compared our Swift port with six public Swift repositories for AoC 2026 found on
GitHub. We only read their code, pinned to one commit each, and never built or ran it: it is untrusted
code, and it would have run on our private inputs. Statements about other people's code come from
reading it. The only timings here are of our own code and of our own prototypes of three ideas.

| Repository (pinned) | Lines¹ | Tests for 2026 | Libraries | Licence |
|---|---|---|---|---|
| [tevelee/AdventOfCode](https://github.com/tevelee/AdventOfCode/tree/5bbe1399462fcec54c13673dae9d048324bceede/Events/2026) | 823 | Swift Testing, mostly examples | Algorithms, Collections, RegexBuilder, BigInt, the author's own graph package | none found |
| [sivykh/aoc-2026](https://github.com/sivykh/aoc-2026/tree/0d9008b229541587d3fa1bdafcbf0176bb9b9e6f) | 1,227 | XCTest, examples | Algorithms, Collections, Foundation | Apache-2.0 |
| [mpalmer685/SwiftAdventOfCode](https://github.com/mpalmer685/SwiftAdventOfCode/tree/6d6044f77a102401d6d1f9ae97bff1fd9a366d32/Sources/AdventOfCode2026) | 1,587 | examples inside each day | own kit, swift-parsing, Algorithms, Collections, Regex | none found |
| [rbruinier/AdventOfCode](https://github.com/rbruinier/AdventOfCode/tree/0ce5d24aecd007ef781a92e270ad727dc2dd88c4/Sources/Solutions/2026) | 1,739 | none (only for its tools) | own tools, Collections, Foundation | Unlicense |
| [peterkovacs/advent-of-code-2026](https://github.com/peterkovacs/advent-of-code-2026/tree/9231ef0e263810f468e1b40de46deee4c4c300b3) | 1,801 | none (only for its grid) | swift-parsing, ArgumentParser, Algorithms, Collections | none found |
| [kjn-void/advent-of-code-2026](https://github.com/kjn-void/advent-of-code-2026/tree/180345678a1ca0a2013c6b3d4d59aa1ee97ee706) | 3,573² | every day, seeded random checks against CPU references | Metal | MIT |

¹ The twelve day files, without shared helpers. Ours: 2,533 lines, of which the naive versions are a part.
² Without the Metal shaders, which hold the algorithms. We read those for day 10 only in part, and for
the other days only the descriptions in the Swift files.

All six have code for all 12 days; as we did not run it, we cannot say that every answer is right. By the
size of the files at least eight more repositories do too; we did not read them. Not found in
one search each: a 2026 thread on the Swift forums and Swift posts in the Reddit threads of 2026. Not
readable: [gereon/AoC2026](https://codeberg.org/gereon/AoC2026), whose site answered with a bot check.

## Summary

- **No algorithm there beats ours in general.** The main ideas are the same: the canonical side of a square
  (day 3), exact elimination (day 7), path ends that must not meet (day 9), A\* with distances to the
  shelters (day 10), four doors per block (day 12).
- **What they do better:**
  - *Length:* tevelee needs a third of our lines. Part of that is hidden in a graph package and helpers,
    part is real: no second version, and queries such as `max(count: 3)` instead of loops.
  - *Parsing that reads like the grammar:* RegexBuilder (tevelee) and swift-parsing (mpalmer685, peterkovacs).
  - *Ready containers:* `Heap` and `Deque` from Collections save the 30 or so lines of our day 12 heap.
  - *Generality:* kjn-void solves day 10 part one with several robots in one compartment. We refuse it.
  - *Exact numbers without a limit:* tevelee's day 7 uses `BigInt`, where ours reports `unsupported`.
- **What we do better:**
  - *Errors:* four repositories trap or give a wrong value on unexpected input. tevelee validates the format
    of most days, but its plain arithmetic can still trap. kjn-void validates as strictly as we do.
  - *Checked overflow* wherever values from the input can grow; elsewhere only kjn-void checks it in
    several days, and tevelee in one step of day 5.
  - *Ties and uniqueness:* five of six take day 1 ties in the Dictionary's order, which changes from run
    to run (kjn-void refuses a tie). On day 9 only our version can both search and prove the loop unique.
  - *Tests:* only kjn-void also compares with an independent version on random inputs.

## Per day

| Day | Notable differences |
|---|---|
| 1 | The same count in a Dictionary everywhere, then a full sort (four), `max(count:)` (tevelee) or a GPU histogram with an ID limit (kjn-void). |
| 2 | Nobody has our closed form; all go group by group or move by move. tevelee, rbruinier and sivykh skip unknown letters silently, mpalmer685 traps. |
| 3 | tevelee and sivykh test pairs of trees, peterkovacs and rbruinier every square. peterkovacs takes the sizes from the width only and traps on some maps that are not square. Ours looks at the fewest candidates on the CPU. |
| 4 | tevelee has our check by residue class. mpalmer685 never tries one instruction in part two. sivykh counts the line break as a colour there, so its shortest list can come out too long. |
| 5 | Operands of several digits are appended or replaced wrongly in sivykh and peterkovacs (append), and not read in full by rbruinier; mpalmer685 stops on them. sivykh presses *exactly* three times, right only if some button leaves 0 alone. rbruinier applies part two's display limit to part one. |
| 6 | tevelee and kjn-void need no layout: distances from the corners give the middle and the coordinates (our naive version is close to this). peterkovacs hard-codes the side, rbruinier one corner and one rotation. sivykh traps if a wanted light is on the border. Ours checks every wire of the grid; kjn-void checks the corners, the number of wires per light and that there is one middle. |
| 7 | Exact: tevelee, peterkovacs, mpalmer685. sivykh uses `Double` and truncates. Midpoints are halved in integers in part one of three. A midpoint of one place with itself loses a coefficient in peterkovacs and mpalmer685 and traps in sivykh. |
| 8 | Four use a `Double` square root: fine at this size, not for all of `Int`. Ours and kjn-void use a binary search on integers. peterkovacs has the seed in the code and walks through all the steps. |
| 9 | tevelee, sivykh and kjn-void only deduce: where nothing is forced, two report it and sivykh returns a partial sum. The other three search and stop at the first loop. Ours searches and looks for a second one. |
| 10 | Five use A\* with single robots as the estimate, a weaker bound than our pairs. rbruinier and mpalmer685 assume one shelter per compartment for it. kjn-void uses all pairs and keeps only one layer of states. |
| 11 | tevelee walks backwards with the standard `RangeSet`; mpalmer685 and rbruinier do so with own ranges. peterkovacs, sivykh and kjn-void go forwards like us; the first two within a fixed window. |
| 12 | Four doors per block everywhere. Only ours, kjn-void and peterkovacs (by a trap) check that no other opening matters. tevelee makes two facing doors one node and counts cells, not steps: 71 lines. peterkovacs repeats the code of a level nine times. |

## Ideas worth adopting

1. **Adopted: day 11, `partTwoNaive` walks backwards with `RangeSet`** (from tevelee). The set
   of starts that still reach the item is moved back line by line; it is in the standard library, so no
   dependency. The naive version before it, a run from every possible start, refused the real input. This one
   takes 88 ms there against 0.2 ms and gives the answer an independent check; the run from every start
   stays in the tests. Not for the reference: the set breaks into very many ranges.
2. **Not adopted: day 2, the naive part two over six counts** (from peterkovacs). Still one move at a time
   to the furthest remaining colour, but decreasing a count instead of removing from an array. Linear, so
   the limit of 10,000 instructions and its error go away. But the present version follows the puzzle text word by word, which is what
   an oracle is for.

Timings: Swift 6.4, `-O`, medians of 5 (the 13 s below is one call), parsing included, load average
about 6–7, so **provisional**.

## Ideas rejected

- **Day 10, pair tables for all pairs** (kjn-void): in our prototype, without the limit of 4,096 on a pair,
  A\* stored about 50 times fewer states on the real input, but took 40 ms instead of 24–26 ms, and best
  42 ms instead of 11 ms, as the big tables cost more than they save. Worth another look only if memory, not
  time, is the problem: it could help regions that reach the state limit.
- **Day 12, facing doors as one node** (tevelee): fewer nodes, and correct in our prototype for zero to eight
  expansions, but 24 ms against 18 ms for our reference. It built nested arrays of edges; we did not tune it.
- **Day 10, one layer of states under a rising limit** (kjn-void): the least memory, but with our pair limit
  it repeats so much work that one call took 13 s. With all pairs it took 41 ms, no better than A\* with them.
- **Day 10, assigning robots to shelters** (kjn-void): more general, but every port refuses shared compartments.
- **Day 9, deduction without a search** (tevelee, sivykh): shorter, but gives up on boards that have an answer.
  Nobody has a remedy for our slow empty 9 × 9 board. A chessboard count (a loop has as many black as white
  tiles) would refuse it at once; that is our own idea, not taken from these repositories.
- **Day 6, no layout** (tevelee, kjn-void): much shorter, but the wires would no longer be checked.
- **Day 4, starting at the number of distinct colours** (sivykh): a correct bound if counted well, but parsing
  dominates that day.
- **Collections, Algorithms, swift-parsing, a graph package:** shorter code, but this port uses only the
  standard library. **Regex:** clearer for days 5, 7 and 11, but parsing is already our weak spot in speed; not measured.
- **Metal** (kjn-void): impressive, but only on Apple's GPUs, so not comparable with the other ports.
