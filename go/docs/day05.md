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

Our input policy: operands are canonical numbers of one to four digits, `[A->B]` takes one digit on
each side, `[/0]` and anything else is malformed input (`aoc.ErrInput`); an input without buttons
has no answer (`aoc.ErrNoAnswer`).

## The Go solution

Both versions parse the buttons once into a `button` struct: the kind, the operand A, the
replacement digit B and A's digit count. The naive versions get A and B back as text with
`strconv.Itoa` (operands are canonical, so that is the text as written).

- **Naive part one** (`PartOneNaive`): recursion over every sequence of up to three presses
  (1 + b + b² + b³ = 820 calls for b = 9 buttons) on the display as a **string**: appending is
  concatenation, `[A->B]` is `strings.ReplaceAll` plus `strconv.Atoi`, `[oct]` is
  `strconv.FormatInt(v, 8)`. The values go into a `map[int]bool`.
- **Optimised part one** (`PartOne`): level-by-level expansion with a set, so a value reached by
  several sequences is expanded only once (94 distinct values on our input instead of 820
  calls), and the presses are integer arithmetic (`press`): append = `v·10^width + A`, the digit
  replacement and the octal conversion walk the digits with `% 10` / `% 8`. No strings at all.
- **Naive part two**: breadth-first search over displays as strings with a `map[int]bool`.
- **Optimised part two** (`PartTwo`): the same search over the at most 10,000 values with
  `[10000]bool` as the visited set, a queue pre-allocated to 10,000 and the arithmetic `press`;
  the sum is taken as values leave the queue. O(V·b) for V reachable values and b buttons, five
  allocations (parsing and the queue).

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input (9 buttons), `go test -bench . -benchmem`, load average
≈ 22 (several agents running in parallel), so **provisional**:

| Version | Part one | Part two |
|---|---|---|
| naive: strings + map | 20.7 µs, 198 allocs | 2.78 ms, 1.44 MB, 74,003 allocs |
| **optimised:** arithmetic, dedup per level / bool array | **5.5 µs**, 28 allocs | **0.32 ms**, 84 kB, 6 allocs |

Later the `button` struct lost two fields that only repeated the operand as text for the naive
versions (64 → 32 bytes per button): the slice of buttons grows with one allocation fewer and
the hot `press` loop reads less memory. Alternating runs of the old and new code (load ≈ 6.6–7.0):
optimised part one 4.85 → 4.48 µs (27 allocs), part two 293 → 256 µs (83 kB, 5 allocs); naive
18.1 → 18.3 µs and 2.53 → 2.61 ms (it now formats the operands with `strconv.Itoa` per press).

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
| current: map per level / `[10000]bool` + pre-allocated queue | 4.3–4.5 µs, 27 allocs | 248–256 µs, 83 kB, 5 allocs | 300 lines |
| shared, `map[int]bool` | 4.0 µs, 27 allocs | 838–867 µs, 826 kB, 187 allocs | 293 lines |
| shared, `[10000]bool` for ≤ 9,999 + map above | 1.2 µs, 18 allocs | 301–304 µs, 234 kB, 108 allocs | 308 lines |

The map makes part two 3.4× slower for 7 lines less; the hybrid speeds part one up (no map for
the small values) but makes part two 20 % slower (growing level slices instead of one
pre-allocated queue) and the file longer, with a three-way switch in the hot loop. Neither is
both simpler and not slower, so both parts keep their own search.

## Profiling

`make profile DAY=05`:

- **CPU:** a third of the samples are the runtime (`runtime.kevent`, `madvise`: garbage collection
  of the naive versions' strings and maps). Of our code, `PartTwo` + `press` lead (the 77,868
  presses of the optimised search: 8,652 reachable values × 9 buttons), then the naive
  `pressString` with `strconv.Atoi` and `mapassign_fast64`.
- **Heap** (`alloc_space`): `PartOne`'s set and level slices are the largest allocator per byte
  because it runs most often; the naive part two allocates a string per press (`FormatInt`,
  concatenation) and its map; the optimised part two only its 80 kB queue.

## Tests

`go test ./day05 -v`: the example (both parts, both versions), single buttons with hand-computed
sums (appending to 0, `[0]`, multiplying 0, backspace on one digit, `[0->8]` on 0, a multi-digit
operand, a part-two press that would need a fifth digit), every button value quoted in the
statement through both `press` and `pressString`, whitespace and `\r\n`, no buttons
(`ErrNoAnswer`), fourteen malformed inputs including `[/0]` (`ErrInput`), 200 random button sets
where the optimised versions must agree with the naive ones (`rand.NewPCG(2026, 5)`), and the
accepted answers on the real input (skipped without it).

Integer range: part one has no display limit, but with operands of at most four digits three presses
stay below 10¹³ (the largest growth is three four-digit appends or multiplications, 12 digits;
`[oct]` and `[A->B]` add little), so `int` (64-bit) is ample; part two never exceeds 9,999.
