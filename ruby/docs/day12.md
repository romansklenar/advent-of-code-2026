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
19,472,200 steps. Our input has 36 rooms with 19 × 19 templates and 19 × 19 shapes, and every
opening is in the middle of its side. The final map is 19¹⁰ ≈ 6.1 · 10¹² cells wide, so it can
never be built.

## The Ruby solution

**Blocks and summaries.** A block of level 0 is a room's shape. A block of level L is the room's
template filled with blocks of level L − 1. The whole map is `T`'s block of level 9: the template
is level 1, and the eight expansions add eight more levels. From outside, a block is fully
described by its **Summary**:

- its **ports**: floor cells on its border, as `[side, offset along the side]`. A floor cell in a
  corner is a port of both of its sides;
- the walking **distances** between its ports inside the block (`nil` when unreachable).

A port that leads to no other port is a dead end from outside, so `Summary.new` drops it. A path
that entered through it could only come back out the same way. (Start and end cells lie on the
border of every block that contains them, so they are ports too.)

**Composing a level** (`Composer`). The block of level L is built from the summaries of level
L − 1:

1. the nodes of a graph are the ports of all n × n sub-blocks;
2. the edges are the distances inside each sub-block, plus one step between facing ports of
   neighbouring sub-blocks (the same offset on their shared edge);
3. Dijkstra from each port on the outer border gives the distances between the outer ports. That
   is the new Summary.

This is exact even when the shortest path leaves a sub-block and comes back: all sub-blocks and
all the links between them are in the graph. The answer is the shortest distance in the top
summary from a left port to a right port (`Summary#crossing`). It is `nil` when there is none.

**Why it is fast on our input.** After pruning, every block on every level has at most one live
port per side, in the middle. Pruning keeps the port layout exactly the one of the shapes:
3 rooms have no port, 18 have 2, 12 have 3 and 3 have 4. So each graph has only about 615
nodes (627 at most; counted).
This is a property of the input, not something the code assumes. With openings anywhere on the
border (see the tests) the number of ports grows with every level. The code then stays correct,
but it gets slow.

Ruby pieces that read well here:
- `Struct` for a `Room`, a small class for `Summary`, and `Composer` with a `NaiveComposer`
  subclass. The two versions differ only in node naming and the distance matrix.
- `levels` takes a block (`yield room.template, below`), so both versions share one driver.
- The Dijkstra queue is a sorted Array: `bsearch_index` finds the slot and `insert` puts the
  entry there. Both are C. Ruby has no priority queue in core, and the queue stays short
  (a frontier of a few dozen nodes), so the memmove is cheap.
- Parsing: `split(/\n\s*\n/)` into paragraphs (the input has several blank lines between rooms),
  then `each_slice(3).to_h` gives header, template and shape.

**Complexity.** Levels × rooms × P × (n² · P) · log for P ports per block and n × n templates.
On our input the optimised version runs 867 Dijkstras over about 615 nodes each (counted).

**Values.** The largest distance in any summary is 9.2 · 10¹⁴ (level 9), and the answer is
8.8 · 10¹⁴. Both are far below 2⁶³, see Spinel below.

## Optimisations and measurements

Ruby 4.0.10, YJIT on, benchmark-ips, real input. **Provisional numbers:** other agents were
working on other days at the same time, and the 1-minute load average was 5–7 during all
measurements on 2026-12-12. The lead re-measures later.

| Version | Time | |
|---|---|---|
| first prototype: Hash-keyed Dijkstra, next node chosen with `(dist.keys - done.keys).min_by` | 35 s | O(V²) per Dijkstra |
| **naive**: nodes `[row, col, port]` in Hashes, sorted-array queue, every room on every level | 700 ms | 50× |
| integer node ids, Arrays instead of Hashes | 180–200 ms | 2.9× |
| + symmetry: no Dijkstra from the last outer port | | ~10 % |
| + top level only for `T`, not for all 36 rooms | | ~10 % |
| + shape flood over flat cell numbers (Array) instead of a Hash of `[row, col]` | 179 → **165 ms** | **optimised**, 4.2× vs naive |
| fast (`part_one_fast`): Dijkstra queue of packed Integers, `while` loop; **removed for readability on 2026-12-12** | 146 ms alone, 164 ms in `rake bench` | 1.14× vs optimised alone, 1.03× in `rake bench` |

The shape flood lives in `Summary.of_shape`, which the naive version shares. So the naive
version has it too: it is the first version's algorithm, not its exact code. Before the flat
flood the naive version took 713 ms, so the 4.2× is slightly understated.

Contributions, measured separately (each variant switched off in an otherwise optimised run):
Hash nodes 523 ms against 180 ms; no symmetry 199 ms; all rooms at the top level 200 ms. The
shape flood alone went from 62.6 µs to 5.8 µs per flood (10.8×). The shapes take about 18 ms
of every run with a Hash, about 2 ms without.

