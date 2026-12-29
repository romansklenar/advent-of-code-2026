# Day 6: Obscured Airfield

Solution: [`src/bin/06.rs`](../src/bin/06.rs) · benchmark: [`benches/day06.rs`](../benches/day06.rs) ·
other languages: [Go](../../go/docs/day06.md), [Swift](../../swift/docs/day06.md),
[Kotlin](../../kotlin/docs/day06.md), [Python](../../python/docs/day06.md),
[Elixir](../../elixir/docs/day06.md), [Elm](../../elm/docs/day06.md),
[Ruby](../../ruby/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

Both parts use the reference algorithm every port shares
([`../../docs/algorithms.md`](../../docs/algorithms.md)); the earlier Rust-only version is the best
variant (`best::`, see "Best variant").

## Task

The airfield lights form a square grid; each light is wired to its horizontal and vertical
neighbours. Every input line says "light `A` is wired to lights `B, C, …`"; a wire works both
ways, and neither the line order nor the IDs reveal the layout.

- **Part 1:** the ID of the light in the middle of the grid (the 3 × 3 example: light `6`).
- **Part 2:** the grid may be turned and flipped. Lights `1`, `2` and `3` must land on given
  coordinates; where does light `2026` land? The answer is `x,y` (`Option<String>`). The example
  uses other anchors (in the tests): light `7` lands on `12,22`.

## Input contract (shared with the Go port)

`parse` reads every whitespace-separated word as one line `ID-ID,ID,…`:

- the list after the dash must not be empty, and no item in it may be empty;
- an ID is an unsigned decimal number without a sign, fitting `u64`;
- a light wired to itself is malformed; a wire listed from both ends (or twice) counts once;
- a light with a fifth wire cannot be a grid; an empty input has no answer;
- `n²` lights and exactly `2n(n − 1)` wires, laid out and checked as below, or `None`.

All of these give `None` (the Rust port's one error value).

## Algorithm

**Layout (`layout`), row by row, as in the Go port.** Row 0 starts at a corner (a light with two
wires) and runs along an edge; every later light is the first unplaced neighbour of the light
above it. Then every wire must join two adjacent cells. With `n²` lights each placed once, all
wires adjacent and `2n(n − 1)` wires, the wiring is exactly the grid, whatever was picked "first"
on the way. O(lights).

**Part 1:** for an odd side, the light on the middle cell; an even side has no answer.

**Part 2 (`locate`), the 8 orientations.** Each cell becomes the point `(column, row)`. For each
of the 8 turns and flips of the square, the first anchor fixes the shift and the other two must
land on their points. Several fitting orientations must agree on the target (they do when the
target lies on the line of collinear anchors); two different answers, no fit, a missing light or
an overflow give `None`. Scale 1 only: the puzzle talks about turning and flipping, so a skewed or
scaled placement has no answer. Everything fits `i64` with checked additions.

**Naive twins** (`part_one_naive`, `part_two_naive`, via `layout_naive`): the same contract and the
same `middle`/`locate`, a different layout: two breadth-first searches from two corners give each
light's row and column. The two layouts may pick different corners, so the tests also check that
`middle` and `locate` do not depend on the orientation of the layout.

## Best variant (`best::part_one_best`, `best::part_two_best`)

The earlier optimised version (`git show 90e72ff:rust/docs/day06.md` for its notes):

- a byte-by-byte parser into a flat `[u32; 4]` adjacency, with `DenseIndex` (IDs up to 2²⁰ in a
  `Vec`) and an `FxHashMap` fallback for larger IDs;
- part one walks one diagonal from a corner (`n − 1` steps must end at a corner) and takes the
  light halfway;
- part two lays the grid out like a zipper (`Grid::unfold`: rows 0 and 1 together, then row by
  row, then a full degree and wire check) and solves the orientation as `M = T · D⁻¹` in `i128`
  (`transform`) instead of trying all eight.

The reference restrictions (default hash map, no dense arrays for an unbounded domain, no
`i128`) do not apply to it. Where it differs from the reference:

- input contract (the old Rust one): lines split on `\n`/`\r` only and no spaces; an empty list
  (`5-`) and empty items (`6-9,,8`) are allowed; a repeated wire is counted twice, so it usually
  gives a fifth wire and `None` (the reference counts it once);
- part one checks the grid only along the diagonal, not every wire, so it expects a well-formed
  odd square grid;
- part two also unfolds rectangles, and collinear anchors are always `None` (the reference
  answers when the target lies on their line).

`best::tests` check the example, malformed and broken grids, part-two edge cases, and agreement
with the reference on generated grids (IDs in all three index ranges, all 8 orientations).

## Tests

`cargo test --bin 06`: the example (both parts), a 5 × 5 grid, generated square grids with random
IDs, orientations and line order against the generator and the naive twin, even and non-square
grids, malformed input, broken grids, and part-two edge cases (collinear, repeated, scaled or
skewed anchors, overflow).

## Benchmark

`cargo bench --bench day06` checks naive == reference == best on the input, then times
`part_one_naive`, `part_one`, `best::part_one_best`, `part_two_naive`, `part_two` and
`best::part_two_best` (part two only on the real input; the example does not fit the real
anchors). `--quick` on 2026-12-19, real input, load average about 4 (other agents
were building):

| Function | best (measured before the rewrite) | reference |
|---|---|---|
| `part_one` | 27.7 µs | 208 µs |
| `part_two` | 35.4 µs | 208 µs |
| `part_one_naive` / `part_two_naive` | 180 / 168 µs | 913 / 924 µs |

A rough `--quick` re-run of all three (load average about 5–7) kept the order: the best variant
about 7× faster than the reference in part one and 5× in part two.

Almost all of the reference's time is building the graph: every ID goes through the default
`HashMap` (SipHash) about three times, and each light gets its own neighbour `Vec`. Giving each
`Vec` a capacity of 4 up front changed nothing measurable (203 vs. 208 µs), so it was not kept.
The naive twins are slower again because of the hash sets and two breadth-first searches over maps.

## History (earlier Rust versions)

Criterion medians on the real input from the sequential re-measurement of 2026-12-08:

| Version | `part_one` | `part_two` |
|---|---|---|
| first version (std `HashMap`, 4 × BFS / 2 × BFS + 8 matrices) | 276 µs | 256 µs |
| byte parser + dense ID index, diagonal walk / zip unfolding + matrix solve (now `best::`) | 42 µs | 55 µs |

Steps in between: a dense `Vec` instead of the std `HashMap` from ID to node was the biggest gain
(parsing about 205 → 78 µs); `FxHashMap` for IDs above 2²⁰; dropping the duplicate-wire check
saved about 10 µs but made a repeated wire a rejection; the diagonal walk found the middle in
about 1 µs instead of 47 µs for four BFS.

## Result

The accepted answers are in the gitignored `data/answers.txt`; `tests/answers.rs` re-checks them.
