# Day 8: Word Pass (Ruby)

Solution: [`lib/advent_of_code/day08.rb`](../lib/advent_of_code/day08.rb) ·
tests: [`test/day08_test.rb`](../test/day08_test.rb) · benchmark: [`bench/day08.rb`](../bench/day08.rb) ·
Rust version: [`rust/docs/day08.md`](../../rust/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input has three lines: a short string of letters (the *seed*), the start of the password
(counted from 1) and its length. The string grows in steps: step `n` (from 1) takes `n` letters
starting at the `n`-th letter, reverses them and appends them to the end. The password is a
slice of the string grown this way. Part 1: the password at the given position (a little over a
thousand letters in). Part 2: the same, only the start is 10¹⁴ letters further. The string
would be a hundred terabytes long there, so it cannot be built.

## Shared reference algorithm (2026-12-19)

`part_one` / `part_two` are the shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)):
each letter traced back block by block, the block found by **integer binary search** over the
triangular numbers (not every port has an exact integer square root). That search used to be the
naive part two; it is now `block_of`. The square-root version moved to `part_two_naive`
(`letter_by_root`), so the oracle stays independent. Unlike the other ports' checked arithmetic,
Ruby has no 64-bit limit on the window: one that ends beyond 2⁶³ is traced exactly (in CRuby).

Timing: our own warm loop under CRuby + YJIT, one process per run, before and after on the same day, load average 3.4–4.2 with other agents running, so provisional: part 1 0.004 → 0.011 ms, part 2 0.004 → 0.027 ms.

## Best variant

`part_one_best` / `part_two_best` bring back the optimised code from before the shared reference:
each letter traced back with its block from the integer square root (`letter_by_root`) instead of the
binary search, through `password_by_root`. That is also what the naive part two does, so it now
calls `password_by_root` too; the reference (binary search) is the best variant's independent check.

Measured 2026-12-19: our own warm loop (median per call) under CRuby + YJIT, best and reference alternating in one process on the real input, load average 3.8–4.9 with other agents running, so provisional. Part 1 0.009 → 0.003 ms (3×), part 2 0.025 → 0.004 ms (6×).

## The Ruby solution

*This section describes the current code: per-letter tracing with the block found by binary search; the square root is the naive part two's.*

From here on positions are counted from 0. After the seed (`s` letters), step `k + 1` appends
*block* `k` of `k + 1` letters, and the letter at offset `j` in the block is a copy of position
`2k − j`. Block `k` starts after `1 + 2 + … + k = k(k + 1)/2` appended letters (a triangular
number, `triangle`), so the block of the `q`-th appended letter is the largest `k` with
`k(k + 1)/2 ≤ q`. `block_of` finds it by binary search over `k`:

```ruby
def block_of(appended)
  (0..(1 << ((appended.bit_length / 2) + 1))).bsearch { |block| triangle(block + 1) > appended }
end
```

The range is capped at `2^(bits/2 + 1)`, since a block number has about half the bits of the
position (`k²/2 ≤ q`): with the plain range `0..appended` the first probe at 10¹⁴ computes
`triangle(5·10¹³)` ≈ 10²⁷, which CRuby handles as a Bignum but the Spinel binary stops with
`integer overflow in * (RangeError)`. With the cap every `triangle` stays within 64 bits.

So we can trace every letter back to the seed. One jump takes roughly the square root of the
position (`p ≈ k²/2` jumps to `≤ 2k`), so even from 10¹⁴ five to six jumps are enough. Every
letter of the window is traced on its own (`password` maps the window's positions through
`letter_at`, since 2026-12-12):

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

**Input:** one regular expression for all three lines (`INPUT`). The `\s+` between them also
swallows blank lines and `\r\n`. A start of `0` or a missing line ends with `ArgumentError`.

**Seed of length 1:** step 2 would need the 2nd and 3rd letters of a string that has only 2.
So only the first two letters exist, and a longer window returns `nil` (`traceable?`). For a
seed of length ≥ 2 every step always has its letters available (`2n − 1 ≤ s + (n − 1)n/2`
holds for all `n` when `s ≥ 2`).

**Naive versions** (independent cross-checks):
- `part_one_naive` really builds the string (`grown`: `text << text[step - 1, step].reverse`
  until it is long enough) and cuts out the window.
- `part_two_naive`: building is not possible, so it traces each letter too, but finds the block
  with the exact integer square root (`letter_by_root`): `k(k + 1)/2 ≤ q` is the same as
  `(2k + 1)² ≤ 8q + 1`, and `Integer.sqrt` computes it without rounding. From 2026-12-12 to
  12-19 it was the other way round (square root in the main version, binary search in the naive
  one); the shared reference uses the binary search, because not every port has an exact
  integer square root.

**Complexity:** building is O(`start + length`) in time and memory. Tracing by letters
O(`length · log start`) with the binary search (each of the few jumps searches over about half
the bits of the position). For a short password this is practically constant, independent of
`start`.

## Optimisations and measurements

**History:** the numbers below are from 2026-12-09, when tracing by *runs* with `Integer.sqrt`
was the main version (benchmark-ips, YJIT, load average 4–8, provisional).

| Version | Part 1 | Part 2 |
|---|---|---|
| naive: build the string / trace by letters | 5.65 µs | 3.84 µs |
| then final: regex + tracing by runs | 1.30 µs (4.4×) | 1.53 µs (2.5×) |
| without YJIT (`YJIT=0`): naive / final | 6.70 / 3.61 µs | 9.64 / 4.38 µs |

