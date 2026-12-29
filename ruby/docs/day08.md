# Day 8: Word Pass (Ruby)

Solution: [`lib/advent_of_code/day08.rb`](../lib/advent_of_code/day08.rb) · tests:
[`test/day08_test.rb`](../test/day08_test.rb) · benchmark: [`bench/day08.rb`](../bench/day08.rb) · other
languages: [Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md),
[Swift](../../swift/docs/day08.md), [Kotlin](../../kotlin/docs/day08.md),
[Python](../../python/docs/day08.md), [Elixir](../../elixir/docs/day08.md),
[Elm](../../elm/docs/day08.md), [Rattle](../../rattle/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input has three lines: a short string of letters (the *seed*), the start of the password
(counted from 1) and its length. The string grows in steps: step `n` (from 1) takes `n` letters
starting at the `n`-th letter, reverses them and appends them to the end. Part 1: the password at
the given position. Part 2: the same, only the start is 10¹⁴ letters further, where the string
would be a hundred terabytes long, so it cannot be built.

Contract: one regular expression for the three lines (blank lines and `\r\n` between them are
fine); a start of 0 or a missing line raises `ArgumentError`. A one-letter seed cannot take step 2,
so only its first two letters exist and a longer window gives `nil` (`traceable?`); every longer
seed grows forever. Ruby computes exactly: a window that ends beyond 2⁶³ is traced in CRuby,
where the other ports' checked arithmetic refuses it.

## Algorithm

The shared reference ([`../../docs/algorithms.md`](../../docs/algorithms.md)): every letter of the
window is traced back to the seed on its own. After the seed, step `k + 1` appends block `k` of
`k + 1` letters, whose offset `j` is a copy of position `2k − j`; block `k` starts after the
triangular number `k(k + 1)/2` of appended letters, so `block_of` finds a letter's block by
integer binary search over `k` (not every port has an exact integer square root). The search
range is capped at about half the bits of the position, which keeps every probe within 64 bits
(the plain range `0..appended` overflowed in Spinel). One jump takes roughly the square root of
the position, so even from 10¹⁴ five or six jumps suffice.

Complexity: O(`length · log start`), practically constant for a short password, independent of
where it lies. Building the string would be O(`start + length`) in time and memory.

## Best variant

`part_one_best` / `part_two_best`: the same tracing, with the block from the exact integer square
root (`letter_by_root`: `k(k + 1)/2 ≤ q` is `(2k + 1)² ≤ 8q + 1`, solved by `Integer.sqrt`), the
main version from 2026-12-12 to 12-19. Measured 2026-12-19, our own warm loop (median per call)
under CRuby + YJIT, best and reference alternating in one process on the real input, load average
3.8–4.9, so provisional: part 1 0.009 → 0.003 ms (3×), part 2 0.025 → 0.004 ms (6×).

## Naive version

`part_one_naive` builds the string (`grown`) and cuts out the window. `part_two_naive` cannot
build it, so it is the square-root tracing of the best variant; the reference's binary search is
its independent check.

## Measurements

Current code: Ruby 4.1.0 + YJIT, `rake bench` (benchmark-ips), real input, on the shared benchmark
VM of [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64, 32 vCPU), 2026-12-29, load
average 1.0. Absolute times there are about twice those on the Mac below; compare ratios across
machines.

| Part | naive | reference | best |
|---|---|---|---|
| 1 | 8.2 µs | 19.4 µs | 5.8 µs |
| 2 | 7.4 µs | 51.9 µs | 7.4 µs |

The naive version beats the reference here: the reference walks the shared algorithm's binary
search, the price of one algorithm across languages (see below); the best variant is 1.4× faster
than the naive one in part 1 and level with it in part 2.

**History.** Everything below was measured on the Mac (Apple M4 Pro) with Ruby 4.0.10, partly under
load, and mostly compares development steps and variants that are no longer in the code.

Before the shared reference, per-letter tracing with `Integer.sqrt` took about 3 µs for part 1 and
4 µs for part 2; with the binary search 11 and 27 µs (our own warm loop, load average 3.4–4.2,
provisional): the price of one algorithm across languages.

2026-12-09 (benchmark-ips, YJIT, load average 4–8, provisional), when tracing by *runs* was the
main version:

| Version | Part 1 | Part 2 |
|---|---|---|
| naive: build the string / trace by letters | 5.65 µs | 3.84 µs |
| regex + tracing by runs | 1.30 µs (4.4×) | 1.53 µs (2.5×) |
| without YJIT (`YJIT=0`): naive / runs | 6.70 / 3.61 µs | 9.64 / 4.38 µs |

- **A better algorithm wins the most:** building grows linearly with the start (a short password
  at 10⁶ already takes 15 ms); tracing hardly depends on it.
- **One regex for the input** (0.41 µs) beat three regexes (0.56 µs) and `"Label: value"` lines
  into a hash (1.30 µs).
- **`block_of` returns only `k`**, the offset comes from `triangle(k)`: returning a pair made most
  of part 2's allocations; ~20 % faster without.

Rejected:
- **Tracing by runs** (removed 2026-12-12): a run of the window inside one block is a reversed
  copy of an earlier run, so one square root per run suffices. 2.4–2.8× faster than per letter
  (part 2 1.47 vs. 4.09 µs), but ~2–3 µs in absolute terms, for 19 more lines and a recursion that
  deepens with the window. Removed for readability.
- **`Math.sqrt(…).to_i`:** slower, and 53 bits of mantissa need a ±1 correction for large
  positions.
- **Building the beginning of the string in advance:** costs more than the whole solution for a
  short password, and a cache between calls would be global state.

## Tests

`test/day08_test.rb`: the puzzle examples, the grown string after the puzzle's 11 steps, both
tracers and `password` for every position and window of it, the one-letter seed, blank lines,
`\r\n` and malformed input, a window beyond 64 bits, random seeds against a built string, 200
random inputs where every version must agree with the naive one, and far windows (up to near
10¹⁴, across a block boundary) against an independent oracle in the test.

## Spinel

Compiles without changes and gives CRuby's answers (2026-12-09, again 2026-12-12 after capping the
search range; again on the current code in the 2026-12-19 run of
[`../../docs/benchmarks.md`](../../docs/benchmarks.md), which checks the answers). A window ending
beyond 2⁶³ stops the Spinel binary with a `RangeError`; `letter_by_root`'s `8q + 1` would overflow
only above a position of ~1.15 · 10¹⁸.
