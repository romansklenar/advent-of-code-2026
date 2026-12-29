# Day 6: Obscured Airfield (Ruby)

Solution: [`lib/advent_of_code/day06.rb`](../lib/advent_of_code/day06.rb) · tests:
[`test/day06_test.rb`](../test/day06_test.rb) · benchmark: [`bench/day06.rb`](../bench/day06.rb) · other
languages: [Rust](../../rust/docs/day06.md), [Go](../../go/docs/day06.md),
[Swift](../../swift/docs/day06.md), [Kotlin](../../kotlin/docs/day06.md),
[Python](../../python/docs/day06.md), [Elixir](../../elixir/docs/day06.md),
[Elm](../../elm/docs/day06.md), [Rattle](../../rattle/docs/day06.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The lights form a square grid and each one is wired to its horizontal and vertical neighbours.
The input is scrambled: the line `A-B,C,…` says that light `A` is connected to lights `B`, `C`, …
The wires work both ways; neither the order of the lines nor the IDs reveal anything, and some
lights appear only in the lists of others.

- **Part 1:** the ID of the light in the middle of the grid.
- **Part 2:** the grid may be rotated and flipped (8 ways). The puzzle fixes the coordinates of
  lights `1`, `2` and `3`, and with them the orientation and the offset; the answer is where light
  `2026` lands, as `x,y`.

Contract (the shared reference, 2026-12-19): the wiring must be exactly an n × n grid, otherwise
`ArgumentError`; so must malformed lines (no wires, a non-numeric ID, a light wired to itself). A
wire listed from both ends or twice counts once (since 2026-12-12). nil: empty input, an even side
(no middle), a missing anchor or target, anchors that fit no orientation, or anchors on one line
when the target's spot depends on the choice (as in Rust's reference; its best variant always returns `None` there).

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)), from the Go port.
The wiring is a Hash, since nothing bounds the IDs. Corners have 2 wires, edge lights 3: the top
row runs from a corner along the edge, and every later cell is the only unplaced neighbour of the
light above it, so the grid is one list, row by row. A full check (n² lights, 2n(n − 1) wires,
every wire between neighbouring cells) turns any choice that mattered into an `ArgumentError`
instead of a wrong answer. Part one reads the middle cell.

Part two: a spot is the Complex number `x + yi` (an idea from an external solution, 2026-12-12). A
quarter turn multiplies by `i` and a flip is the conjugate, so the 8 orientations are 4 rotations
with or without a flip. An orientation fits when it moves all three anchors by the same shift; the
target moves with it.

Complexity: O(lights × wires per light) for the layout, O(wires) for the check, 8 × 3 for the
orientation. Memory O(lights + wires).

## Best variant

`part_one_best` / `part_two_best` (and `locate_best` for the tests' own anchors), in `Day06::Best`:
the code from before the shared reference. The wiring is an Array indexed by light ID, part one
walks the diagonal from a corner to the middle (the two neighbours of a diagonal light that are not
neighbours of the previous one share the next diagonal light), part two lays out the rows and finds
each anchor in them. It keeps that code's **narrower contract**: it trusts the input to be a grid
(no full check, IDs read with `to_i`), so a non-grid gives nil or a guess; the grid-check test
leaves it out (`best: false`). Most of its gain is what the reference added (the Hash, the check,
the full layout for part one), so a checked best would give much of it back (not measured).

Measured 2026-12-19, our own warm loop (median per call) under CRuby + YJIT, best and reference
alternating in one process on the real input, load average 3.8–4.9, so provisional: part 1 1.94 →
0.76 ms (2.5×), part 2 2.11 → 0.90 ms (2.3×).

## Naive version

None since 2026-12-19: the old naive versions shared the layout and `place` with the others, so
they checked nothing independent. The tests compare against grids drawn by a generator instead.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | – | 4.54 ms | 2.03 ms |
| 2 | – | 5.05 ms | 2.21 ms |

There is no naive twin; the best variant is 2.2× and 2.3× faster than the reference.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT, benchmark-ips, real input, 2026-12-09, load average ≈ 3–5, on the code that is
now the best variant:

| Version | Part 1 | Part 2 |
|---|---|---|
| naive then (`split` + `split`, `Hash`, full layout, hash of all positions) | 1.11 ms | 1.22 ms |
| 2026-12-09 (array indexed by ID, diagonal walk / 4 × `index`) | 622 µs | 754 µs |

The shared reference (Hash, layout for both parts, full check) went to 1.9 ms and 2.1 ms (our own
warm loop, load average 3.4–4.2).

Breakdown of the 2026-12-09 version (one shared run, load average ≈ 4.5):

| Step | Variant | Time |
|---|---|---|
| parsing | `each_line` + `split("-", 2)` + `split(",") { }`, array indexed by ID | 630 µs |
| | the same with `Hash.new { [] }` | 764 µs |
| | `strip.split("-")` + `split(",")` + Hash | 988 µs |
| | regex `split(/[-,]/).map(&:to_i)` + Hash | 1,460 µs |
| middle | walking the diagonal | 7 µs |
| | full layout | 126 µs |
| layout | array of flags `placed[id]` | 126 µs |
| | `Set` of placed lights | 169 µs |
| | layout over a `Hash` graph | 164 µs |
| | 2 × BFS from two adjacent corners | 220 µs |
| positions of 4 lights | `rows.index { include? }` + `row.index` | 11 µs |
| | hash of the positions of all lights | 98 µs |

Parsing is almost all of the time (a `String` per number from `split`); profiles showed `split`
and the GC of its short-lived strings on top.

Rejected:
- **`tr("\n", "-").split("-").each_slice(2)`** (~6 % faster): breaks on an empty line or a line
  without a dash.
- **2 × BFS** for the coordinates: walks the graph twice and needs an *adjacent* corner.
- **`map!(&:to_i)` + `concat`**, **`tr` + one `split`**: slower.
- **Orientation matrices** (4-tuples with `turn`/`add`/`subtract`): replaced by Complex numbers
  for readability on 2026-12-12; `place` 7.6 vs. 5.9 µs, which does not matter.
- **`line.blank?`** (ActiveSupport) instead of `strip.empty?`: 1.5× slower for the check, +3.5 %
  of part 1.

## Tests

`test/day06_test.rb`: the example (all nine lights against the drawing), the real anchors on the
example (nil), random grids of odd and even sides (the generator knows the middle), non-grids and
malformed lines (`ArgumentError`, not for the best variant), missing lights, anchors that fit no
orientation or lie on one line, blank lines and `\r\n`, wires listed twice, and 60 random grids
(`Random.new(2026)`) under a random orientation and offset, where `locate` must find the spot the
generator knows.

## Spinel

Compiles and gives CRuby's answers (2026-12-09; the Complex version checked again on 2026-12-12,
also with every wire from both ends). IDs and coordinates stay small. Destructured parameters (`def
orient(spot, (rotation, flip))`) and `Complex` (`1i`, `conj`, `rect`, `uniq`) work. Checked again on
the current code in the 2026-12-19 run of [`../../docs/benchmarks.md`](../../docs/benchmarks.md),
which checks the answers.
