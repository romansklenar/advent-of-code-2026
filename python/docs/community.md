# Our Python solutions compared with community solutions

On 2026-12-28 we compared our Python port with six public Python repositories for AoC 2026 found on GitHub. We only
read their twelve day files and two READMEs, pinned to one commit each, and never ran any of it. So statements about
other people's code come from reading, not from seeing it fail. Helper modules were not read. Guesses are marked.

| Repository (pinned) | Style | Lines¹ | Beyond the standard library | Licence |
|---|---|---|---|---|
| [salt-die/Advent-of-Code][salt] | short, by libraries | 510 | networkx, numpy, mind_the_gaps, aoc_lube | Unlicense |
| [hughcoleman/advent-of-code][hugh] | short, with assertions and comments | 530 | networkx, z3 | none found |
| [wimglenn/advent-of-code-wim][wim] | short scripts, complex numbers | 720 | aocd, the author's own helpers | WTFPL |
| [stiksy/advent-of-code-2026][stiksy] | plain, checks its input, benchmarked | 1,055 | none | none found |
| [Fadi88/AoC][fadi] | "fast, idiomatic" (its README) | 1,309² | none | Unlicense text |
| [gereleth/aoc_python][gereleth] | readable, tests beside the code | 1,451³ | networkx (day 12), own helper | MIT |

¹ The files of the twelve days. Ours: 2,031 lines, with the naive and the best versions.
² Each day repeats the same timer of some 25 lines. ³ With tests and examples in the source.

All six have code for all 12 days; we cannot say that every answer is right. GitHub's code search lists over thirty more
Python repositories with a day 12. Of those we read only IsaacG/Advent-of-Code, left out as its ideas are the same.
norvig/pytudes was skipped, as its notebook probably contains answers. Reddit was not reachable.

## Summary

- **No algorithm there beats ours in general,** and no stated time beats ours on a part over 10 ms (see Speed).
- **What they do better:**
  - *Length:* salt-die and hughcoleman need about a quarter of our lines, thanks to packages, fewer checks, no second
    version, and one expression where we have a function.
  - *Generality:* gereleth and stiksy keep every opening of a room (day 12), where we refuse some side entrances. Fadi88
    shares out several shelters among several robots in part one of day 10, where we refuse two robots in a compartment.
- **What we do better:**
  - *Errors:* ours reports each bad input as one of three kinds. stiksy checks a lot, with one kind of error;
    hughcoleman asserts what the solution relies on; the others mostly crash, misread or go on.
  - *Exact numbers:* salt-die, wimglenn and gereleth solve day 7 in floats, salt-die also days 6 and 8.
  - *Uniqueness:* nobody looks for a second circuit on day 9; salt-die and Fadi88 miss an undetermined X on day 7.
  - *Algorithms:* pairs of robots (day 10), counts instead of ranges (day 11), whole boards as integers (day 9).

## Per day

| Day | Main approach there | Difference |
|---|---|---|
| 1 | `Counter.most_common`, first and last three; stiksy sorts | theirs: equal counts by order of input; ours: by ID |
| 2 | closed form (hughcoleman, salt-die, Fadi88), greedy, sorted program | theirs: a shorter closed form, now adopted |
| 3 | all pairs of trees and a set; stiksy every side from each tree | ours: only sides that can fit |
| 4 | one instruction at a time, as ours; stiksy left to right | theirs: gereleth starts at the number of colours |
| 5 | levels as sets, buttons as functions; Fadi88 decides at each press | theirs: some assume single digits |
| 6 | distances from two corners, as our naive version; rows; diagonals | ours: checks all wires |
| 7 | elimination in floats or fractions, z3 (hughcoleman) | theirs: stiksy eliminates X last |
| 8 | back through the copies; step by root, or by search (stiksy) | none in the idea; ours: search |
| 9 | deduction and a rule against early loops; Fadi88 also guesses | ours: finds a second circuit |
| 10 | A\* with the farthest single robot | ours: pairs, a stronger estimate |
| 11 | backwards with ranges, all six | ours: the same as naive, forwards as reference |
| 12 | distances between doors, level by level, Dijkstra | theirs: two keep all openings |

What a public solution assumes and ours handles, or refuses with an error:

- **Day 1:** wimglenn needs six distinct IDs; hughcoleman, salt-die and Fadi88 silently multiply fewer than three.
- **Day 5:** hughcoleman and salt-die press *exactly* three times, right only if some button leaves 0 alone. Numbers of
  several digits: hughcoleman refuses them, salt-die reads one digit, gereleth and wimglenn append them wrongly.
- **Day 6:** gereleth uses two of the three anchors. salt-die solves for the turn in floats and cuts off the decimals,
  so a tiny error could cost 1. Fadi88 inverts a matrix, which fails for anchors on one line.
- **Day 7:** gereleth cuts off the decimals of a float. Fadi88's part two is exact until the output, which keeps six
  significant digits, and it skips contradictions. Its part one recurses, in complex floats.
- **Day 8:** salt-die takes a float root without correction: fine at this size as far as we see, but not at every
  size. stiksy's search stops at step 2³². wimglenn goes back exactly two copies, for the whole password at once.
