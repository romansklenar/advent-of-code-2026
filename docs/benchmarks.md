# Benchmarks: every language on one quiet machine

Measured on 2026-12-19, 13:27–14:09 UTC, on a dedicated x86-64 cloud VM (32 vCPU, Intel Xeon
2.80 GHz, 125 GiB, Ubuntu 24.04) that ran nothing else: one language after another, with the load
average at about 1.0 (the benchmark itself) for every step except the start of Go's (1-minute load
2.2, falling to 1.1; the toolchains had just been built). It replaces the earlier per-language
comparisons, which were taken on an Apple M4 Pro at load 4–7 with other sessions running.

| Language | Version | Warm harness |
|---|---|---|
| Rust | rustc 1.100.1, `--release` | criterion (`cargo bench --bench dayNN`), its median |
| Go | go 1.27.5 | `go test -bench -count 5`, the median of the five |
| Rattle | compiler `3237c14`, proved O3 builds | `dayNN --bench` (`rattle/aoc`): median of 21 samples of ≥ 10 ms |
| Spinel | 7f5ce427d7 (Ruby AOT, gcc 13.3) | `rake spinel:bench` (the Ruby port's runner) |
| Ruby | CRuby 4.0.10 + YJIT | benchmark-ips (`rake bench`) |

Every port was written from scratch, so a row compares whole solutions (algorithm + language), not
languages on the same code; the notes below say where the algorithms differ most. Each column is
that port's optimised version (for Ruby and Spinel the readable one, not `*_fast`), and every part
starts from the input text, so parsing is included. Scripts: `rattle/scripts/bench-setup.sh`
(toolchains), `rattle/scripts/bench-vm.sh` (the run) and `rattle/scripts/bench-table.py` (these
tables). The inputs went to the VM; the answers and the puzzle texts did not.

## Warm: one call in a running process

| Day | Part | Rust | Go | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 15.5 µs | 89.4 µs | 39.0 µs | 161.9 µs | 428.5 µs | 2.5× |
| 1 | 2 | 14.9 µs | 89.3 µs | 42.9 µs | 162.5 µs | 423.4 µs | 2.9× |
| 2 | 1 | 894 ns | 1.1 µs | 3.8 µs | 4.0 µs | 19.4 µs | 4.2× |
| 2 | 2 | 1.3 µs | 840 ns | 3.0 µs | 1.9 µs | 2.4 µs | 2.3× |
| 3 | 1 | 26.2 µs | 94.2 µs | 4.04 ms | 648.8 µs | 947.5 µs | 154.0× |
| 3 | 2 | 565.8 µs | 1.08 ms | 4.66 ms | 22.25 ms | 16.53 ms | 8.2× |
| 4 | 1 | 96.9 µs | 227.8 µs | 231.7 µs | 1.07 ms | 2.32 ms | 2.4× |
| 4 | 2 | 77.3 µs | 249.1 µs | 257.9 µs | 474.9 µs | 653.6 µs | 3.3× |
| 5 | 1 | 984 ns | 9.2 µs | 3.5 µs | 18.2 µs | 27.9 µs | 3.5× |
| 5 | 2 | 379.5 µs | 491.7 µs | 1.18 ms | 3.90 ms | 3.56 ms | 3.1× |
| 6 | 1 | 75.1 µs | 390.5 µs | 366.1 µs | 1.01 ms | 1.74 ms | 4.9× |
| 6 | 2 | 99.5 µs | 405.2 µs | 360.5 µs | 1.22 ms | 2.09 ms | 3.6× |
| 7 | 1 | 90.4 µs | 1.51 ms | 1.99 ms | 2.63 ms | 5.27 ms | 22.1× |
| 7 | 2 | 463.2 µs | 1.50 ms | 1.99 ms | 2.65 ms | 4.58 ms | 4.3× |
| 8 | 1 | 583 ns | 746 ns | 5.8 µs | 2.6 µs | 6.4 µs | 9.9× |
| 8 | 2 | 395 ns | 1.4 µs | 9.9 µs | 3.4 µs | 7.9 µs | 25.2× |
| 9 | 1 | 841.4 µs | 898.3 µs | 1.53 ms | 14.60 ms | 13.46 ms | 1.8× |
| 9 | 2 | 918.2 µs | 1.47 ms | 3.05 ms | 17.20 ms | 16.42 ms | 3.3× |
| 10 | 1 | 25.3 µs | 330.3 µs | 227.3 µs | 897.8 µs | 1.85 ms | 9.0× |
| 10 | 2 | 25.61 ms | 18.04 ms | 16.67 ms | 161.97 ms | 133.78 ms | 0.7× |
| 11 | 1 | 14.1 µs | 32.1 µs | 24.1 µs | 120.6 µs | 223.4 µs | 1.7× |
| 11 | 2 | 6.02 ms | 125.9 µs | 4.11 ms | 30.25 ms | 52.10 ms | 0.7× |
| 12 | 1 | 15.98 ms | 20.23 ms | 23.84 ms | 223.16 ms | 350.49 ms | 1.5× |
| **all** | | **51.33 ms** | **47.27 ms** | **64.64 ms** | **484.40 ms** | **606.93 ms** | 1.3× |

## Cold: the whole process for a whole day

Every part of the day in one process, start-up included, median of 21 runs, each through `sh -c`
(the same overhead for all; timed by `go/cmd/cold`). Spinel is not in this table: its own cold run
(`rake spinel:cold`) times one part per process, with a start-up of 0.9 ms against CRuby's 48 ms.

| Day | Rust | Go | Rattle | Ruby + YJIT |
|---|---|---|---|---|
| 1 | 1.40 ms | 2.32 ms | 1.08 ms | 266.12 ms |
| 2 | 1.33 ms | 2.04 ms | 0.90 ms | 264.90 ms |
| 3 | 2.06 ms | 3.37 ms | 10.57 ms | 288.18 ms |
| 4 | 1.64 ms | 2.65 ms | 1.75 ms | 270.89 ms |
| 5 | 1.95 ms | 2.71 ms | 2.22 ms | 271.29 ms |
| 6 | 1.62 ms | 3.03 ms | 1.93 ms | 272.72 ms |
| 7 | 2.10 ms | 5.46 ms | 5.29 ms | 290.21 ms |
| 8 | 1.34 ms | 2.03 ms | 0.90 ms | 266.79 ms |
| 9 | 3.49 ms | 4.60 ms | 6.13 ms | 318.66 ms |
| 10 | 42.61 ms | 26.28 ms | 21.42 ms | 439.72 ms |
| 11 | 6.46 ms | 2.36 ms | 7.37 ms | 339.40 ms |
| 12 | 17.54 ms | 23.14 ms | 25.80 ms | 648.24 ms |

Ruby's ~265 ms is mostly loading: `bin/solve` runs under Bundler and the port's library loads
ActiveSupport; CRuby + YJIT itself starts in about 48 ms on this machine.

## Where the algorithms differ most

- **Day 3:** Rattle loops over every pair of trees and looks the other two corners up
  (O(trees²)); Rust reads trees from per-row bit masks (part one: pairs in a row; part two: rows,
  columns and diagonals as masks). The 154× of part one is the algorithm, not the language.
- **Day 1:** Rust counts in a dense array when the IDs are small and keeps three slots; Rattle
  sorts all `(count, id)` pairs.
- **Day 7:** Rust resolves statement by statement in part one and uses union-find with sparse
  elimination in part two; Go and Rattle run Gauss–Jordan elimination (Rattle a sparse,
  incremental one) on the whole input in both parts.
- **Day 10 part two:** all use A* with a bucket queue, but with different lower bounds: Go and
  Rattle the max of single-robot and pair tables of up to 4096 entries, Ruby pair tables of up to
  1024, Rust the farthest robot only (no pair tables), which is the main reason for its lag there.
  The state stores differ too (Rust and Go an array for small states, Rattle a `HashMap`).
- **Day 11 part two:** Go counts forwards with a few hundred boundary deltas; Rust, Ruby and
  Rattle go backwards over tens of thousands of intervals, which is why Go is 30–50× faster there.

So the totals say more about the solutions than about the languages. A same-algorithm comparison
needs one reference algorithm per day, implemented in every port: the proposal is in
[`algorithms.md`](algorithms.md).

