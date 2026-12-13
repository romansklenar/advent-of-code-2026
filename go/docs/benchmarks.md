# Benchmarks: Go, compared with Rust and Ruby

Sequential measurement on 2026-12-12, 18:46–18:57, after `/code-review` and `/simplify`:
`make bench-all COUNT=3` (every day one after another, median of three `go test -bench` runs),
then `make cold`, a per-day cold run of Go and Rust, and `make pgo`. Days 2, 3 and 11 were
re-measured the same way at 19:21 (load 6.4–8.5) after adopting ideas from community solutions
(see [`community.md`](community.md)); the warm table shows those numbers. Go 1.27.5 darwin/arm64,
Apple M4 Pro, real inputs. The machine was not quiet: **load average 5.0–7.3** (other sessions),
so absolute numbers are a few percent pessimistic; ratios measured in the same run hold.

Rust and Ruby numbers are taken from their docs (`../../rust/docs/dayNN.md`,
`../../ruby/docs/benchmarks.md`, `../../ruby/docs/spinel.md`): criterion medians for Rust; for
Ruby the readable versions after its readability pass, CRuby 4.0.10 with YJIT and the Spinel
binary, measured the same evening (18:29–18:39) at load 3.9–6.4, like ours. Every port was
written from scratch, so a ratio compares whole solutions (algorithm + language), not the
languages on the same code.

The Spinel and CRuby columns are that evening's snapshot with Spinel f7e6711777. Spinel
7f5ce427d7 (2026-12-13, after the reported each_char and regex issues were fixed) is faster
on days 7, 8, 10 part two and 11 part one; its totals are in the summary below, the rows in
`../../ruby/docs/spinel.md`.

## Warm: one call in a running process

| Day | Part | Go naive | Go optimised | naive → opt. | Rust | Spinel | CRuby + YJIT | Go / Rust | CRuby / Go |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 69.0 µs | 46.2 µs | 1.5× | 14.6 µs | 68.1 µs | 207.0 µs | 3.2× | 4× |
| 1 | 2 | 69.4 µs | 46.4 µs | 1.5× | 14.6 µs | 68.4 µs | 200.0 µs | 3.2× | 4× |
| 2 | 1 | 3.9 µs | 550 ns | 7.1× | 850 ns | 1.8 µs | 9.8 µs | 0.6× | 18× |
| 2 | 2 | 5.2 µs | 846 ns | 6.1× | 840 ns | 783 ns | 1.3 µs | 1.0× | 2× |
| 3 | 1 | 498.4 µs | 49.7 µs | 10.0× | 18.8 µs | 203.0 µs | 439.0 µs | 2.6× | 9× |
| 3 | 2 | 18.05 ms | 489.8 µs | 36.9× | 313.0 µs | 6.59 ms | 8.54 ms | 1.6× | 17× |
| 4 | 1 | 78.7 µs | 86.2 µs | 0.9× | 43.9 µs | 480.0 µs | 1.28 ms | 2.0× | 15× |
| 4 | 2 | 982.4 µs | 81.4 µs | 12.1× | 24.7 µs | 143.0 µs | 301.0 µs | 3.3× | 4× |
| 5 | 1 | 17.8 µs | 4.2 µs | 4.2× | 930 ns | 8.0 µs | 12.1 µs | 4.6× | 3× |
| 5 | 2 | 2.51 ms | 250.1 µs | 10.0× | 311.0 µs | 1.33 ms | 1.93 ms | 0.8× | 8× |
| 6 | 1 | 1.16 ms | 173.2 µs | 6.7× | 42.0 µs | 468.0 µs | 774.0 µs | 4.1× | 4× |
| 6 | 2 | 1.16 ms | 175.2 µs | 6.6× | 54.7 µs | 589.0 µs | 886.0 µs | 3.2× | 5× |
| 7 ¹ | 1 | 10.45 ms | 367.8 µs | 28.4× | 53.1 µs | 1.48 ms | 1.88 ms | 6.9× | 5× |
| 7 ¹ | 2 | 10.51 ms | 374.1 µs | 28.1× | 104.0 µs | 1.51 ms | 1.84 ms | 3.6× | 5× |
| 8 | 1 | 793 ns | 273 ns | 2.9× | 400 ns | 2.9 µs | 3.0 µs | 0.7× | 11× |
| 8 | 2 | 108.99 ms | 478 ns | 228,158.6× | 340 ns | 5.0 µs | 4.0 µs | 1.4× | 8× |
| 9 | 1 | 2.62 ms | 494.4 µs | 5.3× | 268.0 µs | 6.70 ms | 7.21 ms | 1.8× | 15× |
| 9 | 2 | 8.04 ms | 699.5 µs | 11.5× | 313.0 µs | 7.45 ms | 8.41 ms | 2.2× | 12× |
| 10 ⁴ | 1 | 501.6 µs | 125.6 µs | 4.0× | 19.0 µs | 480.0 µs | 982.0 µs | 6.6× | 8× |
| 10 ⁴ | 2 | – | 7.67 ms | – | 12.50 ms | 69.60 ms | 76.00 ms | 0.6× | 10× |
| 11 ² | 1 | – | 14.2 µs | – | 2.0 µs | 123.0 µs | 101.0 µs | 7.2× | 7× |
| 11 ² | 2 | – | 50.5 µs | – | 970.0 µs | 9.88 ms | 23.40 ms | 0.1× | 463× |
| 12 ³ | 1 | 19.83 ms | 10.06 ms | 2.0× | 7.70 ms | 96.10 ms | 164.00 ms | 1.3× | 16× |
| **all** | | | **21.26 ms** | | **22.77 ms** | **203.28 ms** | **298.41 ms** | 0.93× | 14× |

