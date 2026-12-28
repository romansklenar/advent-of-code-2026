# What we learnt: the Ruby version and Spinel (2026-12-09, days 10–12 on 2026-12-12)

Summary of the experiment: days 1–9 written again from scratch in Ruby (with tests, benchmarks
and optimisation), then compiled with the Spinel AOT compiler and compared with CRuby + YJIT and
with Rust. Measurements and details are in `dayNN.md`, `spinel.md` and
[`../../docs/benchmarks.md`](../../docs/benchmarks.md). Only the
general conclusions are here. Lessons from the Rust version are in
[`../../rust/docs/lessons.md`](../../rust/docs/lessons.md), from the Go version in
[`../../go/docs/lessons.md`](../../go/docs/lessons.md), and the whole three-language experiment
is summarised in [`../../README.md`](../../README.md).

## 1. What decides speed: algorithm, language, compiler

The order of magnitude of the levers, measured on the same tasks:

| Change | Speed-up |
|---|---|
| naive → optimised algorithm (Ruby and Rust) | 1.5× to 360× |
| Ruby (CRuby + YJIT) → Rust | typically 10–30× per day, 17–20× in total |
| CRuby + YJIT → Spinel, steady state | 1.1–5×, 1.3–1.4× in total |
| readable → fast variant of the same algorithm in Ruby | 1.5–2.3× |

- **Algorithm first.** Day 2 part 2 is a closed formula in Ruby and only 1.6× away from Rust.
  Tight loops over bytes (days 3, 4, 7, 9) are 22–28× slower in Ruby than in Rust, and Spinel
  closes that gap only partly.
- **Spinel does not rewrite data structures.** It speeds up what is written in Ruby, but
  objects, hashes and arrays stay objects, hashes and arrays. The Rust version relies on flat
  arrays and bit masks, which is why even Spinel stays far from it (19.5 ms versus 1.6 ms).

## 2. Ruby from scratch, not by translation

- **The code is much shorter.** The solutions have 1,094 lines, the Rust version 6,090. Much of
  that is thanks to the standard library: `tally`, `min_by(3)`, `each_cons`, `sum`,
  `filter_map`, `Integer.sqrt`, `Complex` and `Rational` (day 7 computes positions exactly as
  complex numbers with fractions).
- **Writing from scratch paid off.** The agents first had to have their own naive solution
  giving accepted answers, and only then were they allowed to read the documentation of
  the Rust version (not the Rust sources at all). This produced different algorithms than in
  Rust (day 2 as a formula, day 7 as a system of equations, day 9 as deciding links). It was
  also an independent check of both versions.
- **In the end there is no ActiveSupport in the solutions.** What it used to add, and what
  would be useful here, is now in core Ruby. The only candidate, `blank?` in day 6, was 1.5×
  slower than `strip.empty?`. ActiveSupport remained in the helper code (`presence`, `blank?`).
  The upside: the solutions went into Spinel without changes.

## 3. How to optimise in Ruby

- **Work in methods written in C is cheap, in Ruby it is expensive.** `split`, `tally`, `tr`,
  `count`, `delete`, `byteindex` and `min_by` beat hand-written code. Regex (`scan`) is the
  slowest of the parsers, because it allocates a `MatchData` for every match.
- **Allocations are the main cost.** An array as a sort key (`[-count, id]`) in a hot loop,
  `divmod` returning an array, `String#[]` creating a new string: every such change was
  measurable. Day 9 allocated 7.5× fewer objects and got 2× faster.
- **With YJIT the opposite holds than without it.** YJIT cannot compile a block called from a
  C method (`step`, `all?`, `each_byte`) together with the loop. `Integer#times` and `while`
  are written in Ruby, so they compile completely. Day 4: `while` is 2.2× faster than `step`
  with a block. Watch out: `Integer#upto` is in C, only `times` is in Ruby.
- **Readability versus speed need not be either-or.** Each part keeps its readable version
  (`part_one`, since 2026-12-19 the reference algorithm the ports share,
  [`../../docs/algorithms.md`](../../docs/algorithms.md)) and, where it is clearly faster, the
  port's fastest code as `part_one_best` (days 3–6, 8 and day 10 part two; before, readable
  and `part_one_fast` twins side by side). Tests and benchmarks find every version by name and check
  them against the naive one; the gap shows what the idiomatic style costs. Grafting the old hot
  loop onto the reference's parser kept the contract for free on every day but 6, where the
  speed-up *is* the missing check: a best variant can only be as fast as the contract it is
  allowed to trust.
- **Exact integers are part of the language.** Explicit 64-bit bounds, to refuse what overflows
  the other ports' checked integers, were tried and removed the same day: they only added noise
  around the arithmetic. Spinel raises a `RangeError` on overflow by itself.

## 4. Spinel