- **Day 9:** when deduction is not enough, salt-die and gereleth add up what they have, without an error; hughcoleman
  and stiksy stop with one; wimglenn's outer loop seems to have no way out. Fadi88 guesses and takes the first circuit.
- **Day 10:** gereleth expects full columns of crystals between compartments, and robot and shelter in fixed corners.
  salt-die and wimglenn pair robots and shelters by their order. Only stiksy, like us, checks that robots cannot meet;
  in part two of Fadi88 two robots in one compartment could pass through each other or merge.
- **Day 11:** salt-die runs the input with `exec`, gereleth with `eval`, whatever code it holds.
- **Day 12:** salt-die has the room size of its input built in. wimglenn picks the way through every level by the
  lengths of the mundane rooms, which differ from those of the level. salt-die, wimglenn and Fadi88 ignore entrances
  off the middle inside a room; hughcoleman asserts that there are none, and so also refuses harmless dead ends.

## Speed

We saw stated times for only two of the six. Machines, Python versions and what is timed differ, so this shows orders
of magnitude only. Fadi88's README gives medians of 5 runs of a new process on an Apple M5 with Python 3.15.2; its timer
leaves out the parsing, except on days 7 to 9. Ours are first calls with parsing on an M4 Pro, provisional. The table
has the parts over 10 ms on either side; on some shorter ones (days 1, 4, 6, 8) Fadi88's stated times are lower.

| Part | Fadi88 (stated) | Ours, first call |
|---|---|---|
| Day 3 part two | 102 ms | 14.3 ms |
| Day 7 part two | 15.9 ms | 3.5 ms |
| Day 9 part one / two | 125 / 215 ms | 1.3 / 4.6 ms (best) |
| Day 10 part two | 848 ms | 137–156 ms (best) |
| Day 11 part two | 138 ms | 1.4–1.8 ms |
| Day 12 | 681 ms | 50–52 ms (best) |

stiksy's README states 1.09 s for all 23 parts (M4 Max, CPython 3.13.15), about half of it for day 10 part two.

## Ideas, ranked

Except for the first, none was tried here; gains are guesses. Rule: only what is simpler, or on a part over 10 ms at least twice as fast.

1. **Day 2, part two as one maximum** (hughcoleman, Fadi88) – **adopted.** The steps back are the largest
   `-index % 6` over the colours present: our closed form without the second string of colours in reverse order. It takes
   the same time.
2. **Day 7, the wanted location last** (stiksy) – **not adopted.** If it is always eliminated last,
   its row holds the answer, and earlier rows need no update. Gain: probably shorter than our Gauss-Jordan, perhaps
   faster; rows could also fill up more. Our naive version is clear enough, and as the reference it would leave the shared
   algorithm.
3. **Day 4, start at the number of legible colours** (gereleth) – **reject.** Right, as no shorter list can work, but it
   saves at most five lengths per barcode, on parts under 10 ms.
4. **Day 11, one form for every instruction** (hughcoleman) – **reject.** Sign, number and an interval, infinite where
   there is no condition: no `match` in the naive version, but infinity is a float, which our conventions exclude.
5. **Day 12, a local check for side entrances** (hughcoleman) – **reject.** One condition instead of our walk from each
   side door, but it refuses dead ends, which our contract allows.
6. **Day 12, every opening** (gereleth, stiksy) – **reject.** More general, but the openings can multiply with each
   level, and the shared algorithm relies on four doors.
7. **Day 3, pairs of trees as the naive version** – **reject.** Shorter, but the reference shares the idea.
8. **Day 5, one search for both parts** (Fadi88, stiksy) – **reject.** We measured levels as sets at 1.3× slower.
9. **Day 6, the middle without a layout** (hughcoleman, stiksy, Fadi88) – **reject.** The wires would not be checked.
10. **Day 8, the step from `isqrt`** (hughcoleman, Fadi88, wimglenn) – **already rejected** in `day08.md`: 6.8× faster,
    but only microseconds, and not the shared algorithm. The naive part two uses it.
11. **Packages** (networkx, numpy, z3) – **reject.** This port uses the standard library only.

## What we learnt

- Six authors came to similar algorithms. The differences are mostly in what they assume about the input.
- We use the same tools (`Counter`, sets, slices, `match`); our extra lines are mostly checks and second versions.
- The largest gaps to stated times are on days 9, 11 and 12. On day 11 counts instead of ranges explain it.

[salt]: https://github.com/salt-die/Advent-of-Code/tree/aef5fe9ad7e5194c9aec1dc4e6921dcd5c80abc4/2026
[hugh]: https://github.com/hughcoleman/advent-of-code/tree/8f06c43225b6313453276c9c4073e2298d24e60b/2026
[wim]: https://github.com/wimglenn/advent-of-code-wim/tree/4caa2642cf5db3e94b1b2f8418c921725541a72e/aoc_wim/aoc2026
[stiksy]: https://github.com/stiksy/advent-of-code-2026/tree/8f0f738743acb4818c354c462d7089fb21d8672b/python
[fadi]: https://github.com/Fadi88/AoC/tree/54612d5f032f749f9ae273d2ce0f0aa5cf20edda/2026
[gereleth]: https://github.com/gereleth/aoc_python/tree/5117e7911790f9d1eaa934f6ffb9ea193628cf75/src/year2026
