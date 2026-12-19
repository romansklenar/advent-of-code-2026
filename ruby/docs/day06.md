# Day 6: Obscured Airfield (Ruby)

Solution: [`lib/advent_of_code/day06.rb`](../lib/advent_of_code/day06.rb) ·
tests: [`test/day06_test.rb`](../test/day06_test.rb) · benchmark: [`bench/day06.rb`](../bench/day06.rb) ·
Rust version: [`rust/docs/day06.md`](../../rust/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The lights form a square grid and each one is wired to its horizontal and vertical neighbours.
The input is scrambled: the line `A-B,C,…` says that light `A` is connected to lights `B`, `C`, …
The wires work both ways, and in our input each one is listed only once, from one side. The
code does not rely on that: since 2026-12-12 a wire listed from both ends, or twice, counts once.
Neither the order of the lines nor the light numbers reveal anything. Some lights have no line of
their own and appear only in the lists of other lights.

- **Part 1:** the ID of the light exactly in the middle of the grid. In the example (3 × 3) it is
  `6`.
- **Part 2:** the grid can be rotated and flipped (8 possibilities). The puzzle fixes the
  coordinates of lights `1`, `2` and `3` (anchors), and with them the orientation and the offset.
  We look for the coordinates of light `2026` as the text `x,y`. In the example the anchors have
  different coordinates and the light searched for is `7` (`12,22`).

Our input: 1,569 lines, 1,681 lights (41 × 41), IDs from the range 1..2026 with gaps.

## The Ruby solution

**Grid layout.** Corners have 2 wires, edge lights 3 and inner ones 4. The top edge starts at a
corner: from each light we step to the neighbour with fewer than four wires that is not yet in the
row (`top_edge`). Then a nice property holds: once all rows above a light and its neighbours in the
row are placed, it has exactly one unplaced neighbour left, and that is the light below it. So the
next row is a single `map`:

```ruby
rows.last.each { |light| placed[light] = true }
rows << rows.last.map { |light| graph[light].find { |other| !placed[other] } }
```

**Part 1: walking the diagonal** (`middle`). We do not have to build the whole grid. From the
corner `(0,0)` both neighbours lead forward; their second common neighbour is `(1,1)`. In general:
from the light `here` on the diagonal, the two neighbours that are *not* neighbours of the previous
light on the diagonal lead forward, and their common neighbour (other than `here`) is the next
light:

```ruby
left, right = graph[here] - (previous ? graph[previous] : [])
previous = here
here = (graph[left] & graph[right]).find { |light| light != previous }
```

After `side / 2` steps we stand in the middle. An even side, or a number of lights that is not a
square, returns `nil`.

**Part 2: orientation** (`place`). A spot is the Complex number `x + yi` (since 2026-12-12; the
idea comes from an external solution). A quarter turn is a multiplication by `i` and a flip
(`y → −y`) is the complex conjugate, so the 8 orientations are the rotations `1, i, −1, −i`, each
with or without a flip first:

```ruby
ORIENTATIONS = [1, 1i, -1, -1i].product([false, true]).freeze

def orient(spot, (rotation, flip)) = (flip ? spot.conj : spot) * rotation
```

For each orientation we compute the shift `anchor − orient(our spot)` for all three anchors; it
fits when only one comes out (`uniq.one?`). The answer is `orient(target spot) + shift`, written as
`rect.join(",")`. When several orientations fit and the target would end up in different places
(the anchors lie on one line), the answer is ambiguous → `nil`. When the target lies on that line,
the answer is unambiguous and we return it. Missing IDs, or anchors that fit no orientation, also
return `nil`.

`part_two(input)` calls `locate(input, ANCHORS, TARGET)` (anchors as `{ light => Complex }`).
The tests call `locate` (and `locate_naive`) with the anchors from the example, so the `part_two(input)` interface stays the
same as on the other days.

**Complexity:** parsing O(input length), layout O(lights), walking the diagonal O(n) steps
for an n × n grid, orientation O(1) (8 orientations × 3 anchors). Finding 4 lights in the rows
O(lights) (`Array#index` in C). Memory O(lights + wires).

**Wires listed twice.** `wiring` ends with `graph.each { |wired| wired&.uniq! }` (the naive
`wiring_naive` with `each_value(&:uniq!)`): every neighbour list keeps each light once, so the
corner (≤ 2 wires) and edge (< 4 wires) tests also hold for `1-2` plus `2-1`, for `1-2,2` and for a
repeated line. Before 2026-12-12 any of these broke every method with a `TypeError`.

**Naive version** (`part_one_naive`, `part_two_naive`): neighbours in a `Hash` with a default
block, a line is split with `strip.split("-")` and the list with `split(",").map(&:to_i)`. The
whole grid is laid out (part 1 reads the middle from the rows); in part 2 the positions of all
1,681 lights are stored in a hash. The naive and the optimised version share `layout`, `top_edge`
and `place`. So their independence is not guarded by a "naive == optimised" test, but by a test
against the known truth from a generator (see Tests).

## Optimisations and measurements

Ruby 4.0.10, YJIT, benchmark-ips, real input. **The numbers are preliminary:** measured
on 2026-12-09 on a busy machine (other agents were running in parallel, load average ≈ 4–5).
The lead agent will re-measure them later one by one, one benchmark after another.

`bundle exec rake 'bench[6]'` (one run, load average ≈ 3.2):

| Version | Part 1 | Part 2 |
|---|---|---|
| naive (`split("-")` + `split(",")`, `Hash`, full layout, hash of all positions) | 1.11 ms | 1.22 ms |
| **final** (array indexed by ID, walking the diagonal / 4 × `index`) | **622 µs** | **754 µs** |
| speed-up | 1.79× | 1.62× |

The very first naive version had its own layout with a `Set` (today it shares `layout` with the
fast version, see the "`Set`" row below). Because of the module length (RuboCop
`Metrics/ModuleLength`) we temporarily tried shortening the naive parser to the regex
`split(/[-,]/)`; that slowed it down to 1.65 / 1.77 ms and the comparison would have been unfair,
so we went back to the original parser and saved a line elsewhere.

Breakdown of the final version and rejected variants (microbenchmark, one shared run, load average
≈ 4.5; the absolute numbers are therefore somewhat higher than in the table above):

| Step | Variant | Time |
|---|---|---|
| parsing | **`each_line` + `split("-", 2)` + `split(",") { }`, array indexed by ID** (final) | 630 µs |
| | the same code, but `Hash.new { [] }` instead of the array | 764 µs |
| | naive: `strip.split("-")` + `split(",")` + Hash | 988 µs |
| | regex `split(/[-,]/).map(&:to_i)` + Hash | 1,460 µs |
| number of lights + corner | `compact.size` + `index` | 5 µs |
| middle | **walking the diagonal** (final) | 7 µs |
| | full layout (naive) | 126 µs |
| layout | **array of flags `placed[id]`** (final) | 126 µs |
| | `Set` of placed lights | 169 µs |
| | layout over a `Hash` graph | 164 µs |
| | 2 × BFS from two adjacent corners (coordinates from `x + y` and `n − 1 − x + y`) | 220 µs |
| positions of 4 lights | **`rows.index { include? }` + `row.index`** (final) | 11 µs |
| | hash of the positions of all lights (naive) | 98 µs |
| orientation | `place` (8 matrices; Complex numbers since 2026-12-12, see below) | 17 µs (including finding the positions) |

More parser attempts (another run, µs): final 627, `input.tr("\n", "-").split("-").each_slice(2)`
591, `input.split("\n") { }` 674, `split(",").map!(&:to_i)` + `concat` 796,
`line.tr("-", ",").split(",")` 1,049. For comparison, the lower bound: just
`tr("-,", "  ").split.map!(&:to_i)` (all the numbers without building the graph) 319 µs.

Why:
- **Parsing is almost all of the time** (≈ 97 % of part 1, ≈ 80 % of part 2). The 21 kB input has
  ~4,900 numbers; each is a new `String` from `split` followed by `to_i`. Reading the numbers alone
  costs ~320 µs, building the neighbour lists another ~300 µs.
- **An array indexed by ID instead of a `Hash`** (−17 % with the same parser code): the IDs are
  small (max. 2026), so `graph[id]` is just an array index, no hashing. The cost is an array the
  size of the largest ID; with IDs in the millions it would waste memory (but the input is what it
  is).
- **`split(",") { }` with a block** builds no intermediate array, and `split("-", 2)` stops after
  the first dash.
- **The regex is the slowest parser:** `split(/[-,]/)` runs a regular expression and, according to
  memory_profiler, allocates an extra 1,569 `MatchData` objects (one per line). Rejected even for
  the naive version.
- **Walking the diagonal** is a different algorithm: 20 steps instead of laying out 1,681 lights.
  Part 1 saves ~120 µs this way. The code has 7 lines and reads well, so it pays off.
- **An array of flags instead of a `Set`** (−25 % for the layout): `placed[id]` is an array index,
  `Set#include?` hashes.
- **4 × `Array#index` instead of a hash of all positions:** the search runs in C and allocates
  nothing; the hash of positions creates 1,681 two-element arrays.

Rejected:
- **`tr("\n", "-").split("-").each_slice(2)`** (591 vs. 627 µs, ~6 %): it alternates ID and list,
  so an empty line or a line without a dash would break it. Not worth it for 6 %.
- **2 × BFS** for the coordinates (220 µs): an elegant formula, but it walks the whole graph twice
  and needs to pick an *adjacent* corner (for the opposite one `d₁ + d₂` is constant and the
  formula does not work). Laying out row by row is faster and simpler.
- **`map!(&:to_i)` + `concat`** and **`tr` + a single `split`**: slower, see the numbers above.
- **Walking the diagonal for part 2 as well:** it cannot tell us the positions of 4 arbitrary
  lights; we need the full layout.

### Readability and robustness review (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed. Two changes:

- **Orientations as Complex numbers** instead of `ORIENTATIONS` as 4-tuples `[a, b, c, d]` of a
  matrix plus the helpers `turn`, `add` and `subtract` over `[x, y]` pairs. A spot is `x + yi`,
  so the shift is a plain `-` and `+`, and `orient` is one line that says "flip, then rotate".
  The behaviour is the same: all 8 orientations are tried, and the answer is `nil` when the anchors
  fit none or several that disagree (anchors in a line). `place` alone: 7.6 µs vs. 5.9 µs with
  matrices (same run), i.e. ~2 µs slower, which does not matter. Spinel compiles `1i`, `conj`,
  `rect` and `uniq` over Complex values and gives the same answers.
- **Robustness: wires are deduplicated** (see "Wires listed twice" above). The input names every
  wire once, but nothing in the code guaranteed it, and one wire listed from both ends made a
  corner look like an edge light, so `corner`/`top_edge` failed and every method raised a
  `TypeError` (verified on the old code with the new test inputs). The `uniq!` pass costs ~90 µs
  (measured alone on the real wiring; 1,681 short arrays), ~12 % of part 1. Checking
  `include?` before each append was as slow (782 vs. 763 µs for `wiring`) and longer, so the one
  `uniq!` line stays.

Before / after, the old and the new module raced in one benchmark-ips run (2026-12-12, YJIT, real
input; other agents were running, load average 17–22, so provisional):

| | Part 1 | Part 2 |
|---|---|---|
| before | 694 µs | 850 µs |
| after (`uniq!`, Complex) | 776 µs (+12 %) | 956 µs (+12 %) |

`rake 'bench[6]'` right after (load average ~15): part 1 763 µs (naive 1.45 ms), part 2 945 µs
(naive 1.48 ms). Lines in `day06.rb`: 153 before, 154 after (the 4-tuple constant and three
helpers became one constant and `orient`; plus the `uniq!` lines and comments).

## Tests

`bundle exec rake test TEST=test/day06_test.rb` (13 tests, ~310 assertions). The tests run for the
naive and the optimised version:

- the puzzle example: middle `6`, light `7` → `12,22`, and also all 9 lights of the example
  (positions computed from the picture in the puzzle: row r and column c → `r + 10, c + 20`);
- the real anchors do not fit the example (lights 1 and 3 are neighbours, the anchors put them far
  apart) → `nil`;
- larger grids 3, 5, 9, 41 and a single light (`"5-"` → `5`);
- no middle: 2 × 2 and 4 × 4 grids, empty input, 3 lights (not a square) → `nil`;
- missing target, missing anchor, empty input → `nil`;
- anchors at twice the distance (no orientation fits) → `nil`;
- anchors on one line (the left column): a target on the line has an answer, a target off it
  `nil`;
- empty lines and `\r\n`;
- wires listed twice: the example with every wire also written from its other end, the example
  twice, and every line's first wire repeated (`7-8,8`), plus a random 9 × 9 grid with every wire
  from both ends: middle `6` / light `7` → `12,22` / the true middle (both versions);
- **60 random grids** (`Random.new(2026)`, sides 3–15, odd and even): the generator builds a grid
  from random IDs, writes each wire once from a random end and shuffles the lines. The anchors get
  coordinates from a random orientation out of the 8 and a random offset. Both versions must return the
  position and the middle that the generator knows (not just agree with each other, because they
  share `layout` and `place`). The generator skips anchors on one line (`redo`).
- A check that the tests guard something (verified on the final code): a broken walk (returning
  the corner) fails 4 tests, `ORIENTATIONS` without flips 5 tests (checked with the matrices
  before 2026-12-12; re-checked with the Complex orientations on 2026-12-12: `product([false])`
  fails 6 of the 13 tests).

`test/answers_test.rb` checks both parts on the real input against the accepted answers in
`data/answers.txt`.

## Profiling

The profile and memory numbers below are from 2026-12-09, before the `uniq!` pass and the Complex
spots (the `uniq!` pass allocates little; its cost is in the review above).

`bundle exec rake 'profile[6]'`, stackprof (wall clock, printed via
`bundle exec stackprof tmp/stackprof-06-partP.dump --text`):

- **Part 1:** `String#split` 40 % of self time (62 % in total), the body of `wiring` 20 %,
  `String#each_line` 11 %, `String#to_i` 8 %, GC 19 %. Walking the diagonal ~1 %.
- **Part 2:** `String#split` 31 %, `wiring` 15 %, `each_line` 9 %, `to_i` 7 %, `layout`
  16 % in total (of which `Array#find` 12 %), GC 20 %.

memory_profiler (one run, nothing is retained, retained 0 B):

| Version | allocated | objects | of which |
|---|---|---|---|
| `part_one` | 773 kB | 11,349 | 8,054 `String`, 3,293 `Array` |
| `part_two` | 799 kB | 11,436 | 8,056 `String`, 3,375 `Array` |
| `part_one_naive` | 1,067 kB | 16,057 | 9,623 `String`, 6,431 `Array` |
| `part_two_naive` | 1,175 kB | 17,813 | 9,625 `String`, 8,182 `Array` (+ hash of positions) |

The profile and memory of the fast version are from the final code, the naive rows from after the
return to the original parser. The strings are the lines and the numbers from `split`, the arrays
are the neighbour lists (1,681) and the pairs from `split("-", 2)` (1,569). GC takes a fifth of the
time precisely because of these short-lived strings.

## Differences from the Rust version

- The Ruby version handles only a **square** grid (the puzzle promises one); Rust lays out any
  rectangle of at least 2 × 2 and checks the whole layout.
- On an input that is not a grid but has a square number of lights, the Ruby version ends with an
  exception instead of `nil` (verified: a path of 9 lights gives a `TypeError` in all four
  methods). Rust rejects such input. We deliberately
  left out validation; the puzzle guarantees a grid.
- Anchors on one line: Rust always returns `None`, Ruby returns an answer if the orientation does
  not affect it (the target lies on the same line).
- Rust computes the orientation matrix directly (`T · D⁻¹`), Ruby tries all 8; that is 17 µs
  including finding the positions, and it reads better.

## ActiveSupport

The solution does not use ActiveSupport. We tried `line.blank?` instead of `line.strip.empty?`
in `wiring` (2026-12-09, the 1,569 lines of the real input): 66 µs vs. 43 µs, i.e. 1.5× slower,
which is +3.5 % of the whole of part 1. Readability improves only marginally, so rejected. `blank?`
also runs a regular expression over the string because of Unicode whitespace.

## Spinel

- **Numbers:** IDs ≤ 2026, coordinates in the tens, no intermediate result comes close to 2⁶³.
  No risk of bignums or Int64 overflow.
- An array indexed by ID (`graph[id] ||= []`) with gaps (`nil`) and `compact`; `Integer.sqrt`.
- Destructuring of parameters in a method definition: `def orient(spot, (rotation, flip))`
  (until 2026-12-12 `def turn((a, b, c, d), (x, y))`). Spinel handles it.
- `Complex` (`1i` literals, `conj`, `rect`, `uniq` over Complex values): compiled and checked
  against CRuby on 2026-12-12 (real input, example, and the real input with every wire from both
  ends).
- `&.`, `or return`, endless `def`.
- Only the naive version: `Hash.new { |hash, light| hash[light] = [] }` (a default block). Whether
  Spinel supports it needs checking; the fast version does not need it. No regex is used anywhere.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes, and the binary gives the same answers
as CRuby (on the real input and on the examples). So the concerns in the section above did not
materialise for this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