- **It is surprisingly mature.** 8 of 9 days compiled right away and without changes,
  including `Complex`, `Rational`, exceptions as control flow, `dup` with `initialize_copy`,
  inheritance, `Struct`, `Set` and regular expressions. The only change was a workaround for a
  C generation bug (`Hash#sum` with `|k, v|` over string keys → `|(k, v)|`). A day compiles in
  0.5–1.3 s.
- **The rules we set in advance paid off:** no `eval`, dynamic `send`, refinements or gems in
  the solutions, reflection only in helper code. They cost almost nothing.
- **Optimisations do not carry over between runtimes.** Hand-written `while` loops that helped
  under YJIT are sometimes slower in Spinel than the readable version (days 2 and 4). Other
  times they help even more (day 3: 3.9×). What is cheap in CRuby can be expensive in Spinel:
  in Spinel `each_char` is first converted entirely into an array (the naive day 4 is 10×
  slower) and its own regex engine is ~3× slower than Onigmo (day 8). You have to measure in
  the target environment. (Both were Spinel issues; reported as matz/spinel#14996 and #14997,
  they were fixed the same day in 7f5ce427d7, and day 8 went from 0.8–1.0× to 2.3–2.4×. A
  minimal reproduction and a measurement make a report easy to act on.)
- **The binaries' correctness can be verified even without tests.** Minitest is a gem, so it
  does not run in Spinel. `rake spinel:check` therefore compares the binaries' answers with
  CRuby on all inputs and examples. Edge cases from the tests are not verified in Spinel.

