# Day 2: Fulminating Farmland (Ruby)

Solution: [`lib/advent_of_code/day02.rb`](../lib/advent_of_code/day02.rb) · tests:
[`test/day02_test.rb`](../test/day02_test.rb) · benchmark: [`bench/day02.rb`](../bench/day02.rb) · other
languages: [Rust](../../rust/docs/day02.md), [Go](../../go/docs/day02.md),
[Swift](../../swift/docs/day02.md), [Kotlin](../../kotlin/docs/day02.md),
[Python](../../python/docs/day02.md), [Elixir](../../elixir/docs/day02.md),
[Elm](../../elm/docs/day02.md), [Rattle](../../rattle/docs/day02.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The points on a track repeat forever in a cycle of six colours `r o y g b v`. A robot stands on the
first (red) point. The program is one line of letters, and each letter sends the robot forward to the
nearest next point of that colour: 1–5 steps, or a whole lap (6) when it is the same colour it stands
on.

- **Part 1:** how far the robot travels with the program.
- **Part 2:** we may reorder the letters. At each step the robot takes the remaining letter that
  moves it furthest. How far does it travel now?

Contract: whitespace anywhere is ignored; any other letter than the six colours (say `R`) raises
`ArgumentError`. An empty program travels 0.

## Algorithm

**Part 1:** the robot only moves forward, so the distance is the index of the point where it ends:
6 × laps + the colour of the last letter (r = 0 … v = 5). A lap starts whenever the next colour is
not further along the cycle than the current one. The letters become numbers 0–5 in C
(`tr` + `bytes`), so the loop only compares small integers.

**Part 2, a closed formula:** the greedy robot first uses up every red (a full lap each), then
walks backwards round the cycle, v b g y o, using up each colour: part 2 is part 1 of the program
sorted into `rvbgyo`. Counted that way, every letter starts a lap except the first one after the
reds, and the robot ends on the lowest non-red colour c in the program:

> **result = 6 · (n − 1) + c**, or **6 · n** when the program contains only reds (or is empty).

Complexity: both parts O(n), memory O(n) for the program without whitespace. Every port shares
this algorithm ([`../../docs/algorithms.md`](../../docs/algorithms.md)).

## Best variant

None: the reference is the best; the shared reference changed one line of the code.

## Naive version

`part_one_naive` adds up the distance between neighbouring letters (`each_cons(2)`);
`part_two_naive` simulates the greedy rule over the letters left (`tally`, `max_by`). The tests also
check part two against part one of the program sorted into `rvbgyo` (an idea from another solver,
ukdave).

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 339.2 µs | 24.1 µs | – |
| 2 | 1.13 ms | 2.3 µs | – |

The reference is 14× faster than the naive version in part 1 and about 490× in part 2 (on the Mac
13.5× and ≈ 320×).

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Ruby 4.0.10, YJIT on, benchmark-ips, real input, 2026-12-09, load average ≈ 5–7 (preliminary;
the ratios within one run hold).

| Part | Version | Time | |
|---|---|---|---|
| 1 | naive: `each_cons(2)` + `distance` | 134 µs | |
| 1 | `tr` + `bytes` + lap counting | 9.9 µs | 13.5× faster |
| 2 | naive: simulation over `tally` | 460 µs | |
| 2 | formula + `include?` | 1.45 µs | ≈ 320× faster |

Reading the program (delete whitespace + letter check) alone takes 1.33 µs, so part 2 is
practically just reading the input.

Part 1 variants (whole call):

| Variant | Time | Note |
|---|---|---|
| stepping point by point (`loop` + `position % 6`) | 238 µs | |
| `each_char.sum` + `distance` (`COLORS.index`) | 97 µs | |
| naive `each_cons(2).sum` | 131 µs | an array per pair |
| regex for laps `scan(/(?=.)r?o?y?g?b?v?/)` | 76 µs | rejected |
| `each_byte` with a block + byte → colour table, lap counting | 23 µs | rejected |
| **`tr` + `bytes` + `Array#each`** (kept) | **9.8 µs** | |
| `while` + `getbyte` + table | 5.6 µs | rejected for readability, see below |

`each_byte` with a block is a C method calling a Ruby block per byte, while `Array#each` is written
in Ruby since 3.4, so YJIT can compile it with its block (our hypothesis, not checked in YJIT):
building the array in C first pays off.

Part 2 variants (whole call):

| Variant | Time | Note |
|---|---|---|
| naive: simulation, `max_by` over the remaining colours in `tally` | 460 µs | |
| simulation, tries colours from the furthest | 748 µs | `map` + `find` allocate at every step |
| formula, lowest colour via `chars.tally` | 55 µs | a string per letter |
| formula, `delete("r").each_char.min_by` | 49 µs | |
| formula, `delete("r")` + `tr` + `bytes.min` | 5.6 µs | |
| formula, `include?` for each colour | 1.68 µs | |
| **the same, colours as the constant `AFTER_RED`** (kept) | **1.39 µs** | `COLORS.chars.drop(1)` allocated 7 objects per call |
| the same without the letter check | 1.28 µs | rejected |

## Rejected

- **`while` + `getbyte` + a 256-entry table** (`part_one_fast`, 2026-12-09 to 2026-12-12): 1.74×
  faster in the last head-to-head run (10.0 vs. 5.77 µs, load ≈ 9), but a manual index and a table
  to save ~4 µs; removed under the rule that readability mostly outweighs speed (user decision,
  2026-12-12).
- **A regex for laps:** neat (`r?o?y?g?b?v?` greedily matches one lap) but 8× slower.
- **Skipping the letter check:** saves ~0.1–0.4 µs, but invalid input would give a meaningless
  number instead of an error.

## Tests

`test/day02_test.rb`: the examples, short and empty programs, whitespace anywhere, unknown letters
(`ArgumentError`), the sorted-program oracle for part two, **all** programs of length 0–5 (every
branch of the formula) and 200 random programs (`Random.new(2026)`), where the reference must
match the naive version.

## Spinel

Compiles without changes and gives CRuby's answers (2026-12-09, again after the 2026-12-12
readability pass; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers). The largest value
is the result, 6 · n at most, far from Int64 overflow.
