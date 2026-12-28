# Day 1: Dusty Shed (Go)

Solution: [`day01/day01.go`](../day01/day01.go) · tests and benchmarks:
[`day01/day01_test.go`](../day01/day01_test.go) · other languages: [Rust](../../rust/docs/day01.md),
[Swift](../../swift/docs/day01.md), [Kotlin](../../kotlin/docs/day01.md),
[Python](../../python/docs/day01.md), [Elixir](../../elixir/docs/day01.md),
[Elm](../../elm/docs/day01.md), [Ruby](../../ruby/docs/day01.md),
[Rattle](../../rattle/docs/day01.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

The input is a list of integer IDs, one per line. Part one: the product of the three most frequent
IDs. Part two: the product of the three least frequent IDs (of those present). On equal counts the
smaller ID wins. Fewer than three distinct IDs: no answer (`aoc.ErrNoAnswer`); a word that is not
an integer: malformed input (`aoc.ErrInput`).

## The Go solution

Both parts count the IDs in a `map[int]int` and differ only in the ranking order, a comparison
function written with `cmp.Or(cmp.Compare(...), cmp.Compare(...))`: the first non-zero comparison
wins, which reads like a sort key `(count, id)`.

- `strings.FieldsSeq` (Go 1.24) yields the whitespace-separated fields one by one without building
  a slice; it handles blank lines and `\r\n` by itself. `strconv.Atoi` rejects anything that is not
  an integer.
- **Naive** (`PartOneNaive`): copy the map into a slice of `(id, count)` pairs, `slices.SortFunc`
  it, take three. O(n + k log k) for n lines and k distinct IDs.
- **Optimised** (`PartOne`): walk the map once and keep the three best pairs in a slice of
  capacity four: a pair better than the third best is appended, the four are sorted and cut back
  to three (most pairs are rejected by that single comparison). O(n + k), no slice of all pairs.
  The first optimised version shifted the pair into a `[3]idCount` array by hand-written
  insertion; the append-sort-truncate version reads at a glance and measured the same (48.0 vs
  48.4 µs, alternating runs, load ≈ 8.4, still 17 allocations: the small slice stays on the
  stack).

## Best variant

The code is unchanged since before the shared reference: the reference algorithm was already
Go's own, so **best = reference** (`PartOne`/`PartTwo`; no `best.go`). The "best per language"
benchmark uses the `optimised` sub-benchmarks.

## Measurements

The numbers below were taken while the day was written (often under load from parallel agents).
The cross-language comparison, measured on one quiet machine: [`docs/benchmarks.md`](../../docs/benchmarks.md).

Go 1.27.5, Apple M4 Pro, real input, `go test -bench -benchmem`,
load average ≈ 7 (other sessions running, so provisional):

| Version | Time | Memory | Allocations |
|---|---|---|---|
| naive: map + sort all pairs | 69 µs | 45.7 kB | 18 |
| **optimised:** map + keep the best three | **46 µs** | 37.5 kB | 17 |
| rejected: map pre-sized with `make(map[int]int, lines/4)` | 35 µs | 18.5 kB | 4 |

Part two gives the same numbers. 
For comparison, from their docs of 2026-12-13, before the shared references (current numbers: `docs/benchmarks.md`): 
Ruby + YJIT 205 µs, Rust 17 µs.

The rejected experiment shows where the rest goes: the map starts small and is re-allocated as it
grows (17 allocations, 37 kB). A capacity hint removes almost all of it, but the right hint is the
number of *distinct* IDs, which we do not know in advance. `lines / 4` happens to suit our input;
on an input with few distinct IDs it would waste memory, on one with
only distinct IDs it would still grow. Under 50 µs this is not worth a guess (repo rule: no
micro-optimising below about a millisecond).

## Profiling

`make profile DAY=01` (CPU + heap profile of the benchmarks):

- **CPU:** more than half of the samples are in `runtime.kevent` and `runtime.madvise`, i.e. the
  runtime (garbage collector, returning memory to the OS) rather than our code, because every
  iteration allocates a fresh map. Of our own code, `strings.FieldsSeq` + `strconv.Atoi` (parsing)
  and `runtime.mapassign_fast64` (counting) are ≈ 20 % and 14 %; the ranking (`cmp.Compare`) is
  small.
- **Heap** (`-sample_index alloc_space`): 92 % of the allocated bytes are the map in `tally`; the
  naive version adds its slice of pairs.

## Tests

`go test ./day01 -v`: the example (both parts, both versions), ties go to the smaller ID, fewer
than three distinct IDs (also empty input), blank lines and `\r\n`, words and decimals rejected,
negative IDs, a product beyond `int64` (`aoc.ErrOverflow`), 300 random inputs where the optimised
version must agree with the naive one, and the accepted answers on the real input (skipped
without it).

Integer range: IDs and the product are `int` (64-bit). The product of three IDs above about
2 × 10⁶ each could overflow; the real IDs are far smaller, but `product` multiplies with the
overflow-checked `aoc.Mul` and returns `aoc.ErrOverflow` rather than a wrong answer (Ruby has
bignums and tests 10¹⁸; Rust's best variant uses `u64`).
