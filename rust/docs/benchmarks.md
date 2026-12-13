# Rust timings in one run (2026-12-13)

All parts measured in one session after the simplification of 2026-12-13, so they can be set
against the Go and Ruby ports (`../../EXPERIMENT.md`, `../../go/docs/benchmarks.md`). The per-day
notes (`dayNN.md`) keep their own, more careful measurements; where the two differ, trust the
per-day notes for absolute values and this table for a same-run comparison.

- Commit `1d13d84`, answers test 23/23. Measured by the Go session on 2026-12-13, 02:20–02:34,
  interleaved per day with Go's benchmarks. Load average 4.4–7.6 on 12 cores.
- Warm: criterion median, `cargo bench --bench dayNN -- 'part_(one|two)$'`, release build.
- Cold: one whole process per day, the median of 20 runs.

| Day | `part_one` | `part_two` | Cold (process) |
|---|---|---|---|
| 1 | 14.64 µs | 14.73 µs | 3.5–6.1 ms |
| 2 | 0.84 µs | 1.41 µs | 〃 |
| 3 | 18.46 µs | 306.98 µs | 〃 |
| 4 | 43.55 µs | 24.53 µs | 〃 |
| 5 | 0.92 µs | 307.43 µs | 〃 |
| 6 | 42.99 µs | 56.41 µs | 〃 |
| 7 | 51.25 µs | 222.07 µs | 〃 |
| 8 | 0.40 µs | 0.34 µs | 〃 |
| 9 | 463.26 µs | 526.88 µs | 〃 |
| 10 | 26.08 µs | 18.14 ms | 26.0 ms |
| 11 | 16.11 µs | 1.55 ms | 3.5–6.1 ms |
| 12 | 11.78 ms | – | 16.5 ms |
| **Total** | | **33.6 ms** | **90 ms** |

**The machine was contended.** Days 1–6 match the per-day notes within 1 %. The memory-heavy
parts are 50–70 % above them, and so are days 7 and 11: for example day 7 part two took 222 µs
here against 148 µs in the A/B run, and day 10 part two 18.1 ms against 12.4–12.6 ms. Go's
memory-heavy parts were about 1.5× slower in the same run too. So these differences come from
the load, not from a regression in the code. The warm total on a quiet machine is ≈ 22.9 ms
(`lessons.md`, section 6).
