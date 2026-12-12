# Benchmarks: Ruby (CRuby + YJIT) and comparison with Rust

## Current numbers: all 12 days after the readability pass (2026-12-12)

The valid table. Measured on 2026-12-12 at 18:29–18:33 with `bundle exec rake bench`, all 12 days
one after another, after the readability and robustness pass of the same day (see
[`community.md`](community.md) and each `dayNN.md`). Ruby 4.0.10 with `--yjit`, real inputs.
The load average was 3.9–6.4 (other sessions on the machine), so the absolute numbers are a few
percent pessimistic; ratios within the table are reliable. The values come from the
gem-free runner of `rake spinel:bench`, which matches benchmark-ips within a few percent.
Rust: the final criterion numbers from `../../rust/docs/dayNN.md`.

| Day | Part | naive | optimised | fast | naive → optimised | Rust | optimised Ruby / Rust |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 622 µs | 207 µs | – | 3.0× | 14.6 µs | 14× |
| 1 | 2 | 621 µs | 200 µs | – | 3.1× | 14.6 µs | 14× |
| 2 | 1 | 136 µs | 9.77 µs | – | 14× | 0.85 µs | 11× |
| 2 | 2 | 460 µs | 1.29 µs | – | 355× | 0.84 µs | 1.5× |
| 3 | 1 | 39.3 ms | 439 µs | 200 µs | 90× | 18.8 µs | 23× |
| 3 | 2 | 282 ms | 8.54 ms | 4.97 ms | 33× | 313 µs | 27× |
| 4 | 1 | 6.76 ms | 1.28 ms | 611 µs | 5.3× | 43.9 µs | 29× |
| 4 | 2 | 109 ms | 301 µs | 164 µs | 363× | 24.7 µs | 12× |
| 5 | 1 | 836 µs | 12.1 µs | – | 69× | 0.93 µs | 13× |
| 5 | 2 | 28.2 ms | 1.93 ms | – | 15× | 311 µs | 6.2× |
| 6 | 1 | 1.29 ms | 774 µs | – | 1.7× | 42 µs | 18× |
| 6 | 2 | 1.4 ms | 886 µs | – | 1.6× | 54.7 µs | 16× |
| 7 | 1 | 24.9 ms | 1.88 ms | – | 13× | 53.1 µs | 35× |
| 7 | 2 | 25.2 ms | 1.84 ms | – | 14× | 104 µs | 18× |
| 8 | 1 | 5.41 µs | 2.98 µs | – | 1.8× | 0.4 µs | 7.4× |
| 8 | 2 | 26.5 µs | 3.97 µs | – | 6.7× | 0.34 µs | 12× |
| 9 | 1 | 294 ms | 7.21 ms | – | 41× | 268 µs | 27× |
| 9 | 2 | 12.5 ms | 8.41 ms | – | 1.5× | 313 µs | 27× |
| 10 | 1 | 1.17 ms | 982 µs | – | 1.2× | 19 µs | 52× |
| 10 | 2 | 1,207 ms | 76 ms | – | 16× | 12.5 ms | 6.1× |
| 11 | 1 | – | 101 µs | – | – | 1.97 µs | 51× |
| 11 | 2 | 92.4 ms | 23.4 ms | 3.04 ms | 4.0× | 970 µs | 24× |
| 12 | 1 | 691 ms | 164 ms | – | 4.2× | 7.7 ms | 21× |

All 12 days, every part:

- readable optimised versions: Ruby ≈ 299 ms;
- the fastest version of each part (the `_fast` twins of days 3, 4 and 11): ≈ 274 ms;
- Rust: ≈ 23 ms.

What the readability pass cost against the previous tables:

- day 11 part 2 readable: 10.8 → 23.4 ms (no `Frame`; `part_two_fast` stays at 3.0 ms);
- day 7: +20–25 % (strict parsing, no recursion);
- day 6: +12 % (`uniq!` for wires listed twice);
- day 8: 1.2–1.5 → 3.0–4.0 µs (letter by letter instead of runs);
- days 1, 2, 10 and 12 lost their fast twins.

Days 10 and 12 dominate the total.

The sections below are the history of the measurements before the readability pass.

## Before the readability pass (2026-12-09)

