# Benchmarks: every language on one quiet machine

Measured on 2026-12-19, 18:36–19:09 UTC, on a dedicated x86-64 cloud VM (32 vCPU, Intel Xeon
2.80 GHz, 125 GiB, Ubuntu 24.04) that ran nothing else: one language after another, with the load
average at about 1.0 (the benchmark itself) from Go on. Rust ran first, right after the proved
Rattle build, while the load average (a moving average) was still falling from about 13; the
build had finished and the Bazel server was stopped, so no other work competed.

Two tables, from the same run:

- **Same algorithm**: every port runs the shared reference algorithm of each day
  ([`algorithms.md`](algorithms.md)) in its `part_one`/`part_two`, so a row compares languages.
- **Best per language**: each port's fastest solution, its best variant where it has one (Rust
  `best::`, Go `best.go`, Ruby `*_best`), else its reference. Rattle's best is its reference on every
  day. This is what a determined programmer gets out of each language and its ecosystem.

| Language | Version | Warm harness |
|---|---|---|
| Rust | rustc 1.100.1, `--release` | criterion (`cargo bench --bench dayNN`), its median |
| Go | go 1.27.5 | `go test -bench -count 5`, the median of the five |
| Rattle | compiler `3237c14`, proved O3 builds | `dayNN --bench` (`rattle/aoc`): median of 21 samples of ≥ 10 ms |
| Spinel | 7f5ce427d7 (Ruby AOT, gcc 13.3) | `rake spinel:bench` (the Ruby port's runner) |
| Ruby | CRuby 4.0.10 + YJIT | benchmark-ips (`rake bench`) |

Every part starts from the input text, so parsing is included. Scripts:
`rattle/scripts/bench-setup.sh` (toolchains), `rattle/scripts/bench-vm.sh` (the run) and
`rattle/scripts/bench-table.py` (these tables). The inputs went to the VM; the answers and the
puzzle texts did not.

## Same algorithm: one call in a running process

| Day | Part | Rust | Go | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 69.7 µs | 91.6 µs | 31.1 µs | 161.8 µs | 436.0 µs | 0.4× |
| 1 | 2 | 69.4 µs | 91.0 µs | 31.0 µs | 162.8 µs | 433.1 µs | 0.4× |
| 2 | 1 | 966 ns | 1.4 µs | 2.9 µs | 4.0 µs | 19.6 µs | 3.0× |
| 2 | 2 | 732 ns | 993 ns | 2.7 µs | 1.9 µs | 2.4 µs | 3.7× |
| 3 | 1 | 95.7 µs | 96.4 µs | 50.5 µs | 663.9 µs | 1.02 ms | 0.5× |
| 3 | 2 | 1.53 ms | 1.08 ms | 1.78 ms | 22.08 ms | 16.26 ms | 1.2× |
| 4 | 1 | 218.0 µs | 206.3 µs | 238.8 µs | 726.4 µs | 3.06 ms | 1.1× |
| 4 | 2 | 232.6 µs | 255.0 µs | 254.2 µs | 484.7 µs | 668.4 µs | 1.1× |
| 5 | 1 | 7.1 µs | 11.4 µs | 3.1 µs | 21.2 µs | 32.7 µs | 0.4× |
| 5 | 2 | 1.22 ms | 1.27 ms | 977.9 µs | 3.80 ms | 9.28 ms | 0.8× |
| 6 | 1 | 423.6 µs | 396.9 µs | 360.4 µs | 2.92 ms | 4.69 ms | 0.9× |
| 6 | 2 | 417.7 µs | 398.8 µs | 358.2 µs | 3.63 ms | 5.10 ms | 0.9× |
| 7 | 1 | 685.5 µs | 742.3 µs | 546.0 µs | 2.71 ms | 4.86 ms | 0.8× |
| 7 | 2 | 682.9 µs | 740.8 µs | 545.5 µs | 2.73 ms | 4.78 ms | 0.8× |
| 8 | 1 | 2.6 µs | 3.7 µs | 5.6 µs | 2.9 µs | 20.0 µs | 2.2× |
| 8 | 2 | 4.4 µs | 6.4 µs | 9.8 µs | 5.1 µs | 52.9 µs | 2.2× |
| 9 | 1 | 834.0 µs | 3.48 ms | 1.53 ms | 14.96 ms | 13.42 ms | 1.8× |
| 9 | 2 | 914.6 µs | 3.93 ms | 1.70 ms | 17.75 ms | 16.01 ms | 1.9× |
| 10 | 1 | 77.0 µs | 334.2 µs | 222.2 µs | 912.6 µs | 1.85 ms | 2.9× |
| 10 | 2 | 32.29 ms | 45.20 ms | 17.17 ms | 170.52 ms | 160.25 ms | 0.5× |
| 11 | 1 | 34.8 µs | 32.5 µs | 25.5 µs | 123.5 µs | 229.8 µs | 0.7× |
| 11 | 2 | 75.9 µs | 128.2 µs | 60.7 µs | 506.1 µs | 1.07 ms | 0.8× |
| 12 | 1 | 25.96 ms | 27.84 ms | 22.78 ms | 186.05 ms | 339.90 ms | 0.9× |
| **all** | | **65.85 ms** | **86.35 ms** | **48.69 ms** | **430.93 ms** | **583.44 ms** | 0.7× |

## Best per language: one call in a running process

| Day | Part | Rust | Go | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|
| 1 | 1 | 15.2 µs | 91.6 µs | 31.1 µs | 161.8 µs | 436.0 µs | 2.0× |
| 1 | 2 | 14.9 µs | 91.0 µs | 31.0 µs | 162.8 µs | 433.1 µs | 2.1× |
| 2 | 1 | 966 ns | 1.4 µs | 2.9 µs | 4.0 µs | 19.6 µs | 3.0× |
| 2 | 2 | 732 ns | 993 ns | 2.7 µs | 1.9 µs | 2.4 µs | 3.7× |
| 3 | 1 | 26.4 µs | 96.4 µs | 50.5 µs | 188.9 µs | 345.4 µs | 1.9× |
| 3 | 2 | 578.3 µs | 1.08 ms | 1.78 ms | 4.58 ms | 7.50 ms | 3.1× |
| 4 | 1 | 97.9 µs | 206.3 µs | 238.8 µs | 1.15 ms | 1.04 ms | 2.4× |
| 4 | 2 | 66.5 µs | 255.0 µs | 254.2 µs | 495.0 µs | 430.6 µs | 3.8× |
| 5 | 1 | 1.3 µs | 9.6 µs | 3.1 µs | 20.7 µs | 29.3 µs | 2.4× |
| 5 | 2 | 476.3 µs | 496.4 µs | 977.9 µs | 4.46 ms | 3.46 ms | 2.1× |
| 6 | 1 | 79.8 µs | 396.9 µs | 360.4 µs | 982.1 µs | 1.82 ms | 4.5× |
| 6 | 2 | 99.9 µs | 398.8 µs | 358.2 µs | 1.19 ms | 2.14 ms | 3.6× |
| 7 | 1 | 92.3 µs | 742.3 µs | 546.0 µs | 2.71 ms | 4.86 ms | 5.9× |
| 7 | 2 | 465.6 µs | 740.8 µs | 545.5 µs | 2.73 ms | 4.78 ms | 1.2× |
| 8 | 1 | 809 ns | 751 ns | 5.6 µs | 2.6 µs | 6.3 µs | 7.0× |
| 8 | 2 | 391 ns | 1.4 µs | 9.8 µs | 3.4 µs | 7.8 µs | 25.0× |
| 9 | 1 | 834.0 µs | 904.5 µs | 1.53 ms | 14.96 ms | 13.42 ms | 1.8× |
| 9 | 2 | 914.6 µs | 1.47 ms | 1.70 ms | 17.75 ms | 16.01 ms | 1.9× |
| 10 | 1 | 25.4 µs | 334.2 µs | 222.2 µs | 912.6 µs | 1.85 ms | 8.7× |
| 10 | 2 | 26.86 ms | 18.63 ms | 17.17 ms | 164.49 ms | 136.82 ms | 0.6× |
| 11 | 1 | 14.4 µs | 32.5 µs | 25.5 µs | 123.5 µs | 229.8 µs | 1.8× |
| 11 | 2 | 75.9 µs | 128.2 µs | 60.7 µs | 506.1 µs | 1.07 ms | 0.8× |
| 12 | 1 | 15.92 ms | 20.17 ms | 22.78 ms | 186.05 ms | 339.90 ms | 1.4× |
| **all** | | **46.66 ms** | **46.29 ms** | **48.69 ms** | **403.65 ms** | **536.61 ms** | 1.0× |

## Cold: the whole process for a whole day (the reference)

Every part of the day in one process, start-up included, median of 21 runs, each through `sh -c`
(the same overhead for all; timed by `go/cmd/cold`). Spinel is not in this table: its own cold run
(`rake spinel:cold`) times one part per process, with a start-up of about 1 ms against CRuby's
48 ms.

| Day | Rust | Go | Rattle | Ruby + YJIT |
|---|---|---|---|---|
| 1 | 1.55 ms | 2.35 ms | 1.14 ms | 274.29 ms |
| 2 | 1.46 ms | 2.26 ms | 1.03 ms | 274.47 ms |
| 3 | 3.27 ms | 3.75 ms | 3.07 ms | 297.47 ms |
| 4 | 2.02 ms | 2.81 ms | 1.80 ms | 280.64 ms |
| 5 | 2.82 ms | 3.76 ms | 2.14 ms | 288.06 ms |
| 6 | 2.48 ms | 3.32 ms | 1.95 ms | 290.55 ms |
| 7 | 3.06 ms | 4.03 ms | 2.47 ms | 297.75 ms |
| 8 | 1.46 ms | 2.36 ms | 1.02 ms | 275.41 ms |
| 9 | 3.59 ms | 10.13 ms | 5.13 ms | 324.22 ms |
| 10 | 34.48 ms | 50.53 ms | 21.96 ms | 462.92 ms |
| 11 | 1.71 ms | 2.43 ms | 1.18 ms | 283.73 ms |
| 12 | 28.53 ms | 31.40 ms | 24.63 ms | 644.39 ms |

Ruby's ~275 ms is mostly loading: `bin/solve` runs under Bundler and the port's library loads its
dependencies; CRuby + YJIT itself starts in about 48 ms on this machine.

## Reading the tables

- **Same algorithm: Rattle is fastest in total (48.7 ms), ahead of Rust (65.9 ms) and Go
  (86.4 ms).** The largest gaps are on days with a hash map in the hot path (1, 5, 6, 7, 10). The
  likely reason is the default hasher, not the compiler: Rattle's `HashMap` hashes with a fixed
  seed (`FoldState`, per its `std` README), while Rust's default is SipHash with a random seed, which
  resists crafted keys and costs more per lookup (Go's map, slower still here on day 1, also seeds
  randomly). This was not measured separately. Rust is ahead where the work is arithmetic, bytes and arrays (days 2, 8, 9, 10 part
  one).
- **Best per language: Go (46.3 ms), Rust (46.7 ms) and Rattle (48.7 ms) end up level.** Rust's
  best variants win most single parts, day 12 included (bit masks, FxHash, dense arrays: day 1
  15 µs, day 7 92 µs, day 12 15.9 ms); Go's best variants take day 5 part two and day 8; Rattle,
  whose best is its reference, takes day 10 part two (17.2 ms against Go's 18.6 and Rust's 32.3),
  which costs Rust the lead in total.
- **Ruby: Spinel is about 1.3× faster than CRuby + YJIT in total,** much more on some days (6, 4)
  and slower on others (day 3 part two in the reference). Both are roughly 10× behind the compiled
  ports.
- **Cold: Rattle starts fastest** (a whole day often in about 1 ms), then Rust, then Go; for small
  days start-up is most of the time.
- **Where the reference is slower than a port's best, the difference is the algorithm or a
  language trick that the reference rules out** — that is the point of having both tables.

