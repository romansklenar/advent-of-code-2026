# What we learnt: the Go port (2026-12-12/13)

Days 1–12 written again from scratch in Go (standard library only) on 2026-12-12, after the Rust
and Ruby versions, following the same process as the Ruby port: a reference day 1, per-day
agents that first had to reach the accepted answers with their own naive solution and only then
could read the other ports' docs (never their sources), then `/code-review`, `/simplify`,
sequential measurement, a comparison with community solutions and adopting what held up.
Numbers are in [`docs/benchmarks.md`](../../docs/benchmarks.md) and `dayNN.md`; the comparison in
[`community.md`](community.md). Lessons from the other ports:
[Rust](../../rust/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md).

## 0. The three ports side by side

The comparison of all three ports (why the experiment exists, the results table, the lessons
common to Rust, Ruby and Go) is in the repository root: [`README.md`](../../README.md).
This page keeps what is specific to Go.

## 1. Speed: Go between Rust and Ruby, closer to Rust

Measured before the shared reference algorithms of 2026-12-19; current figures:
[`docs/benchmarks.md`](../../docs/benchmarks.md).

- **Warm, on comparable parts, Go is about 2× slower than Rust** (1.6–4.6×, a few parts at
  parity) and **about 14× faster than Ruby + YJIT** (8× faster than Spinel). Over all 23 parts
  Go's total (21.3 ms) even equals Rust's (22.8 ms), but only because Go uses cheaper algorithms
  on days 10 and 11: *the algorithm beats the language*, as in the Ruby port.
- **Cold, Go and Rust are indistinguishable** for days 1–9: a Go binary starts in 3–4 ms, and
  most parts compute for less than that. Go's 23 cold runs take 95 ms in total, Spinel's
  247 ms and CRuby's 980 ms (≈ 26 ms start-up each; Spinel 7f5ce427d7).
- **The gap to Rust is mostly memory, not arithmetic.** Where Go is 3–7× behind (days 1, 6, 7,
  10 part one) the profiles show maps and allocations (`mapassign`, `madvise`, GC
  background work), while Rust uses flat arrays. Where Go matches Rust (days 2, 5, 8) the code
  is table lookups and integer loops with zero allocations.
- **PGO is not a free win.** On the whole set it changed nothing (1.00×); it sped day 3 part two
  up by 1.22× and slowed day 6 down by 1.4×: 17 → 6,297 allocations per call, all in
  `strings.SplitSeq` inside `parse`, most likely because the profile changed an inlining
  decision and the iterator's closure escaped (a hypothesis; the allocations are measured).
  Ruby's counterpart (Spinel) gained 1.6× warm and 4.0× cold; Go's ahead-of-time compiler leaves
  no such reserve.

## 2. Writing it from scratch again paid off

- **Different algorithms again.** Day 11 counts forwards (Rust and Ruby go backwards over
  tens of thousands of intervals). Day 7 had to become a full linear system, because simple propagation finds
  one target but not the other on the real input. Day 12 found a narrower but checked model.
  Each independent solution also checks the others.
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
- **The standard library was enough for everything**, including exact fractions (`math/big`, now
  only day 7's test oracle: the shared reference uses checked `int64` fractions, and the old
  optimised version with its `math/big` fallback was slower, so day 7 has no best variant)
  and overflow checks (`math/bits`). Unlike the Rust port, nothing had to be written by hand
  for lack of a dependency, and unlike Ruby there was no gem to install.

## 4. Measurement: first be clear about what is measured

- **Warm and cold answer different questions**, as in the Ruby port. For Go the cold number is
  mostly start-up (3–4 ms) on 21 of 23 parts; only days 10 and 12 compute longer than they
  start.
- **Compare in the same run, or say where the numbers come from.** The Go numbers were measured
  sequentially at load 5–7; Ruby's the same evening at 3.9–6.4; Rust's come from its docs,
  measured earlier at a lower load. Ratios inside one run are reliable, across runs only
  roughly.
- **Decide a change by alternating old and new.** On a loaded machine (load 6–27 during the
  work) a single before/after pair lies; old and new test binaries run alternately
  (`go test -c`, then run each in turn) gave stable verdicts, e.g. day 6's PGO slowdown and
  day 3's gain.
- **Allocations are a better signal than time under load.** `allocs/op` does not change with
  the load; it caught the day 6 PGO problem (17 → 6,297) and the day 10 and day 12 savings
  where the time differences were within noise.
- **Separate what was measured from why.** The day 6 allocations are a measurement; the
  inlining explanation is a hypothesis until `-gcflags=-m` is compared properly. The final
  review caught two such claims stated as facts.