- **Days 10–12 (added 2026-12-12) confirmed it.** All three compiled unchanged; Spinel gains
  1.1–5.4× warm. Memory-heavy searches (day 10's A\*, like day 9) gain least, a `while` loop
  over a flat Integer array (day 11's former fast version) gains most. One more CRuby-cheap,
  Spinel-expensive method: `Array#any?` without a block scans the whole array, which made day 11's naive
  version 40× slower until it checked `first`/`last` instead.

## 5. Measurement: first be clear about what is measured

- **"How long does it take" has two answers.** A *warm* measurement (one call in a running,
  warmed-up program) corresponds to a long-running service. A *cold* one (the whole process:
  start-up, loading, computation, output) corresponds to how AoC solutions are really run.
  Spinel is 1.3–1.4× faster in the warm state, 7–8× in the cold one. Almost the whole
  difference is CRuby's start-up (~27 ms even for `puts 1`) versus < 1 ms for the binary. Day 8
  is slower in Spinel in the warm state (0.5×), 10× faster in the cold one.
- **Both sides must measure the same thing.** CRuby and Spinel run the same file with the same
  measuring loop (`spinel/runner.rb`). Under CRuby it gives the same numbers as benchmark-ips,
  so it connects to the earlier measurements.
- **The measuring environment can cheat.** The spawned `ruby` inherited the variable
  `RUBYOPT=-rbundler/setup` from `bundle exec` and loaded Bundler on every start-up. CRuby's
  start-up then came out at 71 ms instead of 27 ms. A suspicious number (start-up 2.5× longer
  than a manual try) has to be explained, not written down.
- **Concurrent work spoils the numbers.** Benchmarks from agents running in parallel are
  indicative. Valid numbers came only from sequential re-measurement
  ([`../../docs/benchmarks.md`](../../docs/benchmarks.md)) and waiting for a quiet machine. The load average has to be recorded with the results. The
  fastest batch out of several is more robust against interference than the average.

## 6. Working with agents

- **A model day first, then in parallel.** I wrote day 1 myself (solution, tests, benchmark,
  documentation) and only then started 8 agents on days 2–9. Each got rules: only its own
  4 files, no git, no submitting, numbers are indicative. Within half an hour 8 days were done
  and consistent.
- **Review and `/simplify` see what individual agents cannot.** Each agent knew only its own
  day, so inconsistencies between days were found only by the review: bad input sometimes
  returned `nil`, other times raised `ArgumentError`, and each day handled whitespace
  differently. Tests and benchmarks had ~100 lines of identical code. Shared helpers
  (`assert_part`, `assert_versions_agree`, `Bench.day`) reduced them to one-liners, and the
  test suite went from 3.4 s to 1.8 s.
- **Verify even a small change.** The only bug that all 8 agents reported was caused by me: a
  `# rubocop:disable …` comment at the end of a line "swallowed" the `.print_text` call, so
  `bin/profile` did not print results. I did not run it after the edit.
- **Test the tests.** After rewriting the tests onto the shared helpers I deliberately broke
  day 1 and day 2 and checked that the tests fail. Otherwise a bug in a helper could slip
  through silently everywhere.
- **Only the main agent reads the agents' reports.** Proposals that the user should decide on
  (e.g. fast but less readable variants) have to be brought up explicitly in the reply.

## 7. Sandbox and tools

- The sandbox does not allow `git clone` into the project (writing to a nested `.git`).
  Solution: download the tarball from `codeload.github.com`. `mktemp -d` on macOS ignores
  `TMPDIR`, so Spinel's `make deps` failed and the dependencies had to be unpacked by hand.
- `sysctl` and `ps` are forbidden in the sandbox. The machine's load can be found with `uptime`.
- A security hook blocks code that looks like dumping the whole environment (`ENV.keys`), even
  if it prints nothing. It is better to list the variables explicitly.
- RuboCop stores its cache in `~/.cache`, which the sandbox cannot write to:
  `CacheRootDirectory: tmp`.
- `zsh` does not split `$variable` into words. Loops over a list of commands are better written
  in Ruby.

## 8. Before reaching for a tool, check that it fits

- **Roundhouse converts Rails applications, not general Ruby.** That it does not fit the
  "Ruby → Rust" experiment was clear from the first reading of its README, even before
  planning. The experiment remains open: either a small Rails application as a wrapper, or
  skip it.

## 9. Ruby 4.1 and Ractors (2026-12-28)

Prompted by [ract](https://github.com/thadeu/ract) 1.0, a gem with Go-style `go { }`, channels and
wait groups on top of Ractors, which reports a CPU-bound job four times faster on four cores. Two
questions: does Ruby 4.1 itself make the port faster, and do Ractors help AoC solutions?

Measured on the same kind of VM as [`../../docs/benchmarks.md`](../../docs/benchmarks.md) (x86-64,
32 vCPU, n2-standard-32, load average about 1.0), `rake bench` one run after another, 16:02–16:17 UTC:

| All 23 parts | Ruby 4.0.10 | Ruby 4.1.0 | Ruby 4.1.0 pinned to core 0 |
|---|---|---|---|
| same algorithm | 588 ms | 603 ms | 609 ms |
| best variant of each part | 540 ms | 558 ms | 563 ms |

- **Ruby 4.1.0 is not faster on x86-64: 2.5–3 % slower in total,** at the edge of the run-to-run
  noise (earlier runs agreed within 3 %). Single parts move both ways: day 5 part two 17 % faster,
  day 11 part two 12 % faster, days 1 and 2 13 % slower, day 6 part one's best 22 % slower. On the
  Mac (Apple M4 Pro, arm64; the two versions alternated day by day at load 5–10) 4.1.0 was 12 %
  faster (same algorithm 300 → 268 ms). *Hypothesis:* YJIT's arm64 backend gained more than its
  x86-64 one; not profiled. The port moved to 4.1.0 anyway (user decision, 2026-12-28): the latest
  stable Ruby, and on the reference machine the difference is about noise.
- **CRuby uses one core.** The whole 4.1.0 run pinned to one core with `taskset -c 0` took 1 % longer
  than the unpinned one: its GC and YJIT's compiler run on the main thread.

**Ractors.** Only two days split into independent pieces of milliseconds: day 10 part two (five
regions, each its own search) and day 12 (every level's rooms, which need only the level below).
`lib/advent_of_code/parallel.rb` adds `part_two_parallel` and `part_one_parallel` with plain
Ractors (standard library, no gem: about 70 lines with the helper), outside the solution files,
because Spinel has no Ractors. The cores were limited with `taskset`, the Ractors with `RACTORS`:

| Cores | Day 10 part two: best → parallel | Day 12: reference → parallel |
|---|---|---|
| 1 | 139 → 146 ms (0.95×) | 359 → 387 ms (0.93×) |
| 4 | 139 → 91 ms (1.5×) | 353 → 161 ms (2.2×) |
| 8 | 140 → 87 ms (1.6×) | 355 → 90 ms (3.9×) |
| 32 | 139 → 87 ms (1.6×) | 356 → 91 ms (3.9×) |

- **The gain is capped by the largest piece.** Day 10's largest region alone takes about 60 % of the
  time, so 1.6× is its ceiling at any core count. Day 12 has 36 rooms per level and stops
  gaining at 8 cores.
- **On one core Ractors cost 5–7 %**: creating them and copying the arguments.
- **Little had to change.** Day 10 ran in Ractors untouched; day 12 needed two constants frozen all
  the way down (`Ractor.make_shareable`; `.freeze` freezes only the outer Array or Hash), and both
  days one small extracted method. An error raised inside a Ractor comes back wrapped in
  `Ractor::RemoteError`: the helper raises the original again, so the tests for bad and unsupported
  inputs pass unchanged for the parallel variants.
- **Not a fair row next to the other languages,** which all run single-threaded: with the two
  parallel variants Ruby's best total would drop from 558 to about 241 ms on this VM, below Spinel's
  best, 402 ms, but only because it uses eight cores. The parallel variants are therefore their own
  category, never a "best" twin. The other 21 parts take microseconds to a few milliseconds, too
  little to pay for a Ractor.
