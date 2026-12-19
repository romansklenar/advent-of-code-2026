# Day 8: Word Pass (Go)

Solution: [`day08/day08.go`](../day08/day08.go) · tests and benchmarks:
[`day08/day08_test.go`](../day08/day08_test.go) · other languages:
[Rust](../../rust/docs/day08.md), [Ruby](../../ruby/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input has three labelled lines: a seed (a few letters), the password start (counted from 1)
and the password length. The seed grows in steps: step N (from 1) takes the N letters that begin at
the N-th letter, reverses them and appends them. Part one: the password is the slice of the grown
string at the given start and length. Part two: the same, with 10¹⁴ added to the start, so the
string can never be built. The answer is a string.

Input policy: no password (`aoc.ErrNoAnswer`) for a length of 0, and for a one-letter seed when
the window reaches past its second letter: step 1 doubles the letter, step 2 would copy a third
letter that does not exist, so the string stops growing (from two letters on, every step reads only
letters that already exist; Rust also answers `None` here). Malformed (`aoc.ErrInput`): a missing,
duplicate or unknown label, an empty seed or one with a non-letter, a start below 1, a length
below 0, a number that does not fit an `int`. Well-formed but beyond what the solution represents
(`aoc.ErrUnsupported`): a length above 2²⁰ (the password is held in memory) and a password
ending beyond 2⁶⁰ (see the integer range below); the naive part one also refuses to grow the
string past 2²⁶ letters (64 MiB, `maxGrown`), so it abstains on positions the optimised version
answers. The labels may come in any order; blank lines and `\r\n` are tolerated.

## The Go solution

After step N the string has `L(N) = s + N(N+1)/2` letters (`s` = seed length), so step N wrote the
positions `L(N−1) … L(N)−1` (0-based). Position `L(N−1) + j` holds the letter that sat at
`2N − 2 − j` (the copied block starts at index N−1 and is reversed). That position is smaller, so
we jump again until we land in the seed. A jump takes p to roughly `2·√(2p)`: from 10¹⁴ it is
four or five jumps to the seed, O(log log p) per letter.

- **Part one naive** (`PartOneNaive`): grow a `[]byte` with `append` until it covers the password,
  then slice it. O(start + length) time and memory, so it refuses (`ErrUnsupported`) a password
  that ends beyond 2²⁶ letters (`maxGrown`, 64 MiB); the tests and benchmarks then let it abstain.
- **Part one optimised** (`PartOne`) and **part two optimised** (`PartTwo`): map every password
  letter back on its own (`letterAt`). The step N for a position comes from the closed form, the
  largest N with `N(N−1)/2 ≤ p − s`: `N = ⌊(1 + √(8q + 1)) / 2⌋` via `math.Sqrt` on a `float64`,
  corrected by ±1 with exact integer comparisons (a `float64` has 53 bits of mantissa, positions
  up to 2⁶⁰ do not fit exactly). O(length · log log p).
- **Part two naive** (`PartTwoNaive`): growing the string is impossible at 10¹⁴ (≈ 100 TB), so the
  reference is the same back-mapping with the step found by walking the steps one by one
  (`letterAtLinear`): O(√p) per jump, ≈ 1.4 · 10⁷ steps for the first jump of each letter. It
  runs on the real input (≈ 0.12 s), so it can still be the reference that tests and benchmarks
  compare with.

The two back-mappings are checked against the built string for every position below 5,000 of four
seeds (`TestLetterAtMatchesGrowing`); this is the test that validates the index maths. Above that,
`TestClosedFormAtBlockBoundaries` compares the closed form with the linear walk at the first
position of a block ±1 for steps of 10⁶ to 1.4 · 10⁷, where the float square root is most likely
off.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (seed of 8 letters, password of 16 letters), `go test -bench .
-benchmem`, load average ≈ 12–16 (other agents running, so **provisional**):

| Version | Part 1 | Part 2 | Memory | Allocations |
|---|---|---|---|---|
| naive: grow the string / walk the steps | 0.88–1.07 µs | 122–128 ms | 3,280 B / 16 B | 7 / 1 |
| **optimised:** map back with the closed form | **0.29–0.31 µs** | **0.50–0.52 µs** | 16 B | 1 |

Re-measured after a simplification pass (the bound check moved into `params.window`, one
`strings.TrimSpace` per line instead of trimming the input first), load average ≈ 6–7: part one
0.81–0.83 µs naive, 0.28 µs optimised; part two 118 ms naive, 0.50 µs optimised: the same, allowing for the lower load.

The one allocation is the 16-byte password. For comparison (their docs, also measured on a busy
machine): Rust 0.42 µs / 0.34–0.44 µs (part two maps whole runs of letters instead of single
letters), Ruby + YJIT 1.30 µs / 1.05–1.53 µs.

Nothing further was optimised: both parts are well under a microsecond (repo rule: no
micro-optimising below about a millisecond). The Rust and Ruby versions map whole *runs* of the
window (a run inside one block is a reversed copy of an earlier run) instead of letter by letter;
for 16 letters that saves a few square roots, a fraction of 0.5 µs, so we did not port it. No other
variant was tried, so there is no rejected attempt with numbers for this day.

## Profiling

`make profile DAY=08` (profiled before the `/simplify` pass; the shares may have moved a little):

- **CPU:** `letterAt` and `letterAtLinear` take ≈ 23 % each; the linear walk takes as much time as
  the closed form although its benchmark runs ≈ 250,000× fewer iterations. Then the runtime
  (`runtime.kevent`, `runtime.madvise`: ≈ 20 %, garbage collection after the naive part one's
  growing buffer) and parsing (`parse`, `strings.TrimSpace`, the map of seen labels: ≈ 10 %).
- **Heap** (`-sample_index alloc_space`): 96 % of the allocated bytes are `grow` (the naive part
  one's buffer, doubling 7 times up to ≈ 1.3 kB); the optimised versions allocate only the
  password in `solve`.

## Tests

`go test ./day08 -v`: the example (both parts, both versions), the statement's string after step
11, the back-mappings against the built string and at block boundaries, labels in another order
with `\r\n` and blank lines, a password inside the seed, length 0 and a one-letter seed
(`ErrNoAnswer` past its second letter), ten malformed inputs (`ErrInput`),
a password ending beyond 2⁶⁰ or longer than 2²⁰ (`ErrUnsupported` in every version:
`params.window` checks the end before the naive part one's own `maxGrown` limit), the naive part
one refusing a start of 10¹² (`ErrUnsupported`) while the optimised one answers it, 300
random seeds and windows where the optimised part one must agree with the naive one (and every
30th for part two, with a password of 1–3 letters, since the naive part two takes ≈ 8 ms per
letter), and the accepted answers on the real input (skipped without it).

Breaking the optimised version on purpose (before the `/simplify` pass): an off-by-one in the jump of `letterAt` fails the
example and the back-mapping tests (some positions then never reach the seed, so the run also hits
the test timeout); an off-by-one in `solve` fails five tests. Removing the downward ±1 correction
is not caught: `math.Sqrt` does not overshoot for the positions we test. It stays as a guard,
since a `float64` cannot represent every `8q + 1` up to 2⁶³ exactly.

Integer range: positions are `int` (64-bit). We accept positions up to 2⁶⁰: then the step N stays
below 2³¹ and `N(N+1)/2` and `8q + 1` (computed in `float64`) cannot overflow. The real part two
reaches ≈ 10¹⁴, far below. Larger ones return `ErrUnsupported`; Rust goes up to `u64::MAX` with
`u128` intermediates.