- **Same algorithm and best per language are two benchmarks, so keep two versions.** The shared
  reference rewrite (2026-12-19) replaced Go's optimised code; it came back from git as
  `PartOneBest` / `PartTwoBest` in `dayNN/best.go` only where it is still faster (days 5, 8, 9,
  10 part two, 12); on days 6 and 7 the tuned reference matches or beats it. Measure before
  restoring: "the old optimised code" is not automatically the fastest. The general contract
  costs real time:
  day 5's overflow checks and digit buffers make the reference part two 2.4× slower than the old
  unchecked arithmetic on the same search. A third version needed one harness change: only the
  naive (first) version may abstain, not "every version but the last" (2026-12-19). Copying old
  code into a second file has a trap: package variables are initialised before any `init()`, so
  day 9's best tables, built from a table that `day09.go`'s `init()` fills, came out empty (fixed
  by building their own copy).
- **Re-measure after every change that touches a measured day.** Adopting community ideas on
  days 2, 3 and 11 made the benchmark table stale within an hour; it was re-measured and the
  docs updated in the same commit series.

## 5. Working with agents and with the other sessions

- **A model day first, then in parallel.** Day 1 by the lead (solution, tests, benchmark,
  profile, doc), then five agents for days 2–12. All 23 parts matched the accepted answers on
  the first run of `cmd/solve`.
- **Ask the sessions that did it before.** Before the first line of Go, the Rust and Ruby
  sessions sent their lessons: one naive reference per part, no micro-optimising under 1 ms,
  naive solution before reading other docs, the known input traps of days 2, 4, 5, 7 and 12.
  The traps never cost a wrong answer here.
- **Every agent reports doc-vs-code inconsistencies.** Asking each agent for them (the user's
  rule) found a stale README line within minutes of each change; most were in the lead's own
  files.
- **Review as four views, then fix in parallel.** `/code-review` found real bugs that tests did
  not (the silent overflow, the `-trimpath` skip, a naive version that could allocate a
  terabyte, a "naive" twin that was the optimised function itself). `/simplify` as reuse,
  simplification, efficiency and altitude views, then three agents applying the findings per
  group of days. Shared helpers first, so that the day agents could use them.
- **Mutation tests for the harness.** After the abstain rule was added to `aoctest`, breaking
  day 11's optimised part two on purpose turned 10 tests red; otherwise the new rule could have
  hidden a wrong version.
- **One branch, three sessions.** The sessions share one working tree and `main`. The Rust
  session's push carried our 18 local, not yet approved commits to `origin` along with its own:
  in a shared tree a local commit is effectively public. Commit only what is ready to push.
- **A decision relayed between sessions is not the user's approval.** Sessions that run with
  prompts asked the user in their own window even after we relayed the decision, and once a
  typo ("nech je tam" instead of "odstraň") briefly reversed a decision in one session. The
  user's answer has to come in the window of the session that acts on it.

## 6. Sandbox and tools

- **Go came from mise**, which has to install outside the sandbox (`~/.local/share/mise` is not
  writable inside); on `PATH` it is `~/.local/share/mise/installs/go/1.27.5/bin`.
- **`GOCACHE` inside the repo.** `~/Library/Caches/go-build` is not writable in the sandbox; the
  `Makefile` sets `go/.cache/` (gitignored). `GOTOOLCHAIN=local` stops Go from downloading another
  toolchain.
- **`git push`, `git fetch` and `gh` run outside the sandbox** (TLS through the proxy fails), and
  `git push` with `timeout 120`.
- **No `hyperfine` on the machine:** `cmd/cold` (40 lines of standard library) measures
  whole-process runs instead; the same binary also timed Rust's release binaries.
- **`runtime.Caller` paths break under `-trimpath`**: finding `data/` from the source file's
  location silently skipped every accepted-answers check in such a build. `aoc.DataDir` now
  falls back to the working directory and panics when nothing is found, rather than skipping.
- **Profiles under parallel agents** overwrote each other until `make profile` wrote to
  `.cache/prof/dayNN/`.
- **zsh:** a shell function called `g` collided with an existing alias; scripts with functions
  are safer as files with long names.

## 7. Community solutions: read critically, test the borrowed idea

- **We are ahead on robustness, behind on size.** No community Go solution validates input or
  returns errors; ours are 1.5–3× longer than the best one (erik-adelbert), mostly validation
  and naive twins.
- **Borrowed ideas paid off in both directions.** Two made the code shorter *and* faster
  (day 11: 8×, 60 lines fewer; day 2: a closed form, 12 lines fewer), one made it faster with a
  small cost elsewhere (day 3), and one turned out to be wrong in general: day 5's "one BFS for
  both parts" only works because part two's display limit happens not to matter on that
  author's input. Our random tests against the naive versions were the referee.
- **Implement from the description, not by copying.** Licences of other repositories are
  unknown; implementing each idea ourselves also forced us to prove it (day 2's closed form is
  derived in `day02.md`).
- **Readability over speed held up**: `/simplify` replaced hand-written insertion, tuple
  assignments and duplicated preludes with plainer code at ±5 %; where readability would have
  cost more (a `big.Rat` day 7 was 5.7× slower, `container/heap` on day 12 1.8×) the faster
  code stayed, with the measurement in the day's doc.