Why:
- **Integer node ids are the big gain.** With `[row, col, port]` keys, every edge, every queue
  entry and every lookup hashes a three-element Array (`Array#hash` and `Array#eql?` took 21 % of
  the naive profile). A number is its own index into an Array.
- **Symmetry.** The graph is undirected, so `distances[a][b] == distances[b][a]`. The last outer
  port's row is the last column of the others. Most blocks have 2 or 3 ports, so this saves a
  third to a half of their Dijkstras. Running Dijkstra only from a port towards later ports does
  not help: the remaining targets sit on the far side of the block, so the search visits almost
  everything anyway.
- **Only `T` at the top.** Every level below needs all 36 rooms: the templates use every name
  from the first level on. The top level, however, is only the map itself.
- **The flat flood** numbers cells row by row (`row * size + col`), keeps the floor as an Array
  of booleans and the steps in an Array: no `[row, col]` pair per visited cell.

### The fast version (removed on 2026-12-12)

`part_one_fast` composed with `FastComposer`, a subclass of `Composer`. It had the same graph, but its Dijkstra queue held
plain Integers `steps * node_count + node`. These sort exactly like the `[steps, node]` pairs, so
no pair was allocated and `bsearch_index` compared Integers. The loop over neighbours was a
`while` loop with `/` and `%`. Allocations per run: 60.6 MB in 1.17 M objects, against 72.9 MB
in 1.47 M for the optimised version.

**Why it went (readability pass, 2026-12-12).** The user's rule since that day: readability
mostly outweighs speed, and a `_fast` twin stays only for a substantial measured gain. This one
gained 1.14× measured alone, but 1.03× in the harness order and 1.04× in the sequential
re-measurement ([`benchmarks.md`](benchmarks.md): 152 vs 158 ms), 1.07× in Spinel (87.5 vs
93.4 ms, [`spinel.md`](spinel.md)). For that it needed about 40 lines (`FastComposer` and `part_one_fast`), an encoding to decode
(`key / count`, `key % count`) and an overflow caveat in Spinel (the packed key reached
6.3 · 10¹⁷, 14.7× below 2⁶³). Removed; the numbers above stay as history.

The same pass tidied the readable code: `Composer` numbers the nodes with a plain loop (`first =
@count; @count += ports`) instead of `(@count += n) - n`. `part_one` is unchanged: 171.0 vs
171.4 ms before/after in one process (load average ≈ 8, provisional). Solution file: 313 → 276
lines. The exact port-based `Summary` design stays: it is the only approach here that is exact
for any port layout.

### Rejected attempts

- **A Hash from port to index** (`ports.each_with_index.to_h`) for finding the facing port:
  166 ms against 161 ms, no gain. Blocks have at most four ports, so `Array#index` with a short
  linear search is as fast.
- **A binary heap** (parallel Arrays, sift up and down in Ruby): 155 ms against 142 ms for the
  sorted packed queue, measured in the same process. The queue is short, and `insert` is a
  memmove in C.
- **A flat adjacency list per node** (`[neighbour, steps, neighbour, steps, ...]`, no pair per
  edge): **slower**, 200–210 ms against 145 ms, even though it allocates less. The
  `push(node, steps)` inside `each_with_index` while building cost more than the pairs saved.
- **`each` + `divmod`** instead of the `while` loop with `/` and `%`: 176 ms in `rake bench`
  order (not measured alone, and both changed together). `divmod` allocates a pair again.
- **Reusing the graph topology between levels.** On our input the port layout is the same on
  every level, so only the weights change. That would need a check that the layout really is the
  same, plus a second code path. The Rust notes estimate 35–45 % of the time; here graph building
  is about 37 % of the profile. Not worth the extra code at 165 ms.

**Benchmark pitfall: order matters in one process** (measured while the fast version existed). `rake 'bench[12]'` (and the Spinel entry
under CRuby) run optimised, naive and fast one after another in one process. The optimised
version took about 165 ms in every position. The fast version moved: 145 ms when it ran first,
up to 203 ms when it ran after the optimised one in an earlier shape of the code (Dijkstra all in
one method). On the final code, in the harness order, it takes 164 ms against 169 ms (1.03×,
`rake 'bench[12]'`, load 6.3), or 157 against 163 ms (Spinel entry under CRuby). Measured each
in its own process (`ruby --yjit <script> METHOD`), it takes 146 ms against 165–170 ms (1.14×).
The tables above use those per-process numbers. Our guess is that the shared `Composer` code,
JIT-compiled for the first version's types, suits the fast version less well. We did not prove
this.

## Tests

