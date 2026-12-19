# Day 12: Unfathomable Workshop (Ruby)

Solution: [`lib/advent_of_code/day12.rb`](../lib/advent_of_code/day12.rb) ·
tests: [`test/day12_test.rb`](../test/day12_test.rb) · benchmark: [`bench/day12.rb`](../bench/day12.rb) ·
Rust version: [`rust/docs/day12.md`](../../rust/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input describes room types. Each has a one-character name and two square grids:

- a **template**: a grid of room names;
- a **shape**: a grid of walls (`#`) and floor (`.`), with one opening on each of its four sides.

The workshop starts as room `T`'s template. One expansion replaces every name in the grid with
that room's template. After eight expansions every name is drawn as its shape. Part one asks for
the fewest steps (up, down, left, right) from any floor cell in the left column of that map to
any floor cell in the right column. This is the last day, so there is only part one. The second
star is a button on the website.

The example has 5 × 5 templates and shapes. With no expansions the map is 25 × 25 and the
crossing takes 40 steps. After eight expansions it is 9,765,625 cells wide and the crossing takes
19,472,200 steps. Our input has a few dozen rooms with templates and shapes of one odd size, and
every opening is in the middle of its side. The final map is trillions of cells wide, so it can
never be built.

## Shared reference algorithm (2026-12-19)

`part_one` is the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)),
the Go/Rattle model, with a cell as a level-0 block (Rattle):

- A floor cell's four doors are 0 steps apart, a wall's unreachable. A shape is a block of level
  1, a template filled with blocks of level L − 1 a block of level L; the map is `T` at level
  expansions + 2. Only the rooms the map really contains at each level are built.
- Every block is a **4 × 4 matrix** of steps between the doors in the middle of its four sides,
  computed by **Dijkstra** over the doors of its sub-blocks (inside a sub-block its matrix, one
  step between facing doors) from three of the middle doors; the steps are symmetric. The queue
  is a small hand-written binary min-heap (`Heap`): Ruby has none in core and Spinel no gems.
- **Off-middle shortcuts are refused:** a union-find over the doors checks that no border door
  other than the four middle ones connects to a second border door; such a block raises
  `AdventOfCode::Unsupported`. This also refuses puzzle-like schematics whose corner sub-blocks
  connect along the border; the puzzle input avoids that.
- Every grid must be n × n with one odd n for all templates and shapes (`ArgumentError`), so
  that every side has a middle.
- **Removed:** the general port summaries (`Summary`, `Composer`), which solved more layouts, and
  `part_one_naive` (`NaiveComposer`). The tests' brute force over the drawn map is the oracle.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: 164 → 200–235 ms. Profile: the heap and the edge loop about half the
time, the union-find check about a quarter.

## Best variant

None: the best is the reference (`part_one`). The general summaries from before the shared
reference (`Summary`, `Composer`) were re-measured 2026-12-19 (our own warm loop, alternating in one
process, load average ≈ 4): 166–167 ms against 169–174 ms for the reference, about 2 % faster
under load. That is too small to be sure of on a busy machine, and it would bring back about 200
lines with a wider contract (layouts the reference refuses as `Unsupported`), so it was not
restored.

## The Ruby solution

*This section describes the current code; the general port summaries used until 2026-12-19 are summarised under the optimisations below.*

**Levels** (`part_one`, `needed`, `blocks`). A block of level 0 is a cell (`CELLS`: a floor
cell's four doors 0 steps apart, a wall's unreachable), level 1 a room's shape, level L a room's
template filled with blocks of level L − 1; the map is `T`'s block of level `expansions + 2`.
`needed` walks down from `T` to list, per level, only the rooms the map really contains there, and
`part_one` builds their door matrices bottom up. The answer is the top matrix's left-to-right
entry, `nil` when no path crosses.

**A block** (`Block`) is an n × n grid of sub-block matrices. Its graph has a node for each door
of each sub-block (`cell * 4 + side`); inside a sub-block its matrix gives the steps between its
doors, and facing doors of neighbouring sub-blocks are one step apart (`each_edge`, `facing`).
`doors` runs Dijkstra (`shortest_steps`, with the small binary min-heap `Heap`) from three of the
four middle doors and fills the symmetric 4 × 4 matrix. Before that, `side_door?` groups the doors
with a union-find (`UnionFind`, path halving) and refuses the block (`Unsupported`) when a border
door off the middle connects to another border door; otherwise a path can enter or leave the
block only through the middle doors, so the matrix describes it completely.

**Parsing:** `split(/\n\s*\n/)` into paragraphs (blank lines between rooms may repeat), then
`each_slice(3).to_h` gives header, template and shape; `validate` checks the grids (one odd n),
the shape characters and the template names (`ArgumentError`).

**Complexity.** Per level, for each needed room, three Dijkstras over 4n² nodes: O(levels × rooms
× n² log n). Memory O(rooms × 16) per level plus one graph.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input, 2026-12-12, load average 5–7, so provisional.
These are the numbers of the general port summaries; since 2026-12-19 `part_one` takes about
200–235 ms (see above).

**The port summaries (removed 2026-12-19).** From outside, a block was described by a `Summary`:
its **ports** (every floor cell on its border, as `[side, offset]`; a corner cell a port of both
sides) and the walking distances between them. A port that leads to no other port was dropped
(a dead end from outside). `Composer` built level L from the summaries of level L − 1 by
Dijkstra over the ports of all sub-blocks, with a sorted Array as the queue (`bsearch_index` +
`insert`). This was exact for **any** port layout, also with openings anywhere on the border (then
slow, as the ports multiply with every level); on our input pruning kept one live port per side
in the middle, so each graph was small. The shared reference keeps only the four middle doors and
refuses the rest, which every port can implement the same way.