**Tracing by runs (removed 2026-12-12).** A run of the window that lies within one block is a
reversed copy of an equally long run somewhat earlier, so one square root per run is enough
instead of one per letter per jump (`text` / `copied_run`, recursive, `reverse!`). It was
2.4–2.8× faster than per-letter tracing (part 2 1.47 vs. 4.09 µs; 0.63 vs. 2.10 ms for a
10,000-letter window), but the absolute gain on the real puzzle is ~2–3 µs, invisible next to
process start-up, and the code (19 more lines, plus a recursion depth that grows with the window)
was the harder one to follow. Removed for readability; it is in git.

Still valid from that work:
- **A better algorithm wins the most.** Building is straightforward and in C (`<<`,
  `reverse`), but it grows linearly with the start of the password (a short password at 10⁶ already
  takes 15 ms); tracing hardly depends on where the password lies.
- **One regex for the input** (0.41 µs) beat three regexes (0.56 µs) and `"Label: value"` lines
  into a hash (1.30 µs): a single `Regexp#match` is one call in C and one `MatchData`, and it
  describes the format readably.
- **`block_of` returns only `k`**, the offset comes from `triangle(k)`: returning a pair `[k, j]`
  made most of part 2's allocations; dropping it was ~20 % faster.
- **Rejected: `Math.sqrt(…).to_i` instead of `Integer.sqrt`.** Slower, and a `Float` has only 53
  bits of mantissa, so large positions would need a ±1 correction.
- **Rejected: build the beginning of the string in advance and trace only down to it.** For a
  short password building costs more than the whole solution, and a cache between calls would be
  global state, which we do not want for Spinel.

**Square root → binary search (2026-12-19).** Per-letter tracing with `Integer.sqrt` took about
3 µs for part 1 and 4 µs for part 2; with the binary search 11 and 27 µs (see the timing above),
the price of one algorithm across languages.

## Tests

*Since 2026-12-19 also `test_a_window_beyond_64_bits` (traced exactly, no 64-bit limit); the tracing tests check `letter_by_root` (the square root) next to `letter_at` (the binary search).*

`bundle exec rake test TEST=test/day08_test.rb`. Where it makes sense, they run for both the
naive and the optimised version:

- examples from the puzzle: `dceacbed` and `edebcaac`;
- `grown` goes through the intermediate states after steps 1–3 and the whole 71-letter string
  after the 11 steps from the puzzle;
- `letter_at` and `letter_by_root` for every position and `password` for **every** window
  of that string (including empty ones);
- windows from the 1st letter, inside the seed, across the end of the seed, an empty window;
- seed of length 1 (`xx`, then `nil`), a seed of length 2 grows forever;
- blank lines and `\r\n`; bad input (empty, start 0, missing line) → `ArgumentError`
  (deliberately: this is not "no answer exists" but input of a different shape); a length
  with a leading zero (`08`) is read as decimal, not octal; a window that ends beyond 64 bits
  is traced exactly (optimised part one, and both versions of part two);
- 20 random seeds × 50 windows (and letters, by both tracers) against a built string of
  20,000 letters (`Random.new(2026)`);
- 200 random inputs: optimised version == naive version in both parts (`Random.new(8)`);
- far windows (10¹², near 10¹⁴, and a window across a block boundary near 10¹⁴) against an
  **independent oracle** written separately in the test: it finds the block with `bsearch` over
  the triangular numbers (its own `block_start`, no cap) and jumps until the letter lies in a
  built beginning of 100,000 letters, not the seed.

`test/answers_test.rb` checks both parts on the real input against `data/answers.txt`.

## Profiling

Last profiled with tracing by runs (before 2026-12-12): the time was spread across recursion,
parse (`Regexp#match` 13–15 %) and GC (~10 %), `Integer.sqrt` under 2 %; under 1 kB and about 15
objects per call, nothing retained. Not re-profiled since.

## ActiveSupport

The solution does not use ActiveSupport.

## Spinel

- **Size of numbers:** the binary search keeps every `triangle(k)` within 64 bits thanks to the
  cap (see above), as long as the window ends below 2⁶³ (beyond that CRuby goes on with
  Bignums, the Spinel binary stops with a `RangeError`). The naive
  `letter_by_root` computes `8q + 1`, ~8 · 10¹⁴ for part 2, far below 2⁶³ ≈ 9.2 · 10¹⁸; it would
  overflow only for a position above ~1.15 · 10¹⁸.
- **Constructs used:** `Struct` (`Window`), `Regexp#match` + `captures`, `Range#bsearch`,
  `Integer#bit_length`, `Integer.sqrt` (naive), `Integer(…, 10)`, `String#reverse` and `<<`
  (naive), endless methods. No requires, `send`, metaprogramming or recursion.

## Sequential re-measurement

The valid numbers after code review and `/simplify` (2026-12-09, benchmarks one after another)
are in [`docs/benchmarks.md`](../../docs/benchmarks.md), including the comparison with Rust.

Those numbers predate the shared reference algorithm of 2026-12-19 (see above), so they describe
removed code where the two differ.

## Spinel: verified

On 2026-12-09 the day compiled with Spinel without changes and the binary gives the same
answers as CRuby (on the real input and the examples). Measurements of CRuby + YJIT vs. Spinel:
[`spinel.md`](spinel.md). On 2026-12-12, after the revision below, it compiled again with the
same answers, after capping the binary search range (see above).

## Readability and robustness revision (2026-12-12)

Decision of 2026-12-12: readability mostly outweighs speed; a `*_fast` twin stays only for a
substantial measured gain. Per-letter tracing became the main version and tracing by runs was
removed (see the history above); the naive part two became a genuinely independent check (then
the binary search, since 2026-12-19 the square root). Kept: input validation (`ArgumentError`),
the one-letter-seed rule (`traceable?`), every test.