Sequential re-measurement on 2026-12-09 after code review and `/simplify`: `bundle exec rake bench`,
days 1–9 one after another, nothing else running (load average 1.8–2.1). Ruby 4.0.10
(arm64-darwin25) with `--yjit`, benchmark-ips (warm-up 1 s, measurement 3 s), real inputs.
This is the baseline CRuby measurement for the later comparison with Spinel (agreed: CRuby + YJIT
vs. Spinel, the variant without YJIT is not measured).

Rust: final criterion medians from `../../rust/docs/dayNN.md` (sequential re-measurement after
simplification, 2026-12-08, day 9 from 2026-12-09). The algorithms differ (we wrote Ruby again
from scratch), so the Ruby/Rust ratio compares whole solutions, not the languages on the same code.

| Day | Part | Ruby naive | Ruby optimised | speed-up | Rust | Ruby / Rust |
|---|---|---|---|---|---|---|
| 1 | 1 | 602 µs | 214 µs | 2.8× | 14.6 µs | 15× |
| 1 | 2 | 601 µs | 216 µs | 2.8× | 14.6 µs | 15× |
| 2 | 1 | 128 µs | 9.7 µs | 13× | 0.85 µs | 11× |
| 2 | 2 | 444 µs | 1.33 µs | 334× | 0.84 µs | 1.6× |
| 3 | 1 | 38.6 ms | 416 µs | 93× | 18.8 µs | 22× |
| 3 | 2 | 270 ms | 8.13 ms | 33× | 313 µs | 26× |
| 4 | 1 | 6.05 ms | 1.17 ms | 5.2× | 43.9 µs | 27× |
| 4 | 2 | 107 ms | 296 µs | 361× | 24.7 µs | 12× |
| 5 | 1 | 787 µs | 13.6 µs | 58× | 0.93 µs | 15× |
| 5 | 2 | 29.3 ms | 1.71 ms | 17× | 311 µs | 5.5× |
| 6 | 1 | 1.15 ms | 665 µs | 1.7× | 42.0 µs | 16× |
| 6 | 2 | 1.27 ms | 806 µs | 1.6× | 54.7 µs | 15× |
| 7 | 1 | 25.2 ms | 1.48 ms | 17× | 53.1 µs | 28× |
| 7 | 2 | 25.1 ms | 1.48 ms | 17× | 104 µs | 14× |
| 8 | 1 | 5.31 µs | 1.24 µs | 4.3× | 0.40 µs | 3.1× |
| 8 | 2 | 3.79 µs | 1.49 µs | 2.5× | 0.34 µs | 4.4× |
| 9 | 1 | 291 ms | 6.98 ms | 42× | 268 µs | 26× |
| 9 | 2 | 12.5 ms | 8.19 ms | 1.5× | 313 µs | 26× |

All 9 days together (optimised versions, both parts): Ruby ≈ 31 ms, Rust ≈ 1.6 ms.

### Days 10–12 (2026-12-12)

Added on 2026-12-12 and measured the same way (`bundle exec rake 'bench[N]'`, days 10–12 one
after another, Ruby 4.0.10 with `--yjit`, real inputs), but on a busier machine: load average
3.9–4.4 (other sessions running), so these numbers are a few percent pessimistic next to the
table above. Day 12 has only part 1. Rust: the final criterion numbers from
`../../rust/docs/dayNN.md`.

| Day | Part | Ruby naive | Ruby optimised | Ruby fast | speed-up naive → optimised | Rust | optimised Ruby / Rust |
|---|---|---|---|---|---|---|---|
| 10 | 1 | 1.11 ms | 940 µs | – | 1.2× | 19.0 µs | 49× |
| 10 | 2 | 1.11 s | 72.3 ms | 60.6 ms | 15× | 12.5 ms | 5.8× |
| 11 | 1 | – | 94.9 µs | – | – | 1.97 µs | 48× |
| 11 | 2 | 86.1 ms | 10.8 ms | 3.01 ms | 8.0× | 0.97 ms | 11× |
| 12 | 1 | 670 ms | 158 ms | 152 ms | 4.2× | 7.7 ms | 21× |

- The fast variants gain 1.19× (day 10), 3.6× (day 11, a flat array of bounds instead of
  `Range` objects) and 1.04× (day 12).