`bundle exec rake test TEST=test/day12_test.rb` (about 4 s). `assert_part` checks the naive and
the optimised version every time. Every version takes an optional second argument,
`expansions` (default 8):

- the example: 19,472,200;
- the example with 0 expansions: 40 (from the puzzle). For 0, 1 and 2 expansions all versions
  must match a **brute force** in the test file: draw the whole map, then breadth-first search
  from every floor cell of the left column;
- the real input with 0 expansions against brute force (1,216 steps on a 361 × 361 map);
- no way across returns `nil`;
- a 1 × 1 workshop of one floor cell is crossed in 0 steps (the left column is the right one);
- openings in corners and off-centre: a corner is a port of two sides;
- `\r\n` line endings and extra blank lines;
- malformed input raises `ArgumentError` in every version: empty input, no room `T`, an unknown
  name in a template, a template or shape that is not square or not the same size as the others,
  a character other than `#`/`.`, a missing shape, a header without quotes, a room given twice;
- 100 random schematics (`Random.new(2026)`) against brute force: 1–4 rooms, templates 1 × 1 to
  3 × 3, shapes 3 × 3 to 6 × 6. 60 % have puzzle-like doors in the middle of each side (some
  walled up) and are checked for 0–2 expansions. 40 % have openings anywhere on the border and
  are checked for 0–1 expansions, because their ports multiply with every level. Since
  `assert_part` checks every version against the brute force, the versions also agree with each
  other. A separate `assert_versions_agree` at deeper levels was dropped: the naive version needed
  78 s for 3 expansions on these random inputs (even templates do not keep one port per side).

`test/answers_test.rb` checks the real input against the accepted answer in
`data/answers.txt`, and it matches. The answer for 1 expansion, 36,418, also matches the brute force in the Rust notes.

## Profiling

`bundle exec rake 'profile[12]'` (stackprof, wall clock, optimised version):

- building the graph, `Composer#graph` with `facing`, `each_port`: about 37 %;
- Dijkstra, `shortest_steps` with `push`, `bsearch_index` and `insert`: about 37 %;
- GC: 10.6 %.

memory_profiler: one run allocates 72.9 MB in 1.47 M objects, almost all Arrays. Nothing is
retained. The biggest sources are the `[steps, node]` queue entries (12.2 MB), the
`[node, steps]` edge pairs (11.0 + 6.8 MB) and the `[along, across]` pairs while collecting
outer ports (7.1 MB). The (removed) fast version allocated 60.6 MB and the naive one 133 MB.

## ActiveSupport

None. The solution uses only core Ruby.

## Spinel: verified

`rake 'spinel:check[12]'` (2026-12-12): the day compiled unchanged, in 1.7 s. The binary gives
CRuby's answers on the real input and on the example, for all three versions (then including
the fast one). No workaround was
needed. Spinel accepted everything:

- Hashes keyed by Arrays (`[row, col, port]` in the naive version);
- `nil` in Integer Arrays;
- subclasses overriding private methods;
- `yield` from inside a `transform_values` block;
- `each_slice(3).to_h`;
- the optional `expansions` argument.

Warm times from `rake 'spinel:bench[12]'` / the binary (one process per side, versions in entry
order, so the CRuby column has the ordering effect above):

| Version | CRuby + YJIT | Spinel | CRuby / Spinel |
|---|---|---|---|
| optimised | 163 ms | 95 ms | 1.7× |
| naive | 685 ms | 255 ms | 2.7× |
| fast (removed 2026-12-12) | 157 ms (146 ms alone) | 90 ms | 1.7× |

After the readability pass the day was compiled again (a copy of the entry without the
`part_one_fast` line): the binary gives CRuby's answers on the real input and the example;
the optimised version took 98 ms warm (load ≈ 8, provisional). `spinel/day12.rb` still calls
`part_one_fast` until `rake spinel:entries` regenerates it.

**Overflow (Spinel raises on Int64 overflow):** the distances reach 9.2 · 10¹⁴ at level 9, far
below 2⁶³ ≈ 9.2 · 10¹⁸. The fast version's packed key `steps * node_count + node` reached at
most 6.3 · 10¹⁷ on our input (measured), 14.7× below 2⁶³. Two more expansions, or much larger
templates, would have overflowed it in Spinel (one more reason it was removed). The
remaining readable and naive versions only ever add distances, so they would overflow only near 2⁶³
steps.

## Sequential re-measurement

The numbers above were taken while other agents were running. The valid ones (2026-12-12, days
10–12 one after another, including CRuby + YJIT vs. Spinel) are in [`benchmarks.md`](benchmarks.md)
and [`spinel.md`](spinel.md).
That re-measurement predates the readability pass of 2026-12-12: its `part_one_fast` row is of
the removed variant; `part_one` itself did not change.