| Version | Time | |
|---|---|---|
| first prototype: Hash-keyed Dijkstra, next node chosen with `(dist.keys - done.keys).min_by` | 35 s | O(V²) per Dijkstra |
| naive (`NaiveComposer`): nodes `[row, col, port]` in Hashes, sorted-array queue, every room on every level | 700 ms | |
| integer node ids, Arrays instead of Hashes | 180–200 ms | 2.9× |
| + symmetry, top level only for `T`, shape flood over flat cell numbers | 165 ms | 4.2× vs naive |
| `part_one_fast` (packed Integer queue, `while` loop), removed for readability on 2026-12-12 | 146 ms alone, 164 ms in `rake bench` | 1.03–1.14× |

Lessons that carried over to the current code:
- **Integer node ids are the big gain.** With `[row, col, port]` keys, every edge, every queue
  entry and every lookup hashes a three-element Array (`Array#hash` and `Array#eql?` took 21 % of
  the naive profile). A number is its own index into an Array.
- **Symmetry.** The graph is undirected, so the last door's row is the last column of the
  others: three Dijkstras per block instead of four.
- **Only the rooms needed at each level**, and only `T` at the top.
- The fast twin went because its gain was 1.03–1.07× in the harness order, the sequential
  re-measurement and Spinel, for about 40 lines and a packed key that came close to overflowing
  Int64 in Spinel.

**Rejected then:** a binary heap instead of the sorted-array queue (155 vs. 142 ms; the queue was
short, and `insert` is a memmove in C); a flat adjacency list per node (slower, 200–210 vs.
145 ms); reusing the graph topology between levels (graph building was ~37 % of the profile, but
it needs a check that the layout repeats and a second code path). The current `Block` uses a heap
anyway: the shared reference names one.

**Benchmark pitfall: order matters in one process.** `rake 'bench[12]'` runs the versions one
after another in one process; with the fast twin, its time moved from 145 ms (run first) to up to
203 ms (run after the optimised one), while each in its own process gave 146 vs. 165–170 ms. Our
guess is that shared code JIT-compiled for the first version's types suits the next one less
well; not proved. Compare versions in separate processes.

## Tests

*Since 2026-12-19: grids are odd and of one size, `test_doors_off_the_middle` (refusals and a harmless dead end), and the random test compares with the brute force wherever the model does not refuse (and checks that it both solves and refuses a fair share).*

`bundle exec rake test TEST=test/day12_test.rb`. `part_one` takes an optional second argument,
`expansions` (default 8). The oracle is a **brute force** in the test file: draw the whole map,
then breadth-first search from every floor cell of the left column.

- the example: 19,472,200, also with `\r\n` line endings and extra blank lines;
- the example with 0, 1 and 2 expansions against brute force (0 gives the puzzle's 40);
- the real input with 0 expansions against brute force;
- no way across returns `nil`;
- a 1 × 1 workshop of one floor cell is crossed in 0 steps (the left column is the right one);
- doors off the middle: an opening that leads to another border opening is `Unsupported`, a dead
  end off the middle is harmless and matches brute force;
- malformed input raises `ArgumentError`: empty input, no room `T`, an unknown name in a
  template, a template not square, templates and shapes of different sizes, an even size, a
  character other than `#`/`.`, a missing shape, a header without quotes, a room given twice;
- 150 random schematics (`Random.new(2026)`): 1–4 rooms, templates and shapes 3 × 3 or 5 × 5,
  60 % with puzzle-like doors in the middle of each side (some walled up), 40 % with openings
  anywhere on the border; for 0 and 1 expansions each must match the brute force unless the model
  refuses it, and both outcomes must occur often (more than 30 solved, more than 10 refused).

`test/answers_test.rb` checks the real input against the accepted answer in `data/answers.txt`.

## Profiling

Our own profile of the current code (2026-12-19, see above): the heap and the edge loop take
about half of the time, the union-find check about a quarter. The removed port version spent
~37 % building the graph, ~37 % in Dijkstra and ~11 % in GC, allocating 73 MB per run (mostly
small pairs).

## ActiveSupport

None. The solution uses only core Ruby.

## Spinel: verified

`rake 'spinel:check[12]'` (2026-12-12, on the port-summary version): the day compiled unchanged,
in 1.7 s, and the binary gave CRuby's answers on the real input and on the example. Spinel
accepted Hashes keyed by Arrays, `nil` in Integer Arrays, subclasses overriding private methods,
`yield` from inside a `transform_values` block, `each_slice(3).to_h` and the optional
`expansions` argument. Warm times then: 163 ms in CRuby + YJIT vs. 95 ms in Spinel (1.7×), naive
685 vs. 255 ms (2.7×).

**Overflow (Spinel raises on Int64 overflow):** the distances stay far below 2⁶³ ≈ 9.2 · 10¹⁸
on our input; CRuby would go on with Bignums (no 64-bit check, user decision 2026-12-19). The
code only ever adds distances.

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`docs/benchmarks.md`](../../docs/benchmarks.md)
and [`spinel.md`](spinel.md). That re-measurement predates the readability pass and the shared
reference: its `part_one` and `part_one_fast` rows are of the removed port-summary version.
