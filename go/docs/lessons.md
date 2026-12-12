# What we learnt: the Go port (2026-12-12)

Days 1–12 written again from scratch in Go (standard library only) on 2026-12-12, after the Rust
and Ruby versions, following the same process as the Ruby port: a reference day 1, per-day
agents that first had to reach the accepted answers with their own naive solution and only then
could read the other ports' docs (never their sources), then `/code-review`, `/simplify`,
sequential measurement and a comparison with community solutions. Numbers are in
[`benchmarks.md`](benchmarks.md) and `dayNN.md`; the comparison in
[`community.md`](community.md). Lessons from the other ports:
[Rust](../../rust/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md).

## 1. Speed: Go between Rust and Ruby, closer to Rust

- **Warm, on comparable parts, Go is about 2× slower than Rust** (1.8–4.6×, a few parts at
  parity) and **about 14× faster than Ruby + YJIT** (10× faster than Spinel). Over all 23 parts Go's total (21.3 ms)
  even equals Rust's (22.8 ms), but only because Go uses cheaper algorithms on days 10 and 11;
  that is the first lesson again, as in Ruby: *the algorithm beats the language*.
- **Cold, Go and Rust are indistinguishable** for days 1–9: a Go binary starts in 3–4 ms, and
  most parts compute for less than that. Go's 23 cold runs take 95 ms in total, Spinel's
  290 ms and CRuby's 1,076 ms (≈ 29 ms start-up each).
- **The gap to Rust is mostly memory, not arithmetic.** Where Go is 3–7× behind (days 1, 6, 7,
  10 part one) the profiles show maps and allocations (`mapassign`, `madvise`, GC
  background work), while Rust uses flat arrays. Where Go matches Rust (days 2, 5, 8) the code
  is table lookups and integer loops with zero allocations.
- **PGO is not a free win.** On the whole set it changed nothing (1.00×); it sped day 3 part two
  up by 1.22× and slowed day 6 down by 1.4×: 17 → 6,297 allocations per call, all in
  `strings.SplitSeq` inside `parse`, most likely because the profile changed an inlining
  decision and the iterator's closure escaped (a hypothesis; the allocations are measured).

## 2. Writing it from scratch again paid off

- **Different algorithms again.** Day 11 counts forwards (Rust and Ruby go backwards over
  74,860 intervals); with an unsorted delta list borrowed from a community solution it is 19×
  faster than Rust. Day 7 had to become a full linear
  system, because simple propagation finds one target but not the other on the real input.
  Day 12 found a narrower but checked model. Each independent solution also checks the others.
- **The rules for agents worked**: an own naive version matching `data/answers.txt` first,
  only the other ports' *docs* afterwards, never their code. No day was a transliteration.
- **Real inputs break statement promises** (on day 7 names are defined two or three times, and
  one target appears only as an endpoint). Validating assumptions instead of trusting them
  found this; the Rust session saw the same (duplicate names).

## 3. Go idioms that carried the port

- **Errors instead of `Option`/`nil`.** `(T, error)` with three kinds (`ErrNoAnswer`,
  `ErrInput`, `ErrUnsupported`) made "no answer", "bad input" and "this solution cannot" explicit
  and testable with `errors.Is`. The community solutions panic, hang or return 0 instead.
- **Generics for the test harness, not for the solutions.** `aoctest.Versions[T]` runs every
  version through `Expect`, `ExpectErr`, `Agree` and `Bench`; a day's test only lists its
  versions. One rule there (a naive version that refuses with `ErrUnsupported` abstains)
  removed special cases from four days.
- **`testing.B.Loop` + `-benchmem` + pprof are enough.** No external benchmark library was
  needed; `b.ReportAllocs()` made allocation counts the main optimisation signal, as in Ruby.
- **Allocation-free code depends on inlining and escape analysis.** `strings.FieldsSeq`,
  `strings.Lines` and `SplitSeq` read well and cost nothing while they are inlined; once
  something escapes they allocate (most likely what PGO caused on day 6, see above). Day 6's
  first `/simplify` version gained one allocation per call from a helper closure that escaped
  into a struct; a plain function fixed it.
- **Overflow is silent in Go.** Unlike Rust's debug checks, `int` wraps. The review found
  day 1 returning a wrapped product; the port now has `aoc.Mul/Add/Sub` (tested against
  `math/big`) and returns `aoc.ErrOverflow` instead of a wrong number.
- **`container/heap` costs an allocation per push** (the `any` interface boxes each element):
  on day 12 the hand-written heap is 1.8× faster with 851 instead of 483,252 allocations. A
  generic heap in the standard library would remove the need for the hand-written one.

## 4. Process and tooling

- **The sandbox needs `GOCACHE` inside the repo** (`~/Library/Caches/go-build` is not
  writable): the `Makefile` sets it to `go/.cache/`. Go itself came from mise.
- **`runtime.Caller` paths break under `-trimpath`**: finding `data/` from the source file's
  location silently skipped every accepted-answers check in such a build. `aoc.DataDir` now
  falls back to the working directory and panics when nothing is found, rather than skipping.
- **Profiles under parallel agents** overwrote each other until `make profile` wrote to
  `.cache/prof/dayNN/`; numbers taken while agents run are provisional (load 10–27 during the
  work, 5–7 for the final run).
- **Review found real bugs that tests did not**: the silent overflow, the `-trimpath` skip, a
  naive version that could allocate a terabyte, a "naive" twin that was the same function as
  the optimised one (so the agreement check compared it with itself).
- **Readability over speed held up**: `/simplify` replaced hand-written insertion, tuple
  assignments and duplicated preludes with plainer code at ±5 %; where readability would have
  cost more (a `big.Rat` day 7 was 5.7× slower, `container/heap` on day 12 1.8×) the faster
  code stayed, with the measurement in the day's doc.
- **The community comparison paid off in both directions.** Two borrowed ideas made the code
  shorter *and* faster (day 11: 8×, 60 lines fewer; day 2: a closed form, 12 lines fewer), one
  made it faster with a small cost elsewhere (day 3), and one turned out to be wrong in general:
  day 5's "one BFS for both parts" only works because part two's display limit happens not to
  matter on that author's input. Reading other solutions critically, with our random tests as the
  referee, was worth more than reading them for speed.
