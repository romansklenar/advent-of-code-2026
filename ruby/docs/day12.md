# Day 12: Unfathomable Workshop (Ruby)

Solution: [`lib/advent_of_code/day12.rb`](../lib/advent_of_code/day12.rb) · tests:
[`test/day12_test.rb`](../test/day12_test.rb) · benchmark: [`bench/day12.rb`](../bench/day12.rb) · other
languages: [Rust](../../rust/docs/day12.md), [Go](../../go/docs/day12.md),
[Swift](../../swift/docs/day12.md), [Kotlin](../../kotlin/docs/day12.md),
[Python](../../python/docs/day12.md), [Elixir](../../elixir/docs/day12.md),
[Elm](../../elm/docs/day12.md), [Rattle](../../rattle/docs/day12.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input describes room types. Each has a one-character name and two square grids: a
**template** (a grid of room names) and a **shape** (walls `#` and floor `.`, with an opening on
each side). The workshop starts as room `T`'s template; one expansion replaces every name with
that room's template. After eight expansions every name is drawn as its shape. Part one asks for
the fewest steps (up, down, left, right) from any floor cell in the left column of that map to any
floor cell in the right column. This is the last day, so there is only part one. The map is far
too big to build.

Contract: every template and shape is n × n for one odd n (so every side has a middle), shapes
hold only `#` and `.`, templates name only known rooms and room `T` exists; otherwise
`ArgumentError`. nil when no path crosses. A block whose border opening off the middle of a side
connects to another border opening raises `AdventOfCode::Unsupported` (the puzzle input avoids
that). `part_one` takes an optional `expansions` argument (default 8) for the tests.

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), the Go/Rattle
model: a floor cell is a block of level 0, a shape a block of level 1, a template filled with
blocks of level L − 1 a block of level L; the map is `T` at level expansions + 2. Seen from
outside, a block is a **4 × 4 matrix** of steps between the doors in the middle of its sides,
computed by Dijkstra over the doors of its sub-blocks (from three doors: the steps are symmetric),
with a small binary heap (Ruby has none in core, Spinel no gems). Only the rooms the map really
contains at each level are built. A union-find over the doors checks the model's assumption that
no other border opening leads anywhere.

Complexity: per level and needed room three Dijkstras over 4n² nodes, O(levels · rooms · n² log n).

## Best variant

None. The general port summaries from before the shared reference (exact for any opening layout)
were re-measured 2026-12-19 (our own warm loop, alternating in one process, load average ≈ 4):
166–167 ms against 169–174 ms for the reference, about 2 %, too little to be sure of under load
for about 200 more lines and a wider contract. Not restored.

## Naive version

None in the library: the brute force in the test file (draw the whole map, breadth-first from
every floor cell of the left column) is the oracle, for a few expansions.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best | parallel (Ractors) |
|---|---|---|---|---|
| 1 | – | 357.03 ms | – | 89.73 ms |

There is no naive twin; the Ractors are 4.0× faster than the reference ([`lessons.md`](lessons.md),
section 9).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

The reference, our own warm loop under CRuby + YJIT, 2026-12-19, load average 3.4–4.2, so
provisional: 200–235 ms (the port summaries: 164 ms). The heap and the edge loop take about half
the time, the union-find check about a quarter.

Earlier, on the removed port summaries (benchmark-ips, real input, 2026-12-12, load average 5–7):

| Version | Time |
|---|---|
| first prototype: Hash-keyed Dijkstra, next node by `(dist.keys - done.keys).min_by` | 35 s |
| nodes `[row, col, port]` in Hashes, sorted-array queue, every room on every level | 700 ms |
| integer node ids, Arrays instead of Hashes | 180–200 ms |
| + symmetry, top level only for `T` | 165 ms |

Integer node ids were the big gain (hashing three-element Arrays took 21 % of the profile); the
current code keeps them, the symmetry and building only the needed rooms.

Rejected:
- **`part_one_fast`** (packed Integer queue, `while` loop; removed 2026-12-12): 1.03–1.14× for
  about 40 lines and a packed key close to Int64 overflow in Spinel.
- **A binary heap instead of the sorted-array queue** in the port summaries (155 vs. 142 ms); the
  reference uses a heap anyway, as the shared algorithm names one.
- **A flat adjacency list per node** (200–210 vs. 145 ms) and **reusing the graph topology between
  levels** (needs a check that the layout repeats and a second code path).

Pitfall: `rake 'bench[12]'` runs the versions one after another in one process, and the order
moved the fast twin from 145 ms (run first) to up to 203 ms (run second); compare versions in separate processes.

## Tests

`test/day12_test.rb`, against the brute force: the example with 0, 1 and 2 expansions and with
eight (also with CRLF and extra blank lines), the real input with 0 expansions, no way across
(nil), a 1 × 1 workshop, openings off the middle (`Unsupported`, while a dead end is harmless),
malformed input, and 150 random schematics (`Random.new(2026)`) that must match the brute force
unless the model refuses them, with both outcomes occurring often.

## Parallel variant

`part_one_parallel` (`lib/advent_of_code/parallel.rb`) splits every level's rooms among Ractors: on
8 or more cores 3.9× faster than the reference (356 → 91 ms on the VM, 2026-12-28); CRuby only.
Details: [`lessons.md`](lessons.md), section 9.

## Spinel

`rake 'spinel:check[12]'` passed on 2026-12-12, on the removed port-summary version; again on the
current code in the 2026-12-19 run of [`../../docs/benchmarks.md`](../../docs/benchmarks.md), which
checks the answers. The code only adds distances, which stay far below 2⁶³ on our input.
