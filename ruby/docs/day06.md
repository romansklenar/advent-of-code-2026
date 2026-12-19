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

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)),
from the Go port: the row-by-row layout plus a full grid check, then the 8 orientations for part
two.

- **Wiring in a Hash** (`{ light => [wired lights] }`) instead of an Array indexed by light ID:
  dense arrays only where the puzzle bounds the domain, and nothing bounds the IDs.
- **Layout row by row** into one list (cell `row * side + col`): the top row from the first light
  with two wires, each next one the first unplaced neighbour with at most three wires; below,
  the first unplaced neighbour of the light above. Part one reads the middle cell; the diagonal
  walk is gone.
- **Full grid check:** n² lights and 2n(n − 1) wires, and every wire joins two neighbouring cells
  of the layout; otherwise `ArgumentError`. Malformed lines too: a line without wires (`5-`), an ID
  that is not a number, a light wired to itself. Before, such input gave nil or a guess. Empty
  input is nil, an even side has no middle (nil), wires listed twice are still fine.
- **Naive versions removed:** they shared `layout` with the optimised ones, so they were no
  independent check; the tests check the layout against randomly drawn grids instead.

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 0.76 → 1.9 ms, part 2 0.92 → 2.1 ms (the Hash and the check).

## Best variant

`part_one_best` / `part_two_best` (and `locate_best` for the tests' own anchors) bring back the
optimised code from before the shared reference, in `Day06::Best`: the wiring as an Array indexed by
light ID, part one by walking the diagonal from a corner to the middle, part two by laying out the
rows and finding each anchor in them. It keeps that code's **narrower contract**: it trusts the
input to be a square grid. There is no full grid check, and IDs are read with `to_i`, so a wiring
that is not a grid (or a malformed line) gives nil or a guess instead of an `ArgumentError`. Most of
the gain is what the reference added (the Hash, the check and the full layout for part one), so a
checked best would give much of it back (not measured). `test_rejects_wirings_that_are_not_a_grid` therefore leaves it out (`best: false`); every
other test, the benchmarks, the Spinel entries and the answers check run it.

Measured 2026-12-19: our own warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on the real input, load average 3.8–4.9 with other agents running, so provisional. Part 1 1.94 → 0.76 ms (2.5×), part 2 2.11 → 0.90 ms (2.3×).

## The Ruby solution

*This section describes the current code; the removed diagonal walk and Array-by-ID wiring are summarised under the optimisations below.*

**Wiring** (`wiring`, `wire`): a Hash `{ light => [wired lights] }` from the `ID-ID,ID,…` lines,
both ways round. `split("-", 2)` separates the light from its list, `Integer(…, 10)` rejects an
ID that is not a number, and `wire` skips a wire it already has, so a wire listed from both ends,
or twice in one list, counts once (since 2026-12-12; before, any of these broke every method with
a `TypeError`). A line without wires and a light wired to itself raise `ArgumentError`.

**Grid layout** (`layout`, `next_light`). Corners have 2 wires, edge lights 3 and inner ones 4.
`side_of` first requires n² lights and 2n(n − 1) wires. The top row starts at the first corner:
each next light is the first unplaced neighbour with at most three wires. Then a nice property
holds: once all rows above a light and its neighbours in the row are placed, it has exactly one
unplaced neighbour left, and that is the light below it. So every later cell is the first
unplaced neighbour of the light one row up, and the grid is one list, cell `row * side + col`.
`check` then proves that every wire joins two neighbouring cells; a wiring where a choice mattered,
or any other non-grid, is an `ArgumentError`, never a guess.

**Part 1** reads the middle cell, `grid[grid.size / 2]`, when the side is odd; an even side has no
middle (`nil`), and so has empty input.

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

`part_two(input)` calls `locate(input, ANCHORS, TARGET)` (anchors as `{ light => Complex }`),
which maps every light to its spot from the layout. The tests call `locate` with the anchors from
the example, so the `part_two(input)` interface stays the same as on the other days.

**Complexity:** parsing O(input length), layout O(lights × wires per light), check O(wires),
orientation O(1) (8 orientations × 3 anchors). Memory O(lights + wires).

There is no naive version since 2026-12-19: the old `part_one_naive` / `part_two_naive` shared
`layout` and `place` with the optimised ones, so they were no independent check. The tests check
against the known truth from a generator instead (see Tests).

## Optimisations and measurements

Ruby 4.0.10, YJIT, benchmark-ips, real input. Measured on 2026-12-09 on a busy machine (load
average ≈ 3–5), on the version before the shared reference: wiring as an Array indexed by light
ID, part 1 by walking the diagonal, part 2 by the full layout and 4 × `Array#index`.

| Version | Part 1 | Part 2 |
|---|---|---|
| naive (`split("-")` + `split(",")`, `Hash`, full layout, hash of all positions) | 1.11 ms | 1.22 ms |
| optimised 2026-12-09 (array indexed by ID, walking the diagonal / 4 × `index`) | 622 µs | 754 µs |
| speed-up | 1.79× | 1.62× |

Since 2026-12-19 (Hash wiring, row-by-row layout for both parts, full grid check) part 1 takes
about 1.9 ms and part 2 2.1 ms (see above).

Breakdown of the 2026-12-09 version (microbenchmark, one shared run, load average ≈ 4.5):

| Step | Variant | Time |
|---|---|---|
| parsing | `each_line` + `split("-", 2)` + `split(",") { }`, array indexed by ID | 630 µs |
| | the same code, but `Hash.new { [] }` instead of the array | 764 µs |
| | naive: `strip.split("-")` + `split(",")` + Hash | 988 µs |
| | regex `split(/[-,]/).map(&:to_i)` + Hash | 1,460 µs |
| middle | walking the diagonal | 7 µs |
| | full layout | 126 µs |
| layout | array of flags `placed[id]` | 126 µs |
| | `Set` of placed lights | 169 µs |
| | layout over a `Hash` graph | 164 µs |
| | 2 × BFS from two adjacent corners (coordinates from `x + y` and `n − 1 − x + y`) | 220 µs |
| positions of 4 lights | `rows.index { include? }` + `row.index` | 11 µs |
| | hash of the positions of all lights | 98 µs |

Why:
- **Parsing is almost all of the time** (then ≈ 97 % of part 1, ≈ 80 % of part 2): every number
  is a new `String` from `split` followed by a conversion. Reading the numbers alone cost about
  half of it, building the neighbour lists the other half.
- **An array indexed by ID instead of a `Hash`** was 17 % faster with the same parser code, but
  sized by the largest ID. The shared reference uses a Hash, since nothing in the puzzle bounds
  the IDs.
- **The regex is the slowest parser:** `split(/[-,]/)` runs a regular expression and allocates a
  `MatchData` per line. Rejected even for the naive version.
- **Walking the diagonal (removed 2026-12-19).** From the corner, the two neighbours of the
  current diagonal light that are not neighbours of the previous one lead forward, and their
  other common neighbour is the next diagonal light; after `side / 2` steps one stands in the
  middle. It saved ~120 µs in part 1 over the full layout. The shared reference lays out the grid
  row by row for both parts and checks it, so the walk went.
- **An array of flags instead of a `Set`** (−25 % for the layout): an index instead of hashing.
  Since 2026-12-19 `placed` is a Hash too, for the same reason as the wiring.

Rejected:
- **`tr("\n", "-").split("-").each_slice(2)`** (~6 % faster): it alternates ID and list, so an
  empty line or a line without a dash would break it.
- **2 × BFS** for the coordinates (220 µs): an elegant formula, but it walks the whole graph twice
  and needs to pick an *adjacent* corner (for the opposite one `d₁ + d₂` is constant and the
  formula does not work). Laying out row by row is faster and simpler.
- **`map!(&:to_i)` + `concat`** and **`tr` + a single `split`**: slower.

### Readability and robustness review (2026-12-12)

The user's rule since 2026-12-12: readability mostly outweighs speed. Two changes:

- **Orientations as Complex numbers** instead of `ORIENTATIONS` as 4-tuples `[a, b, c, d]` of a
  matrix plus the helpers `turn`, `add` and `subtract` over `[x, y]` pairs. A spot is `x + yi`,
  so the shift is a plain `-` and `+`, and `orient` is one line that says "flip, then rotate".
  `place` alone: 7.6 µs vs. 5.9 µs with matrices (same run), i.e. ~2 µs slower, which does not
  matter. Spinel compiles `1i`, `conj`, `rect` and `uniq` over Complex values and gives the same
  answers.
- **Robustness: wires are deduplicated.** One wire listed from both ends made a corner look like
  an edge light, and every method raised a `TypeError`. The dedup then cost ~12 % of part 1
  (a `uniq!` pass; today `wire` checks `include?` before appending).

## Tests

*Since 2026-12-19: `test_rejects_wirings_that_are_not_a_grid` (malformed lines, wrong counts, a wire across); the naive versions and the one-light grid are gone; the random-grid test checks `locate` against the drawn grid.*

`bundle exec rake test TEST=test/day06_test.rb`:

- the puzzle example: middle `6`, light `7` → `12,22`, and also all 9 lights of the example
  (positions computed from the picture in the puzzle: row r and column c → `r + 10, c + 20`);
- the real anchors do not fit the example (lights 1 and 3 are neighbours, the anchors put them far
  apart) → `nil`;
- random grids of several odd sides, small and large: the middle the generator knows;
- no middle: 2 × 2 and 4 × 4 grids, empty or blank input → `nil`;
- not a grid → `ArgumentError`: malformed lines (`5-`, `5`, `1-2,`, `1-x`, `1-1`), a path, one
  wire too many or too few, two separate squares, a 3 × 3 grid plus a wire across;
- missing target, missing anchor, empty input → `nil`;
- anchors at twice the distance (no orientation fits) → `nil`;
- anchors on one line (the left column): a target on the line has an answer, a target off it
  `nil`;
- blank lines, spaces and `\r\n`;
- wires listed twice: the example with every wire also written from its other end, the example
  twice, and every line's first wire repeated (`7-8,8`), plus a random 9 × 9 grid with every wire
  from both ends;
- **60 random grids** (`Random.new(2026)`, sides 3–15, odd and even): the generator builds a grid
  from random IDs, writes each wire once from a random end and shuffles the lines. The anchors get
  coordinates from a random orientation out of the 8 and a random offset; `locate` must return the
  position, and part one the middle, that the generator knows. The generator skips anchors on one
  line (`redo`).

`test/answers_test.rb` checks both parts on the real input against the accepted answers in
`data/answers.txt`.

## Profiling

The last profile is from 2026-12-09, on the Array-by-ID version: `String#split` 40 % of self time
in part 1 (62 % in total), the body of `wiring` 20 %, GC about a fifth, because of the many
short-lived strings from `split` (every line and every number). Allocations were a string per
number and an array per light; nothing was retained.

## Differences from the Rust version

- The Ruby version handles only a **square** grid (the puzzle promises one); Rust lays out any
  rectangle of at least 2 × 2. Both check the whole layout and reject a wiring that is not a grid
  (Ruby since 2026-12-19, with `ArgumentError`).
- Anchors on one line: Rust always returns `None`, Ruby returns an answer if the orientation does
  not affect it (the target lies on the same line).
- Rust computes the orientation matrix directly (`T · D⁻¹`), Ruby tries all 8, which costs
  microseconds and reads better.

## ActiveSupport

The solution does not use ActiveSupport. We tried `line.blank?` instead of `line.strip.empty?`
in the old `wiring` (2026-12-09): 1.5× slower for that check, +3.5 % of the whole of part 1, and
it runs a regular expression because of Unicode whitespace. Rejected.

## Spinel

- **Numbers:** IDs and coordinates are small, no intermediate result comes close to 2⁶³.
  No risk of bignums or Int64 overflow.
- Hashes keyed by light ID, `Integer.sqrt`, `Integer(…, 10)`, `each_with_index.to_h`.
- Destructuring of parameters in a method definition: `def orient(spot, (rotation, flip))`
  (until 2026-12-12 `def turn((a, b, c, d), (x, y))`). Spinel handles it.
- `Complex` (`1i` literals, `conj`, `rect`, `abs2`, `uniq` over Complex values): `conj`, `rect`
  and `uniq` compiled and checked against CRuby on 2026-12-12 (real input, example, and the real
  input with every wire from both ends).
- `or return`, `or raise`, endless `def`. No regex is used anywhere.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another) are
in [`docs/benchmarks.md`](../../docs/benchmarks.md), including a comparison with Rust.

Those numbers predate the shared reference algorithm of 2026-12-19 (see above), so they describe
removed code where the two differ.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes, and the binary gives the same answers
as CRuby (on the real input and on the examples). So the concerns in the section above did not
materialise for this code. Measurements of CRuby + YJIT vs. Spinel: [`spinel.md`](spinel.md).