- Day 10 part 1 and day 11 part 1 are mostly parsing, so their naive and optimised versions
  differ little (day 11 part 1 has only one version).
- All 12 days together (optimised versions, every part): Ruby ≈ 274 ms, Rust ≈ 23 ms. Days 10
  and 12 dominate both.

### Fast variants (`part_X_fast`, days 1–4)

The user's decision of 2026-12-09: keep both, the readable optimised version and the fastest
one measured. Variants previously rejected for readability now live as
`part_one_fast` / `part_two_fast` next to `part_one` / `part_two` (tests and `rake bench` pick
them up automatically). A fast version exists only where it is measurably faster on the real
input; day 2 part 2 does not have one (the only faster attempt skipped input validation).

Measured on 2026-12-09 with `bundle exec rake 'bench[N]'`, days 1–4 one after another, but other
agents were working at the same time (load average 3.6–4.2), so the numbers are a few percent
worse than in the table above. The naive and optimised versions are from the same run as the
fast one, so the "fast vs. optimised" ratio is reliable.

| Day | Part | Ruby naive | Ruby optimised | Ruby fast | fast vs. optimised | Rust | fast Ruby / Rust |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 610 µs | 217 µs | 145 µs | 1.50× | 14.6 µs | 9.9× |
| 1 | 2 | 610 µs | 216 µs | 147 µs | 1.47× | 14.6 µs | 10× |
| 2 | 1 | 128 µs | 9.89 µs | 5.59 µs | 1.77× | 0.85 µs | 6.6× |
| 2 | 2 | 450 µs | 1.41 µs | – | – | 0.84 µs | – |
| 3 | 1 | 39.2 ms | 425 µs | 185 µs | 2.3× | 18.8 µs | 9.8× |
| 3 | 2 | 274 ms | 8.18 ms | 4.56 ms | 1.79× | 313 µs | 15× |
| 4 | 1 | 6.14 ms | 1.18 ms | 542 µs | 2.2× | 43.9 µs | 12× |
| 4 | 2 | 107 ms | 296 µs | 170 µs | 1.74× | 24.7 µs | 6.9× |

What they contain: day 1 counts IDs in an array (when the IDs are dense, otherwise `tally`) and
sorts by a single integer key; day 2 reads bytes via `getbyte` and a table instead of an array
from `tr` + `bytes`; days 3 and 4 have `while` loops instead of blocks (`sum`, `each`, `find`,
`times`). With the fast versions of days 1–4 the total for all 9 days drops by about 4.7 ms to
≈ 26 ms.

## What follows

- **The algorithm matters more than the language.** Naive versions are 1–3 orders of magnitude
  slower than the optimised ones in both Ruby and Rust (day 2 part 2: 334×, day 4 part 2:
  361×). The Ruby/Rust gap for the same day is typically 10–30×.
- **Where Ruby is almost as fast as Rust** (day 2 part 2, day 8), the solution is a closed
  formula or a few dozen operations. Much of the time there goes to call overhead and reading
  the input.
- **Where the gap is largest** (days 3, 4, 7, 9: 22–28×), it is tight loops over bytes or
  numbers. Rust compiles them to machine code without type checks and allocations; YJIT only
  partly. This is exactly where Spinel (AOT compilation to C) should show the most.
- **A typical optimisation in Ruby:** move work into methods written in C (`split`, `tally`,
  `tr`, `count`, `byteindex`), allocate less (no arrays as keys in a hot loop) and, with YJIT,
  prefer `while`/`Integer#times` over a block called from C (`step`, `all?`).
  But `while` is the fastest: on day 4, two `while` loops instead of `find`
  and `period.times { return false … }` made the solution 1.7–2.2× faster (a block exited with
  `return`, see `day04.md`). Rejected variants and their measurements are in the individual
  `dayNN.md` files.

The numbers in `dayNN.md` were measured concurrently with the other agents; treat them as
indicative. For the naive and optimised versions the main table above is valid; for the fast
versions of days 1–4 the "Fast variants" table (from a different, more loaded run, so do not
compare the absolute numbers of the two tables directly; ratios within one table are fine).

The comparison of CRuby + YJIT with the Spinel binaries is in [`spinel.md`](spinel.md).
