# Our Kotlin solutions compared with community solutions

On 2026-12-28 we compared our Kotlin port with six public Kotlin repositories for AoC 2026 found on GitHub. We only
read their code, pinned to one commit each, and never built or ran it. So everything about other people's code comes
from reading, and "wrong when …" means that we found the case in the code, not that we saw it fail. The only
timings are of our own code, from `dayNN.md` and from the two ideas we tried.

| Repository (pinned) | Lines¹ | Tests for 2026 | Beyond the common standard library | Licence |
|---|---|---|---|---|
| [colinodell/advent-kotlin](https://github.com/colinodell/advent-kotlin/tree/c12dfc8dd3043397e63f0a0cc96d69fc53eb3a6c/2026) | 590 | examples and answers | JVM collections, Z3 (day 7) | MIT |
| [Jadarma/advent-of-code-kotlin-solutions](https://github.com/Jadarma/advent-of-code-kotlin-solutions/tree/92afcbcdf4077cba46a13b45833934159b061095/solutions/aockt/y2026) | 1,134 | examples | the author's own framework, Z3 (day 7) | Unlicense |
| [elizarov/AdventOfCode2026](https://github.com/elizarov/AdventOfCode2026/tree/8f6ca0810067105dccfcb6c6f2b3a818c3fa684c) | 1,223² | none | JVM collections | none found |
| [dlew/advent-of-code](https://github.com/dlew/advent-of-code/tree/f35c7a8a53849dbd0d6fa19feb13692b77fb99d3/2026) | 1,291 | examples and answers | JVM collections, Guava (reading files) | MIT |
| [jakubgwozdz/advent-of-code-2026](https://github.com/jakubgwozdz/advent-of-code-2026/tree/500fb7dd5f458153467cde62688e392220adbff6) | 1,336³ | expected values in each `main` | a few JVM functions | none found |
| [michaelbull/advent-2026](https://github.com/michaelbull/advent-2026/tree/dbfca9b965f03d040531d656b16fa3468ced650a) | 2,347 | examples and answers, helpers | JVM collections, coroutines, the author's own iterator library | ISC |

¹ The files of the twelve days, without shared helpers. Ours: 2,280 lines, with the naive and the best versions.
² Each part is a file of its own, so much is there twice. Two more files with experiments (112 lines) are not counted.
³ With the examples, which are part of the source.

All six have code for all 12 days, and the puzzles are those of 2026. As we ran nothing, we cannot say that every
answer is right: jakubgwozdz notes no expected value for day 3 part one, day 10 part two and day 12, and elizarov
notes none at all. We chose these six for their variety. By file names about a hundred Kotlin repositories look
complete; we did not read the others, nor search Reddit or the Kotlin Slack.

## Summary

- **No algorithm there beats ours in general.** The main ideas are the same: one check per instruction (day 4), exact
  elimination (day 7), following copies back (day 8), A\* with distances to the shelters (day 10), four doors per
  block (day 12).
- **What they do better:**
  - *Length:* colinodell needs about a quarter of our lines. Part of it is hidden in helpers, a solver and missing
    checks, part is real: functions as values, `generateSequence`, one expression where we have a loop.
  - *One table per concept:* Jadarma and michaelbull keep the sides and print time of a trace in one enum (day 9).
  - *No special case:* michaelbull's instruction without a condition has one that always holds (day 11).
  - *Generality:* michaelbull's day 12 keeps every open doorway of a recursive room, where we refuse side entrances.
- **What we do better:**
  - *Errors:* ours reports each bad input as one of three kinds. michaelbull's strict patterns refuse most malformed
    input; the others skip, misread or crash on some of it.
  - *Overflow:* nobody checks `+` and `*` in general. Only michaelbull's fractions throw when they leave their range.
    Three multiply day 1's IDs as `Int`.
  - *Assumptions:* we check the grid (day 6), uniqueness (day 9) and side entrances (day 12), or refuse. Most of them
    rely on their input.
  - *Tests:* we found no second solution compared on random inputs in any of them.
- **Speed:** we saw nothing clearly faster for a part that takes over a millisecond here (day 10 part two, day 12, at
  times day 9 part two).

## Per day

| Day | Notable differences |
|---|---|
| 1 | The same count. Five sort all IDs, michaelbull keeps a small heap. Equal counts follow the order of the input or of the heap; ours has a fixed rule. |
| 2 | dlew has our closed form. jakubgwozdz shortens it to one that is wrong without an orange instruction. colinodell sorts the program and runs part one on it, the shortest explanation of part two. Unknown letters count silently in colinodell, jakubgwozdz and dlew. |
| 3 | elizarov and jakubgwozdz test every possible square, the others pairs of trees with a set or grid. dlew removes each finished tree from the set, so no square is found twice. Ours looks only at sides that can fit. |
| 4 | michaelbull, colinodell and jakubgwozdz check one instruction at a time like us; the first two in one short expression. The other three go from left to right, which was six times slower in our own trial of part two. |
| 5 | elizarov and Jadarma press *exactly* three times, right only if some button leaves 0 alone. elizarov, and colinodell in part two, collect displays as text with leading zeros, so a replacement that puts 0 in front can count a value twice. Several digits: jakubgwozdz reads only the first of a factor or divisor, dlew appends them wrongly, michaelbull and dlew refuse them in a replacement. Part two is recursive in elizarov and Jadarma, up to thousands of calls deep. |
| 6 | The middle without a layout: the light equally far from all corners (elizarov, Jadarma) or what is left after peeling off borders (michaelbull, colinodell, jakubgwozdz). Part two: elizarov takes the first point with the right distances to the three anchors, but several points can have them. jakubgwozdz uses two anchors only. colinodell gets the eight orientations from the ordered pairs of neighbouring corners. Nobody checks all wires. |
| 7 | colinodell and Jadarma hand part two to the Z3 solver; only colinodell also asks whether the answer is unique. michaelbull eliminates in a dense matrix of the locations connected with the target, and checks uniqueness, but not contradictions. jakubgwozdz stays in whole numbers and divides by the common divisor; a redundant line that cancels out completely would divide by zero. elizarov's fractions are `Int`s that can wrap around. dlew matches patterns of its input and says so. Four halve midpoints in integers in part one. |
| 8 | jakubgwozdz searches in integers like us. michaelbull takes a `Double` root and corrects it in integers, right at this size. Jadarma and dlew do not correct it: we see no error at this size, but nothing shows it is right for every `Long`. elizarov stores every step, some 14 million objects; colinodell walks through the steps again for every jump. |
| 9 | Jadarma and michaelbull only deduce and report a board that needs a guess. The other four search, three of them on copies of the board, and stop at the first circuit. elizarov looks for areas with a single solution first, but its last search needs the circuit to pass the top left corner. Ours takes guesses back and looks for a second circuit. |
| 10 | All estimate with single robots: the farthest one (four), the average (elizarov, weaker), or both in a search that must empty its queue (dlew). Our pairs are stronger. michaelbull has our queue of stacks and packed positions. Two shelters in a compartment give wrong distances in Jadarma and dlew; michaelbull refuses them, elizarov does in part two. Two robots in one compartment can pass through each other in part two in all but michaelbull. |
| 11 | Backwards with ranges, like our naive version: elizarov, Jadarma, jakubgwozdz, dlew (which crashes where the answer is 0 because no range is left). Forwards with counts, like our reference: michaelbull with the same bound as ours, colinodell with a fixed large range that huge constants could leave. |
| 12 | Four doors everywhere, except in michaelbull's recursive rooms; openings off the middle of a mundane room are ignored there too. No solution checks for side entrances; elizarov has a separate program that draws a smaller map to look. Jadarma visits each room once, first come first served, and dlew once by distance: both can be wrong where a way passes a room twice, Jadarma also where there are loops. jakubgwozdz lets improved doors wait again, like our best version. |

## Ideas we tried

Both for readability, measured in turns with the old code on an Apple M4 Pro (load average about 5, provisional).
Neither was adopted:

- **Day 11, a condition that always holds** (michaelbull) instead of `null` for a line without one. It removes three
  special cases of one line each, but part two takes 216 instead of 121 to 138 µs: every such line is then cut in two for
  nothing, work that the shared algorithm does not have.
- **Day 4, the check as one expression** (michaelbull): all legible colours of an instruction equal the first one, as a
  lazy sequence. Half as long, but about a quarter slower, and up to 18 s instead of 4 s on a barcode of 50 000 colours.

Not tried, as the gain looked small:

- **Day 9, one enum for the six shapes** (Jadarma, michaelbull) with tile, print time and sides: a shape would be described
  in one place instead of six constants and two `when`s, at the cost of a search among six entries per trace.
- **Day 5, a button is a function** (colinodell, jakubgwozdz): some twenty lines less, but a button could no longer be
  recognised or printed, and the parser would grow.
- **Day 12, a sorted list instead of the heap** (jakubgwozdz): about twenty lines less, but inserting is linear, and all
  ports use a binary heap there.

## Ideas rejected

- **Day 2, sort and run part one** (colinodell): short and right, but the closed form is the shared algorithm, and the
  naive version should follow the puzzle word by word.
- **Day 6, the middle without a layout** (five of six): shorter, but the wires would no longer be checked.
- **Day 7, whole numbers instead of fractions** (jakubgwozdz): would save the `Fraction` class, but the shared algorithm
  uses exact fractions, and limits on overflow would change. **Only the connected locations** (michaelbull): a
  contradiction elsewhere would go unnoticed. **Z3:** a native library for a few dozen lines of elimination.
- **Day 8, a corrected square root** (michaelbull): we measured our own variant, 3.5× faster, but it saves two microseconds.
- **Day 9, deduction only** (Jadarma, michaelbull): gives up on boards that have an answer.
- **Day 10, single robots or their average as the estimate:** weaker than our pairs. Without pairs our best version took
  36 ms instead of 15 ms.
- **Day 12, every doorway** (michaelbull): more general, but the number of doors can grow with every level, and all
  ports refuse such rooms. **Rooms in parallel** (michaelbull): needs coroutines, and our benchmarks use one thread.
- **`PriorityQueue`, `TreeMap`, `EnumSet`, `BitSet`:** convenient, but they exist on the JVM only.
- **Regular expressions** (michaelbull, Jadarma, colinodell, dlew): the grammar is easier to see, but this port reads
  without them; on day 1 splitting with one was 1.4× slower.
- **Destructuring by name** (michaelbull): clear, but that project switches it on with a compiler flag.
