# Day 5: Rhythmic Factory (Go)

Solution: [`day05/day05.go`](../day05/day05.go) · tests and benchmarks:
[`day05/day05_test.go`](../day05/day05_test.go) · other languages:
[Rust](../../rust/docs/day05.md), [Ruby](../../ruby/docs/day05.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A display shows a number, starting at 0. The input is one row of buttons in square brackets:
`[A]` appends the digits of A (on a display showing 0 it replaces the 0), `[*A]` multiplies,
`[/A]` divides rounding down, `[A->B]` replaces every digit A by B in the decimal display (leading
zeros disappear, `[1->0]` on 101 gives 0), `[oct]` shows the octal digits of the value as a decimal
number, `[bksp]` drops the last digit (one digit left gives 0). Part one: the sum of the distinct
values reachable in at most three presses, 0 included. Part two: the sum of every value reachable
in any number of presses on a display of at most four digits, where a press that would need a
fifth digit does nothing.

Our input policy (the shared contract of every port since 2026-12-19, see
[`../../docs/algorithms.md`](../../docs/algorithms.md); it follows the Rattle port's rules):

- Buttons are separated by whitespace; no buttons at all reach only 0, so both parts give 0.
- Operands are runs of decimal digits; leading zeros are allowed and count when appending
  (`[05]` on 3 gives 305, on 0 gives 5).
- `[A->B]` takes digit strings of any length on both sides: every occurrence of A in the decimal
  display is replaced by B, left to right without overlaps (`[12->3]` on 1212 gives 33,
  `[11->2]` on 111 gives 21), and leading zeros of the result disappear.
- `[/0]` and any unknown token are malformed (`aoc.ErrInput`).
- A number in a button beyond `int64` is unsupported (`aoc.ErrUnsupported`) in both parts. Part
  one has no display limit, so a value or the sum beyond `int64` is `aoc.ErrOverflow`; in part two a
  press whose result does not fit (the display or `int64`) does nothing.

Before the shared contract Go accepted only canonical operands of one to four digits and
single-digit replacements (everything else was malformed), and no buttons had no answer
(`aoc.ErrNoAnswer`). Those bounds kept part one below 10¹³, so it needed no overflow checks; the
general rules need them (`aoc.Mul`/`aoc.Add` in every press).

## The Go solution

Both versions parse the buttons once into a `button` struct: the kind, the operand A and for `[A]`
the shift 10^digits (checked), for `[A->B]` the two digit strings, and the operand as written (for
the naive string versions).

- **Reference part one** (`PartOne`): level-by-level expansion with the built-in set
  (`map[int]struct{}`), so a value reached by several sequences is expanded only once, and the
  presses are checked integer arithmetic (`press`): append = `v·shift + A`, multiply and divide;
  `[oct]` writes the octal digits into a stack buffer (`strconv.AppendInt`) and reads them back as
  a decimal number, `[A->B]` writes the decimal digits into a stack buffer, replaces left to right
  into a second one and reads the result back, both with overflow checks and without allocating.
- **Reference part two** (`PartTwo`): breadth-first search over the at most 10,000 values with
  `[10000]bool` as the visited set (the puzzle bounds the domain, so the dense array is part of the
  shared reference) and the same `press`; the sum is taken as values leave the queue. O(V·b) for V
  reachable values and b buttons.
- **Naive part one** (`PartOneNaive`): recursion over every sequence of up to three presses
  (1 + b + b² + b³ calls for b buttons) on the display as a **string**: appending is concatenation
  of the operand as written, `[A->B]` is `strings.ReplaceAll` (which also replaces left to right
  without overlaps), `[oct]` is `strconv.FormatInt(v, 8)`; leading zeros are trimmed and
  `strconv.Atoi` reports a value beyond `int64`. It tries the same presses as the reference (every
  value reachable in at most two presses, with every button), so both report an overflow on the
  same inputs.
- **Naive part two**: breadth-first search over displays as strings with a `map[int]bool`.

What changed for the shared contract: the general `[A->B]` (the old arithmetic digit-by-digit
replacement handled one digit only), leading-zero operands with their own shift, and overflow
checks in every press. The search itself (levels with a set, BFS over 10,000 with a `bool` array)
was already the reference.

## Best variant

[`day05/best.go`](../day05/best.go): `PartOneBest` / `PartTwoBest`, the optimised code from before
the shared reference, restored for the "best per language" benchmark. The same searches as the
reference (levels with a set; BFS over 10,000 values with a `bool` array), but with the narrower
contract of that time: canonical operands of one to four digits, single-digit `[A->B]`, at least
one button (none is `aoc.ErrNoAnswer`); anything else is `aoc.ErrInput`. Within those bounds part
one stays below 10¹³, so every press is unchecked arithmetic, and `[A->B]` rewrites the digits
arithmetically instead of through two stack buffers. The tests run it on the examples, the
whitespace and malformed-input cases, its own contract's edge cases, random buttons inside that
contract (against naive and reference) and `TestAcceptedAnswers` (`part1-best`, `part2-best`).

Measured 2026-12-19 (Apple M4 Pro, real input, `-count 3`, load average ≈ 3 with other agents
running, so **provisional**): part one 4.2 µs vs 5.0 µs for the reference (1.2×, 27 vs 28
allocations), part two 0.25 ms vs 0.61 ms (2.4×): the overflow checks and the digit buffers of
the general `press` cost more than the search.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench . -benchmem`, load average ≈ 22 (several
agents running in parallel), so **provisional** (the version before the shared contract):

| Version | Part one | Part two |
|---|---|---|
| naive: strings + map | 20.7 µs, 198 allocs | 2.78 ms, 1.44 MB, 74,003 allocs |
| **optimised:** arithmetic, dedup per level / bool array | **5.5 µs**, 28 allocs | **0.32 ms**, 84 kB, 6 allocs |

Later the `button` struct lost two fields that only repeated the operand as text for the naive
versions (64 → 32 bytes per button): the slice of buttons grows with one allocation fewer and
the hot `press` loop reads less memory. Alternating runs of the old and new code (load ≈ 6.6–7.0):
optimised part one 4.85 → 4.48 µs (27 allocs), part two 293 → 256 µs (83 kB, 5 allocs); naive
18.1 → 18.3 µs and 2.53 → 2.61 ms (it now formats the operands with `strconv.Itoa` per press).

After the shared contract (general `[A->B]`, leading-zero operands, overflow checks in every press),
measured on 2026-12-19 at a load average of about 3.5: part one 5.2–5.3 µs (28 allocations), part
two 0.70–0.71 ms (84 kB, 6 allocations); the version before took 4.3–4.4 µs and 0.25 ms in an
alternating run at a higher load. Part two is about 2.8× slower: a replacement now writes the
decimal digits into a buffer and reads them back (`strconv.AppendInt`, a byte comparison per
position, a checked digit reader) instead of rewriting one digit arithmetically. A first version
of the digit reader used `aoc.Mul`/`aoc.Add` per digit (a division per check) and let the queue
grow from one element: 0.83 ms and 262 kB; a bound check against `math.MaxInt` and the queue
pre-sized to 10,000 again gave the numbers above.

For comparison (their docs, also measured under load): Rust part one 0.93 µs, part two 311 µs;
Ruby + YJIT 14.2 µs and 1.76 ms. Part two in Go and Rust run the same bitmap search at the same
speed; the remaining part-one gap is Go's `map[int]struct{}` against Rust's bitmap + Fx hash. We
stopped there: part one is far below a millisecond (repo rule: no micro-optimising there).

### Rejected: one depth-labelled BFS for both parts

Idea seen in community solutions, see [`community.md`](community.md): part one's set is the
first three levels of a breadth-first search, so one search could serve both parts. It cannot be
the part-two search cut at depth 3: part one has no display limit, so its values go far past
9,999 (`[9999] [*2]`: 1,000,500,059,988 against 9,999), and the shortest way to a small value can
pass through a large one. On our input and the example three presses happen to stay within four
digits, so a cut part-two search would pass the example and the accepted answers and still be
wrong; the `[12]` and `[9999] [*2]` tests and the random comparison catch it.

The general version is one helper `reach(buttons, maxPresses, ceiling)` (level-by-level search,
a press beyond `ceiling` does nothing): part one `reach(b, 3, MaxInt)`, part two
`reach(b, MaxInt, 9999)`. Both variants passed every test; old and new test binaries run
alternately (`-bench /optimised -count 3`, two rounds, load 5.4–5.9):

| Visited set | Part one | Part two | `day05.go` |
|---|---|---|---|
| then current: map per level / `[10000]bool` + pre-allocated queue | 4.3–4.5 µs, 27 allocs | 248–256 µs, 83 kB, 5 allocs | 300 lines |
| shared, `map[int]bool` | 4.0 µs, 27 allocs | 838–867 µs, 826 kB, 187 allocs | 293 lines |
| shared, `[10000]bool` for ≤ 9,999 + map above | 1.2 µs, 18 allocs | 301–304 µs, 234 kB, 108 allocs | 308 lines |

The map makes part two 3.4× slower for 7 lines less; the hybrid speeds part one up (no map for
the small values) but makes part two 20 % slower (growing level slices instead of one
pre-allocated queue) and the file longer, with a three-way switch in the hot loop. Neither is
both simpler and not slower, so both parts keep their own search.

## Profiling

`make profile DAY=05`:

- **CPU** (before the shared contract): a third of the samples are the runtime (`runtime.kevent`,
  `madvise`: garbage collection of the naive versions' strings and maps). Of our code, `PartTwo` +
  `press` lead (every reachable value times every button), then the naive `pressString` with
  `strconv.Atoi` and `mapassign_fast64`.
- **Heap** (`alloc_space`): `PartOne`'s set and level slices are the largest allocator per byte
  because it runs most often; the naive part two allocates a string per press (`FormatInt`,
  concatenation) and its map; the optimised part two only its 80 kB queue.

## Tests

`go test ./day05 -v`: the example (both parts, both versions), single buttons with hand-computed
sums (appending to 0, `[0]`, multiplying 0, backspace on one digit, `[0->8]` on 0, a multi-digit
operand, a part-two press that would need a fifth digit), every button value quoted in the
statement and our own rules (leading zeros, multi-digit replacements) through both `press` and
`pressString`, whitespace and `\r\n`, no buttons (0), sixteen malformed inputs including `[/0]`
(`ErrInput`), overflow in part one and huge operands in both parts (`ErrUnsupported`), 200 random
button sets (leading-zero operands and multi-digit replacements included) where the reference must
agree with the naive versions (`rand.NewPCG(2026, 5)`), and the accepted answers on the real input
(skipped without it).

Integer range: every press in part one is checked (`aoc.Mul`/`aoc.Add`, and the digit readers),
and so is the sum; part two never exceeds 9,999 and sums at most 10,000 such values.
