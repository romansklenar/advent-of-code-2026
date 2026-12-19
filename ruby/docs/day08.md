# Day 8: Word Pass (Ruby)

Solution: [`lib/advent_of_code/day08.rb`](../lib/advent_of_code/day08.rb) ·
tests: [`test/day08_test.rb`](../test/day08_test.rb) · benchmark: [`bench/day08.rb`](../bench/day08.rb) ·
Rust version: [`rust/docs/day08.md`](../../rust/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input has three lines: a short string of letters (the *seed*), the start of the password
(counted from 1) and its length. The string grows in steps: step `n` (from 1) takes `n` letters
starting at the `n`-th letter, reverses them and appends them to the end. The password is a
slice of the string grown this way. Part 1: the password at the given position (for us around
the 1,240th letter). Part 2: the same, only the start is 10¹⁴ letters further. The string
would be a hundred terabytes long there, so it cannot be built.

## The Ruby solution

From here on positions are counted from 0. After the seed (`s` letters), step `k + 1` appends
*block* `k` of `k + 1` letters, and the letter at offset `j` in the block is a copy of position
`2k − j`. Block `k` starts after `1 + 2 + … + k = k(k + 1)/2` appended letters (a triangular
number, `triangle`), so the block of the `q`-th appended letter is the largest `k` with
`k(k + 1)/2 ≤ q`. That is the same as `(2k + 1)² ≤ 8q + 1`, and `Integer.sqrt` computes it
exactly, without rounding:

```ruby
def block_of(appended) = (Integer.sqrt((8 * appended) + 1) - 1) / 2
```

So we can trace every letter back to the seed. One jump takes roughly the square root of the
position (`p ≈ k²/2` jumps to `≤ 2k`), so even from 10¹⁴ five to six jumps are enough.

**Final version (both parts), since 2026-12-12:** every letter of the window is traced back
to the seed on its own (`password` maps the window's positions through `letter_at`):

```ruby
def letter_at(seed, position)
  while position >= seed.size
    appended = position - seed.size
    block = block_of(appended)
    position = (2 * block) - (appended - triangle(block))
  end
  seed[position]
end
```

Until 2026-12-12 the final version traced the window in *runs* (`text` / `copied_run`, see
[the revision section](#readability-and-robustness-revision-2026-12-12) and the history
below): a run of the window that lies within one block is a reversed copy of an equally long
run somewhat earlier, so one square root per run was enough. It was 2.4–2.8× faster on the
real puzzle, but that is ~2 µs, and it was the harder code to follow; it was removed for
readability.

**Input:** one regular expression for all three lines (`INPUT`). The `\s+` between them also
swallows blank lines and `\r\n`. A start of `0` or a missing line ends with `ArgumentError`.

**Seed of length 1:** step 2 would need the 2nd and 3rd letters of a string that has only 2.
So only the first two letters exist, and a longer window returns `nil` (`traceable?`). For a
seed of length ≥ 2 every step always has its letters available (`2n − 1 ≤ s + (n − 1)n/2`
holds for all `n` when `s ≥ 2`).

**Naive versions** (independent cross-checks):
- `part_one_naive` really builds the string (`grown`: `text << text[step - 1, step].reverse`
  until it is long enough) and cuts out the window. For our input that is 50 steps and 1,283
  letters.
- `part_two_naive`: building is not possible. My first version for part 2 traced each letter
  separately (`letter_at`), which is now the main version, so a naive twin identical to it would
  check nothing. Since 2026-12-12 `part_two_naive` traces each letter too, but finds the block
  by **binary search** over the triangular numbers (`letter_by_search`, `Range#bsearch`)
  instead of the `Integer.sqrt` formula. The search range is capped at `2^(bits/2 + 1)`
  (a block number has about half the bits of the position): with the plain range
  `0..appended` the first probe computes `triangle(5·10¹³)` ≈ 10²⁷, which CRuby handles as a
  Bignum but the Spinel binary stops with `integer overflow in * (RangeError)`.
  Strictly speaking this is not a "first version"; it is the most independent check that
  still runs at 10¹⁴.

**Complexity:** building is O(`start + length`) in time and memory. Tracing by letters
O(`length · log log start`) (the removed tracing by runs: O(`runs · log log start + length`)). For a short password
this is practically constant, independent of `start`.

## Optimisations and measurements

**History:** the tables below are from 2026-12-09, when tracing by runs was the final version.
For the current state see the revision section at the end.

Ruby 4.0.10, YJIT on, benchmark-ips, real input (seed of 8 letters, password of 16 letters).
**Preliminary, measured on 2026-12-09 on a busy machine** (load average 4–8, other agents were
working at the same time). The lead will re-measure later, one at a time. Comparing makes sense
mainly between versions from the same run.

| Version | Part 1 | Part 2 |
|---|---|---|
| naive: build the string / trace by letters | 5.65 µs | 3.84 µs |
| **final:** regex + tracing by runs | **1.30 µs** (4.4×) | **1.53 µs** (2.5×) |
| without YJIT (`YJIT=0`): naive / final | 6.70 / 3.61 µs | 9.64 / 4.38 µs |

How we got there (microbenchmarks in `scratchpad`, without `parse` unless stated otherwise):

| Step | Variant | Time |
|---|---|---|
| parse | `"Label: value"` lines into a hash (`split(":", 2)`, `to_h`, `fetch`) | 1.30 µs |
| | three regexes (`input[/Seed: (\w+)/, 1]` …) | 0.56 µs |
| | **one regex for all three lines (final)** | **0.41–0.43 µs** |
| part 1 | build the string (`grown` + `slice`) | 5.9 µs |
| | trace by letters | 2.2–3.0 µs |
| | **trace by runs (final)** | **0.82 µs** |
| part 2 | trace by letters | 4.5 µs |
| | by runs, `text` as a loop over runs with a buffer | 2.18 µs |
| | by runs, recursion with a tail call even for an empty remainder | 1.68 µs |
| | by runs, `block_of` returns a pair `[k, j]` | 1.33 µs |
| | **by runs, without the pair and without the empty call (final)** | **1.05 µs** |
| password of 10,000 letters from 10¹⁴ + 1,238 | by letters / by runs | 1.99 ms / 0.58 ms |
| 16 letters from position 10⁶ | build the string / by runs | 15.5 ms / 0.86 µs |

Why:
- **A better algorithm wins the most.** Building is straightforward and in C (`<<`,
  `reverse`), but even for 1,283 letters it is 7× slower than tracing by runs and grows
  linearly with the start of the password (at 10⁶ already 15 ms). Tracing by runs hardly
  depends on where the password lies.
- **Runs instead of letters:** for 16 letters from 10¹⁴, instead of 89 square roots
  (16 × 5–6 jumps) only 15 are computed (one per run per level). Counted with a temporarily
  wrapped `block_of` with a counter; in part 1 it is 12. On a long password (10,000 letters)
  the gain is 3.4× (6,428 square roots).
- **After tracing got faster, parse was half the time.** A hash via `each_line`/`split`/`to_h`
  allocates arrays and strings for every line. A single `Regexp#match` is one call in C and one
  `MatchData`. In addition, the regex describes the input format readably. Gain ~0.9 µs, i.e.
  ~40 % of part 1.
- **Without the pair `[k, j]`:** memory_profiler showed that most allocations in part 2 were the
  array returned by `block_of` (15 of 31 objects). Now `block_of` returns only `k` and the
  offset is computed via `triangle(k)`. Tracing is ~20 % faster (1.33 → 1.07 µs) and GC in
  stackprof dropped from ~15 % to ~9 %. If anything, it improved readability (two small named
  functions).
- **No empty call:** the first purely recursive version did `run << text(…, 0)` even when
  nothing was left. That made it 25 % slower than the version with special cases.
  `run.size == length ? run : …` solves it with a single condition.
- **Rejected: a loop instead of recursion for the rest of the window.** Surprisingly slower
  (2.18 vs. 1.35 µs): the `+""` buffer and `<<` into it for every run cost more than recursive
  calls, which YJIT compiles. A short recursion also reads better.
- **Rejected: `Math.sqrt(…).to_i` instead of `Integer.sqrt`.** Slower (69 vs. 50 ns for four
  square roots), and a `Float` has only 53 bits of mantissa, so large positions would need a
  ±1 correction.
- **Rejected: build the beginning of the string in advance and trace only down to it.** On a
  long password this would save the lowest levels, where the window falls apart into runs of a
  few letters (hence 58 ns per letter). For a 16-letter password, though, building (~5 µs for
  1,300 letters) would cost more than the whole solution, and a cache between calls would be
  global state, which we do not want for Spinel.

A note on `rake 'solve[8]'`: part 2 shows ~1.3 ms there, part 1 0.015 ms. This is the one-off
YJIT compilation during the first call: the recursive `text` is called often enough in part 2
for YJIT to compile it right in the middle. With `YJIT=0` part 2 takes 0.007 ms. In the
benchmark (after warm-up) this does not show.

## Tests

`bundle exec rake test TEST=test/day08_test.rb` (12 tests, 6,226 checks). Where it makes
sense, they run for both the naive and the optimised version:

- examples from the puzzle: `dceacbed` and `edebcaac`;
- `grown` goes through the intermediate states after steps 1–3 and the whole 71-letter string
  after the 11 steps from the puzzle;
- `letter_at` and `letter_by_search` for every position and `password` for **every** window
  of that string (including empty ones);
- windows from the 1st letter, inside the seed, across the end of the seed, an empty window;
- seed of length 1 (`xx`, then `nil`), a seed of length 2 grows forever;
- blank lines and `\r\n`; bad input (empty, start 0, missing line) → `ArgumentError`
  (deliberately: this is not "no answer exists" but input of a different shape); a length
  with a leading zero (`08`) is read as decimal, not octal;
- 20 random seeds × 50 windows (and letters, by both tracers) against a built string of
  20,000 letters (`Random.new(2026)`);
- 200 random inputs: optimised version == naive version in both parts (`Random.new(8)`);
- far windows (10¹², 10¹⁴ + 1,238 and a window across a block boundary near 10¹⁴) against an
  **independent oracle**: it finds the block with binary search (`bsearch`) over the triangular
  numbers, not with a square root, and jumps until the letter lies in the built beginning
  (100,000 letters). It is the same idea as `part_two_naive`, but written separately in the
  test (its own `block_start`, no cap, lands in a built prefix instead of the seed).

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

Profiled with tracing by runs (before 2026-12-12; not re-profiled since).

`bundle exec rake 'profile[8]'` (stackprof, wall clock; in more detail
`bundle exec stackprof tmp/stackprof-08-partP.dump --text`):

- part 1: `text` 33 % (self time), `copied_run` 12 %, `Regexp#match` 15 %,
  `MatchData#captures` 5 %, `String#reverse!` 4 %, `block_of` 3 %, GC 10 %;
- part 2: `text` 34 %, `copied_run` 16 %, `Regexp#match` 13 %, `reverse!` 5 %, `captures` 4 %,
  `block_of` 3 %, GC 9 %.

So the time is spread across recursion (method calls), parse and GC. No single place
dominates. `Integer.sqrt` itself is under 2 %.

memory_profiler (one run, nothing retained, retained 0 B):

| Version | Allocated | Objects |
|---|---|---|
| `part_one_naive` | 9,536 B | 109 |
| `part_one` | 880 B | 14 |
| `part_two_naive` | 1,448 B | 25 |
| `part_two` | 960 B | 16 |

Before the pair `[k, j]` was removed, part 2 had 1,560 B in 31 objects.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Size of numbers:** the largest intermediate result is `8q + 1` in `block_of`, ~8 · 10¹⁴
  for part 2. That is far below 2⁶³ ≈ 9.2 · 10¹⁸, so Int64 is enough. It would overflow only
  for a password start above ~1.15 · 10¹⁸ (`8q` > 2⁶³). The puzzle has no such input. Ruby
  would handle it via Bignum, Spinel would not.
- **Constructs used** (as of 2026-12-09; since 2026-12-12 also `Range#bsearch` and `Integer#bit_length` in `part_two_naive`, and no recursion or `reverse!`): `Struct` (`Window`), `Regexp#match` + `captures`, `Integer.sqrt`,
  recursion, `String#reverse!`, `+""`, endless methods. No requires, `send` or
  metaprogramming. What Spinel really supports (mainly regexes and `Integer.sqrt`) needs to be
  checked when compiling. If the regex does not work, parse can be rewritten with
  `split(":")`; if `Integer.sqrt` is missing, a short Newton's method will do.
- (Gone since 2026-12-12 together with `text`: the main version has no recursion.) Recursion
  of `text`: the measured depth is 8 (part 1), 12 (part 2) and 70 for a password of
  10,000 letters. It grows with the number of levels and mainly with the number of runs the
  window splits into on one level (the rest of the window is a tail call, which Ruby does not
  optimise). For short passwords it is therefore shallow, but a very long window near the
  beginning of the string would go to a depth of ~√(2 · length): CRuby fails with
  `SystemStackError` at around 7,000 frames, i.e. roughly at 25 million letters from the start.
  The same limit applies to the native stack after compiling with Spinel.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another)
are in [`docs/benchmarks.md`](../../docs/benchmarks.md), including the comparison with Rust.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes and the binary gives the same
answers as CRuby (on the real input and the examples). The concerns in the section above
therefore did not materialise for this code. Measurements of CRuby + YJIT vs. Spinel:
[`spinel.md`](spinel.md).

## Readability and robustness revision (2026-12-12)

Decision of 2026-12-12: readability mostly outweighs speed; a `*_fast` twin stays only for a
substantial measured gain.

- **Per-letter tracing is the main version** (`password` + `letter_at`, ~10 lines), exact
  thanks to `Integer.sqrt`. Tracing by runs (`text` + `copied_run`, recursive, `reverse!`,
  splitting the window at block boundaries) is **removed, rejected for readability**.
- **Measured gain of runs, re-measured in one process** (old and new code side by side,
  benchmark-ips, YJIT, **provisional: load average 13–14, other agents running**):

  | | runs (old main) | letters (new main) |
  |---|---|---|
  | part 1 (16 letters at ~1,240) | 1.26 µs | 3.01 µs |
  | part 2 (16 letters at 10¹⁴) | 1.47 µs | 4.09 µs |
  | 10,000 letters at 10¹⁴ | 0.63 ms | 2.10 ms |

  So runs are 2.4–2.8× faster, not "~0.5 µs" as the task note assumed; but the absolute gain
  on the real puzzle is ~2–3 µs, invisible next to process start-up (tens of milliseconds).
  Not substantial enough for a `_fast` twin. The removed code was 19 lines plus a recursion
  depth caveat (see Spinel above). If speed ever matters, it is in the history of this file
  and in git.
- **`part_two_naive` is now genuinely independent** (binary search instead of the square
  root, see "Naive versions"). `rake 'bench[8]'`: 26.4 µs for part 2, ~6× the main version (each of ~90 jumps runs a
  binary search of ~25 steps). (An earlier draft without the cap measured 58 µs.)
- **Kept:** input validation (`ArgumentError`), the one-letter-seed rule (`traceable?`), every
  test (examples, every window of the 71-letter example, the bsearch oracle at 10¹⁴, random
  fuzzing against a built text). The tests that called `text` now call `password` with a
  `Window` directly.
- `rake 'bench[8]'` right after: part 1 2.95 µs (naive build 5.63 µs), part 2 4.10 µs (naive
  bsearch 26.4 µs).
- Lines: `day08.rb` 102 → 98, tests 121 → 124.
- **Spinel (2026-12-12):** compiles, same answers as CRuby on the real input and the example,
  after the overflow fix above.