Notes on rows that do not compare like for like:

1. **Day 7:** Go solves the whole input as a linear system (Gauss–Jordan with `int64` fractions,
   `math/big` fallback) and rejects inputs whose "between" midpoint is off the grid as
   contradictory; Rust resolves step by step and treats such a midpoint as unknown.
2. **Day 11:** a different algorithm. Go counts *forwards* through the program with an
   unsorted list of at most 184 boundary deltas (an idea from community solutions); Rust and
   Ruby go *backwards* over 74,860 intervals. Part two being 19× faster than Rust is the
   algorithm, not the language.
3. **Day 12:** Go solves a narrower model: a block is summarised by its four middle doors, and
   inputs where a side door matters are refused (`aoc.ErrUnsupported`). Rust and Ruby solve
   those inputs too. So the 1.3× gap to Rust *understates* the difference: Go solves the easier problem.
4. **Day 10:** the same idea (A* over packed states) with a different heuristic and cost
   storage; Go part two is faster than Rust (0.6×) because of those choices.

Without days 7, 10, 11 and 12, Go is **1.6–4.6× slower than Rust** on the comparable parts
(median ≈ 2.2×), with a few parts at parity or better (days 2, 5 part two, 8). Ruby with YJIT
is **1.5–56× slower than Go** on those parts (14× in total), Spinel about 10× slower in total (8× with Spinel 7f5ce427d7).
Over all 23 parts, Go's total (21.3 ms) is about the same as Rust's (22.8 ms), but only because
days 10 and 11 use cheaper algorithms in Go; day 12 alone is half of every total.

Day 4 part one: the optimised version (86 µs) is slightly slower than the naive one (79 µs) on
the real input, whose lines are short; it exists for long lines and allocates nothing. Its
gain is in part two (12×).

## Cold: the whole process, start-up included

`make cold` (each part 20× as its own process via `cmd/cold`, median). A Go binary starts in
**3–4 ms** (Spinel 3.1 ms and CRuby + YJIT 29.5 ms in the Ruby session's run, both including
≈ 2 ms for spawning from Ruby; a whole Rust run of day 1 takes 2.5 ms, so its start-up is below
that).

| | Go | Spinel | CRuby + YJIT |
|---|---|---|---|
| start-up only | 3.8 ms | 3.1 ms | 29.5 ms |
| all 23 parts, one process each | **94.8 ms** | 290 ms | 1,076 ms |
| day 10 part 2 | 12.4 ms | | |
| day 12 | 13.8 ms | | |

(Spinel and CRuby: readable versions after the Ruby readability pass, `rake spinel:cold`,
same evening. Their start-up rows include ~2 ms for spawning the process from Ruby. With Spinel
7f5ce427d7 on 2026-12-13: Spinel 247 ms and 2.4 ms, CRuby 980 ms and 26.1 ms.)

Per day, both parts in one process, Go vs Rust (same run, release binaries of `rust/`):

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Go | 3.3 | 2.8 | 4.1 | 3.1 | 3.1 | 3.3 | 4.0 | 3.2 | 4.4 | 12.7 | 3.6 | 13.8 |
| Rust | 2.5 | 3.6 | 3.9 | 3.0 | 3.8 | 3.7 | 3.8 | 3.2 | 6.2 | 19.4 | 5.2 | 11.6 |

(ms, median of 20.) For a cold run Go and Rust are indistinguishable on days 1–9: start-up,
not computation, decides. The differences on days 10–12 follow the warm numbers.

## PGO: Go's counterpart to the Spinel experiment

Ruby compared an interpreter with an AOT compiler. Go is already compiled ahead of time; the
compiler-side lever it offers is **profile-guided optimisation**: `make pgo` merges the CPU
profiles of every day's benchmarks into one `.cache/merged.pgo` and builds each day with
`-pgo=off` and with that profile (median of three, alternating days).

- **In total: no effect** (21.72 ms without, 21.67 ms with, 1.00×).
- **Day 3 part two: 1.22× faster** (740 → 607 µs), confirmed by alternating runs.
  *Hypothesis, not checked:* PGO inlined the hot binary search into the pair loop. (Measured
  before day 3 replaced the binary search with a prefix table; not re-measured since.)
- **Day 6: 1.4× slower** (175 → 250 µs), confirmed by alternating runs. Measured: allocations
  go from 17 to 6,297 per call, and the allocation profile of the PGO build puts them in
  `strings.SplitSeq` called from `parse` (about two per line). *Hypothesis, not verified with
  `-gcflags=-m`:* with the profile the compiler no longer inlines that call, so the iterator's
  closure and state escape to the heap.
- Everything else moves by ±5 %, within the noise of this machine.

So PGO is not a free win: it changes the compiler's inlining decisions, and code whose
allocation-freedom depends on inlining (iterators like `SplitSeq`) can get worse. We do not ship a `default.pgo`.

## Summary

| | Go | Rust | Ruby + YJIT | Spinel |
|---|---|---|---|---|
| warm, all 23 parts | 21.3 ms | 22.8 ms | 292 ms | 178 ms |
| cold, all 23 parts (23 processes) | 94.8 ms | – | 980 ms | 247 ms |
| lines of solution files (comments included) | 3,954 (tests separate) | 7,738 (unit tests inline) | 1,995 (tests separate) | (the Ruby files) |

(Ruby columns: Spinel 7f5ce427d7, 2026-12-13, load 3.0–4.1; with f7e6711777 they were 298/203 ms warm
and 1,076/290 ms cold.)
