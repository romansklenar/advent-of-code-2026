# Day 9: Peaceful Parlor (Ruby)

Solution: [`lib/advent_of_code/day09.rb`](../lib/advent_of_code/day09.rb) ·
tests: [`test/day09_test.rb`](../test/day09_test.rb) · benchmark: [`bench/day09.rb`](../bench/day09.rb) ·
Rust version: [`rust/docs/day09.md`](../../rust/docs/day09.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A grid of tiles: an obstruction `#`, a damaged tile `.` and traces `|`, `-`, `F`, `7`, `L`, `J`.
Each trace leads to exactly two of its four neighbours. Traces must connect: when a tile leads
right, its right neighbour leads left. Nothing leads into an obstruction or out of the grid.
Every damaged tile is in fact also a trace, we just do not know which one.

- **Part 1:** deduce the shape of as many damaged tiles as possible (only from what follows
  from the neighbours) and add up the "print time" of all known traces. The print time is the
  cost of the shape (`|` 2, `-` 3, `F` 5, `7` 7, `L` 11, `J` 13) times the positional weight
  `1 + row + 1000 · column` (counted from zero).
- **Part 2:** repair *all* tiles so that the traces form a single closed loop through all free
  tiles (a Hamiltonian cycle in a grid with prescribed pieces), and add up the print time of
  the whole board.

Examples: three boards in `data/examples/09.txt`, `09-2.txt` and `09-3.txt` (290,521 / 50,104 /
1,853,455 and 662,985 / 50,104 / 2,663,193). The real input has 140 × 140 tiles:
584 obstructions, 5,784 known traces and 13,232 damaged tiles.

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
the edge-state design below. One change: **the fallback counts up to two solutions.** When
deduction runs out, `Circuit#repairs` tries the first open link both ways (linked on a copy, cut
here) and stops at the second complete board; part two answers only when there is exactly one
loop, else nil (before, the first loop found was the answer). A board without free tiles has no
loop either: nil in part two (was 0), as in the Go port. Part two's naive version counts the
same way. On our input deduction settles almost everything, so proving uniqueness costs nothing
measurable.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 7.4 → 7.3 ms, part 2 8.5 → 8.6 ms.

## Best variant

None: the best is the reference (`part_one` / `part_two`). The shared reference is this port's
edge-state design; only the fallback now counts up to two solutions, which costs nothing measurable
(the timings above).

## The Ruby solution

*This section still describes the design; the fallback now counts solutions (see the section above).*

### Key idea: we decide links, not shapes

The shape of a tile is exactly the set of its two links, and each of the six shapes is one of
the six pairs of the four directions. So it is enough to decide "leads / does not lead" for
every link between two adjacent free tiles. For every free tile a single rule then applies:

- if it already has 2 links, the remaining open links do not lead (`cut`);
- if links and open links together are exactly 2, all open links lead (`link`);
- more than 2 links or fewer than 2 possible ones means a contradiction (`Contradiction`).

It is the same deduction as "narrow down the sets of shapes according to the neighbours while
anything changes" (arc consistency), but links are easier to work with. The naive version of
part 1 does exactly that narrowing of sets, so the test that both versions give the same result
also checks this equivalence.

### Code structure

- `Board` (part 1): the grid as a single array of width `columns + 2` with a border of
  obstructions, so a neighbour is one addition away (`@step[dir]`) and no bounds checks are
  needed. Directions are bits (`NORTH = 1`, `EAST = 2`, `SOUTH = 4`, `WEST = 8`). For each tile
  it holds two masks: `@linked` (leading links) and `@open` (not yet decided). `link` and `cut`
  decide a link on both sides at once and push both tiles onto the queue. `deduce` processes
  the queue (`settle`) until it is empty.
- `Circuit < Board` (part 2) adds the **single-loop rule**: leading links form separate paths
  and `@ends[end]` is the other end of the path. A new link joins two paths in O(1). If the two
  ends of one path are neighbours, the link between them would close a smaller loop, so it is
  `cut`. The exception is the last link of the whole loop. Closing a smaller loop is a
  contradiction. After deduction, `repair` tries the first open link as "leads" on a copy of
  the board (`dup`) and, on a contradiction, `cut`s it on the original and deduces on (a loop
  since 2026-12-12, before that a recursive call). So it is a backtracking search.
- `Board#to_s` renders the board (decided tiles by shape, the rest as `.`). The tests use it,
  and it is handy for debugging.

**On the real input propagation alone decides all 19,016 links of the loop and the search
never starts** (just like in Rust). Part 2 is decided by the single-loop rule.

**Complexity:** every link is decided once and every decision pushes 2 tiles onto the queue,
so deduction is O(tiles). Backtracking is exponential in the worst case, but it does not
start on the real input.

Naive version:

- `part_one_naive`: every tile has a list of still possible shapes (`"."` starts with all
  six, an obstruction and the border are `"#"`). The whole grid is swept over and over,
  discarding shapes that no option of a neighbour agrees with, while anything changes.
- `part_two_naive`: `SweepingCircuit`, the same `Circuit`, only instead of a queue the
  deduction sweeps the whole grid over and over until a sweep decides nothing. This is detected
  by the sum of the `@open` masks, because every decision clears one bit. It shares the rules
  with the final version, so the "naive == optimised" check in part 2 mainly guards the queue.
  The tests therefore check the rules independently, see below.

**The `_naive` names are not literally first versions** (unlike what the README's general
convention says). To be honest about the history: the very first working versions of both parts were
prototypes outside the repository. Part 1 then worked as a `Board` with sweeps over the grid,
part 2 already with a queue. Both gave accepted answers before I opened the notes on Rust. The
shape lists in `part_one_naive` and `SweepingCircuit` came afterwards as independent, as
straightforward as possible checks. So they are not literally "first versions", and the table
below does not use them as the starting point.

Lesson from the prototype: the first version with a queue did not finish on the real input
(111 links stayed undecided) and needed 18 guesses. This was because initially only tiles
where some link had changed got onto the queue. A tile next to an obstruction that has only
two possible directions from the start was thus never checked by anyone. That is why **all**
free tiles are now pushed onto the queue at the start.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input. **Measured on 2026-12-09 on a busy machine**
(other agents were running in parallel), so the numbers are preliminary. The lead will
re-measure them one at a time on a quiet machine. Treat changes under ~10 % as noise.

### Final numbers (`rake 'bench[9]'`)

| Function | YJIT | without YJIT (`YJIT=0`) |
|---|---|---|
| `part_one_naive` (shape lists, sweeps) | 290 ms | 575 ms |
| `part_one` | **6.9 ms** (42×) | 19.4 ms |
| `part_two_naive` (`SweepingCircuit`) | 12.5 ms | 42.9 ms |
| `part_two` | **8.3 ms** (1.5×) | 23.5 ms |

`rake 'solve[9]'` (a single cold run): 12.0 ms and 11.9 ms.

Part 2 is only ~20 % more expensive than part 1: the single-loop rule costs little
(`Circuit#joined` has ~6 % in the profile).

### Optimisation steps of `Board` (both parts)

Each step measured separately with a benchmark-ips script (`part_one` / `part_two`):

| Step | `part_one` | `part_two` | |
|---|---|---|---|
| first `Board`: `@tiles` as a `String`, open directions via `DIRECTIONS.sum { … }` | 15.1 ms | 16.6 ms | baseline |
| `@tiles` as an array of characters (`chars`) | 12.4 ms | 14.3 ms | kept |
| `settle` returns immediately for a solved tile (`return if open.zero?`) | 9.7 ms | 11.2 ms | kept |
| the queue is filled only after laying the known traces; `print_time` only over free tiles | 8.8 ms | 10.3 ms | kept |
| open directions: an `obstructed` array (Boolean) and one pass per direction | 7.5 ms | 9.0 ms | kept |
| `@direction = @step.invert` instead of `@step.key(...)` in the loop rule | 7.2 ms | 8.4 ms | kept |
| split into `Board`/`Circuit`, shared formula `Day09.print_time` | 7.5 ms | 8.7 ms | kept for readability |
| `print_time`: `tile / @width` and `tile % @width` instead of `divmod` | 7.0 ms | 8.1 ms | kept |

Why it helped:

- **`String#[]` allocates.** `@tiles[i]` on a string creates a new one-character string on
  every call. The first version thus allocated 156,000 objects (6.9 MB) per run. `chars`
  allocates them once. The variant `getbyte(i) == 35` was just as fast (12.4 ms), but reads
  worse.
- **Most pops from the queue hit a solved tile.** Every decision pushes both tiles onto the
  queue, so finished tiles keep coming back. For them `settle` used to go through four
  directions in `each_direction(0)` for nothing. The early `return` comes after the
  contradiction check, so a contradiction (a third link at a finished tile) is still detected.
  A variant that skipped the check was not faster and would have been wrong.
- **A block with `sum` for every tile is expensive.** `DIRECTIONS.sum { |dir| @tiles[t + @step[dir]] == "#" ? 0 : dir }`
  took 3.55 ms for 19,600 tiles, more than a third of all of part 1. Variants
  (microbenchmark): bytes instead of characters 2.13 ms, an `obstructed` array 2.15 ms,
  spelled-out conditions 1.65 ms. The final four passes (one per direction) over an array of
  Booleans came to 0.90 ms. With the same array of Booleans that is 2.15 → 0.90 ms just from
  passes instead of a block with `sum`. Comparing a `Boolean` is cheaper for YJIT than
  comparing strings.
- **`Hash#key` is a linear search.** An inverted hash (`invert`) finds the direction in O(1).
- **Splitting into `Board`/`Circuit`** cost ~3–5 %, i.e. within noise. Of that, ~3 % is the
  shared print-time formula (`Day09.print_time` via `TRACE`), used by both versions of part 1.
  The formula is thus in one place, and that is why it stayed.
- **`divmod` allocates an array.** `row, column = tile.divmod(@width)` created a two-element
  array for each of the 19,016 free tiles, i.e. half of all allocated objects (memory_profiler
  by line). Division and remainder separately allocate nothing and are ~6 % faster (verified
  twice, alternating).

In total: `part_one` 15.1 → 7.0 ms (2.2×), `part_two` 16.6 → 8.1 ms (2×). Allocations dropped
from 6.9 MB / 156,000 objects to 2.1 MB / 20,600 objects.

### Rejected attempts

| Attempt | Result | Why rejected |
|---|---|---|
| `@step` and `OPPOSITE` as an array indexed by the direction bit (`[0, -w, 1, 0, w, 0, 0, 0, -1]`) | −5 % | unreadable; the hash `{ NORTH => -w, … }` reads by itself |
| `each_direction` without `yield` (two `DIRECTIONS.each` loops directly in `settle`) | −3.5 % | noise, duplicated code |
| do not push the tile currently being processed onto the queue (like point 5 in Rust) | **+28 % slower** (9.2 instead of 7.2 ms, measured twice) | I did not verify the cause. The object shape for YJIT is not the whole story: even with the ivar `@settling` set in `initialize` it stayed +18 %. Perhaps it is a different processing order of the stack |
| FIFO queue (`shift`) instead of a stack (`pop`) | ±0 % (7.4 ms) | no gain; `pop` is simpler |
| skip solved tiles in `settle` even before the contradiction check | same as final | would not detect a contradiction at a solved tile |

The naive part 1 is 42× slower mainly because of the algorithm (repeated sweeps over the whole
grid, in each one a lookup in the neighbour's list for every tile × shape × direction), not
because of Ruby details.

## Tests

*Since 2026-12-19: `test_several_loops_have_no_answer`, and the random-loop test expects nil where the hidden board allows several loops (and checks that some do).*

`bundle exec rake test TEST=test/day09_test.rb` (12 tests, ~100,000 assertions, ~0.25 s).
Every test that checks an answer (`assert_part`, `assert_versions_agree`) runs for both the
naive and the optimised version; the board pictures and loop checks use `Board` / `Circuit`
directly:

- all three examples for both parts;
- the deduced board of the first example (`Board#to_s`) matches the picture in the puzzle;
- **repaired boards are checked independently of the solution's rules** (`assert_repaired`):
  the given tiles stayed, every link leads to a neighbour that leads back, one walk around the
  loop visits all free tiles, and the print time computed from the rendered board matches
  `part_two`. The test has its own tables of directions and costs so that it does not share
  bugs with the solution. This is how the examples, the real input (the test is skipped
  without it) and all random boards are checked;
- an empty 4 × 4 board: in part 1 only the four corners can be deduced;
- contradictory boards return `nil` in all four functions. Each tries a different kind of
  contradiction: a link out of the board, a link into an obstruction inside, a third link at a
  tile, a link that was already decided as not leading, and a tile with fewer than two options;
- boards without a single loop (two separate loops, 3 × 3 with an odd number of tiles, a
  closed 2 × 2 loop that leaves out the rest of the board) return `nil` in part 2. Part 1 has
  an answer on them;
- a board made only of obstructions gives 0; `\r\n` and blank lines do not matter;
- malformed input (empty, lines of different lengths, an unknown character) raises
  `ArgumentError`. Deliberately not `nil`: it is an input error, not a board without an answer;
- **120 random boards** (`Random.new(2026)`): a random loop made of 2 × 2 blocks (each block
  is a small loop) merged along a random spanning tree (DFS); unreached blocks are
  obstructions. Then 0, 30, 60, 80 or 95 % of the tiles are hidden behind `.`. So every board
  has a solution. The optimised version must agree with the naive one in both parts and the
  loop must pass `assert_repaired`. The test also checks that more than 10 boards need
  guessing (there are 29), so backtracking is covered too.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

`bundle exec rake 'profile[9]'` (in more detail `bundle exec stackprof tmp/stackprof-09-part1.dump --text`).

Stackprof (wall clock), part 1: `find_open_links` 27 % (of which `reject` and `map` when
building arrays), `deduce` + `settle` 34 %, `decide` 11 %, `lay_known_traces` 24 % in total
(5,784 known traces × 4 decisions), `print_time` 10 %, GC ~5 %. Part 2 looks the same, plus
`Circuit#joined` ~6 %.

memory_profiler: one run of part 1 allocates 2.07 MB in 20,607 objects, part 2 2.24 MB in
20,608 objects. Almost all of them are one-character strings from `chars` (142² = 20,164, of
which 13,232× `"."`). The rest are input lines and arrays. Nothing is retained (retained 0 B).
Before optimisation it was 6.9 MB in 156,000 objects. An intermediate step had 39,600 objects,
19,016 of them arrays from `divmod`.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **No risk of big numbers.** The sum is at most 13 · (1 + 139 + 139,000) · 19,600 ≈
  3.5 · 10¹⁰. The answers are ~8.7 · 10⁹, far below 2⁶³.
- To check that Spinel supports them:
  - exceptions as control flow in backtracking (`raise Contradiction` / `rescue`, a custom
    class `< StandardError`, `rescue` in a method body);
  - `dup` with `initialize_copy` and `super`;
  - inheritance (`Circuit < Board`, `SweepingCircuit < Circuit`), overriding a private method
    (`joined`) and setting an ivar before `super` in `initialize`;
  - the regular expression `TILE` (`rows.all?(TILE)`) when validating the input;
  - `Hash#invert`, `Integer#digits`, `Integer#anybits?`, `String#chars`,
    `String#lines(chomp: true)`, `each_slice`, `Array#index` with a block, endless methods.
- No `eval`, `send`, `method_missing`, refinements, `Data` or global state. `public_send` is
  only in the tests.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another)
are in [`docs/benchmarks.md`](../../docs/benchmarks.md), including the comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes and the binary gives the same
answers as CRuby (on the real input and the examples). The concerns in the section above
therefore did not materialise for this code. Measurements of CRuby + YJIT vs. Spinel:
[`spinel.md`](spinel.md).

## Readability and robustness revision (2026-12-12)

Decision of 2026-12-12: readability mostly outweighs speed. Day 9 got only small changes; no
large rewrite.

- **`Circuit#repair` is a loop instead of a recursion on the "cut" branch.** Before, a wrong
  guess did `cut(tile, dir)` and then called `repair` again, so a board with many wrong
  guesses in a row nested one call per guess. Now it reads as the rule itself: deduce; if
  not solved, try the first open link on a copy (`return dup.link(tile, dir).repair`); if the
  copy hits a contradiction, that link must be cut here, and the loop deduces on. Same
  answers, same order of guesses. Only the "link" branch still recurses (one level per
  nested guess on the copy). `part_two` on the real input: 1.04× (noise; it never guesses),
  measured in one process against the old code, provisional (load average ~8).
- **Exceptions as control flow kept.** A contradiction is found deep inside `link`, `settle`
  and `joined` (and `narrow!` in the naive version), called from `deduce` and from laying the
  known traces. Returning `false`/`nil` instead would mean checking the result after every
  one of those calls (`return false unless link(...)` throughout, as one external solution
  does), and a half-converted version would have two failure channels. `raise Contradiction`
  / `rescue` in `repair` and `unless_contradiction` is shorter and reads as "this board is
  impossible". Rejected for readability.
- **Rejected: a connectivity prune** (after deduction, a depth-first search over linked and
  open links must reach every free tile, otherwise no single loop is possible; the idea from
  an external solution). Measured in a scratch subclass on 400 random boards like the tests'
  (up to 14 × 14): it halves the search (1,489 instead of 2,709 `repair` calls) but makes the
  whole run **slower**, 48 ms instead of 33 ms, because the search runs at every node; on the
  real input, which never guesses, it adds the search once: 7.4 → 11.4 ms (+55 %). Not cheap
  and not needed.
- **Rejected: branching at a path end** (guess at a tile with one link, as the same external
  solution does): on the same 400 boards exactly as many `repair` calls (2,709) as the first
  open link. After deduction the first open tile in reading order is apparently already such
  an end, so it would only add a line.
- **Naive note checked:** the doc already said that `part_one_naive` and `SweepingCircuit` were
  written as independent checks after the accepted answers, not as first versions; that is
  now stated up front in "Naive version". The test description was corrected (not every test
  runs both versions). The 29 boards that need guessing were re-counted (still 29).
- `rake 'bench[9]'` right after (provisional, load average ~8): part 1 7.25 ms (naive
  297 ms), part 2 8.78 ms (naive 12.9 ms).
- Lines: `day09.rb` 275 → 277 (the loop), tests unchanged.
- **Spinel (2026-12-12):** compiles, same answers as CRuby on the real input and all three
  examples, and on extra boards (an empty 4 × 6 board, which needs guessing, an empty 2 × 4 one and two separate
  loops → nil).
