# Benchmarks: every language on one quiet machine

Measured on 2026-12-28, 08:25–08:58 UTC, on a dedicated x86-64 cloud VM (32 vCPU, Intel Xeon
2.80 GHz, 125 GiB, Ubuntu 24.04) that ran nothing else: one language after another, with the load
average at about 1.0 (the benchmark itself). Rust ran first, after the proved Rattle build; the Bazel
server was stopped and the run waited until the one-minute load was below 1. This replaces the run of
2026-12-19, which did not have Swift; the other languages' totals came out within 3 % of it.

**Cores.** Every solution is single-threaded: no port uses threads, goroutines, Ractors or tasks in
its solutions or benchmarks (the Rust template's threads only run `cargo solve` processes). The run
was *not* pinned to one core, though: no `taskset`, and Go ran with its default `GOMAXPROCS` (32).
So a solution's own code uses one core, but a runtime may do background work on the idle ones.
Go's garbage collector does: its concurrent mark workers run beside the program, which helps Go
most on its allocation-heavy parts. CRuby's GC and YJIT's compilation run on the main thread;
Rust, Swift and Rattle have no collector; Spinel's runtime was not checked. A strict one-core run
of every language (`taskset -c 0`, `GOMAXPROCS=1`) has not been made; for Ruby alone it was
(2026-12-28): pinned to one core, its whole run took 1 % longer, so CRuby gains nothing from the
idle cores ([`../ruby/docs/lessons.md`](../ruby/docs/lessons.md), section 9).

Two tables, from the same run:

- **Same algorithm**: every port runs the shared reference algorithm of each day
  ([`algorithms.md`](algorithms.md)) in its `part_one`/`part_two`, so a row compares languages.
- **Best per language**: each port's fastest solution, its best variant where it has one (Rust
  `best::`, Go `best.go`, Swift `DayNNBest.swift`, Ruby `*_best`), else its reference. Rattle's best
  is its reference on every day. This is what a determined programmer gets out of each language and its ecosystem.

| Language | Version | Warm harness |
|---|---|---|
| Rust | rustc 1.101.0, `--release` | criterion (`cargo bench --bench dayNN`), its median |
| Go | go 1.27.5 | `go test -bench -count 5`, the median of the five |
| Swift | swift 6.4.2, `-c release --static-swift-stdlib` | `bench`: median of 21 samples of ≥ 10 ms |
| Rattle | compiler `3237c14`, proved O3 builds | `dayNN --bench` (`rattle/aoc`): median of 21 samples of ≥ 10 ms |
| Spinel | 7f5ce427d7 (Ruby AOT, gcc 13.3) | `rake spinel:bench` (the Ruby port's runner) |
| Ruby | CRuby 4.0.10 + YJIT (the port is on 4.1.0 since; on this VM 2.5 % slower in total, see below) | benchmark-ips (`rake bench`) |

Every part starts from the input text, so parsing is included. Scripts:
`rattle/scripts/bench-setup.sh` (toolchains), `rattle/scripts/bench-vm.sh` (the run) and
`rattle/scripts/bench-table.py` (these tables). The inputs went to the VM; the answers and the
puzzle texts did not.

## Same algorithm: one call in a running process

| Day | Part | Rust | Go | Swift | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 75.5 µs | 91.8 µs | 257.3 µs | 31.1 µs | 161.2 µs | 430.4 µs | 0.4× |
| 1 | 2 | 75.2 µs | 91.7 µs | 241.2 µs | 31.0 µs | 161.8 µs | 427.2 µs | 0.4× |
| 2 | 1 | 1.1 µs | 1.5 µs | 8.8 µs | 3.0 µs | 4.0 µs | 19.5 µs | 2.8× |
| 2 | 2 | 729 ns | 992 ns | 7.5 µs | 2.7 µs | 1.9 µs | 2.4 µs | 3.7× |
| 3 | 1 | 94.1 µs | 102.5 µs | 117.0 µs | 47.4 µs | 664.9 µs | 992.7 µs | 0.5× |
| 3 | 2 | 1.48 ms | 1.09 ms | 1.64 ms | 1.80 ms | 22.14 ms | 16.38 ms | 1.2× |
| 4 | 1 | 211.1 µs | 205.8 µs | 658.6 µs | 237.6 µs | 720.7 µs | 2.97 ms | 1.1× |
| 4 | 2 | 228.6 µs | 255.1 µs | 697.5 µs | 254.5 µs | 483.8 µs | 663.9 µs | 1.1× |
| 5 | 1 | 7.0 µs | 11.8 µs | 17.6 µs | 3.1 µs | 21.2 µs | 34.5 µs | 0.4× |
| 5 | 2 | 1.23 ms | 1.27 ms | 1.94 ms | 975.8 µs | 3.75 ms | 9.23 ms | 0.8× |
| 6 | 1 | 418.7 µs | 405.1 µs | 1.73 ms | 357.2 µs | 2.77 ms | 4.57 ms | 0.9× |
| 6 | 2 | 420.3 µs | 411.5 µs | 1.74 ms | 356.9 µs | 3.56 ms | 4.97 ms | 0.8× |
| 7 | 1 | 686.5 µs | 756.8 µs | 1.60 ms | 545.1 µs | 2.64 ms | 5.08 ms | 0.8× |
| 7 | 2 | 683.8 µs | 756.8 µs | 1.57 ms | 545.6 µs | 2.62 ms | 4.96 ms | 0.8× |
| 8 | 1 | 2.6 µs | 3.7 µs | 6.9 µs | 5.6 µs | 3.0 µs | 19.6 µs | 2.2× |
| 8 | 2 | 4.3 µs | 6.3 µs | 9.4 µs | 9.8 µs | 5.1 µs | 52.2 µs | 2.3× |
| 9 | 1 | 839.4 µs | 3.52 ms | 2.72 ms | 1.53 ms | 14.86 ms | 13.32 ms | 1.8× |
| 9 | 2 | 919.1 µs | 3.98 ms | 3.02 ms | 1.71 ms | 17.68 ms | 15.95 ms | 1.9× |
| 10 | 1 | 91.9 µs | 343.4 µs | 238.8 µs | 216.6 µs | 900.6 µs | 1.85 ms | 2.4× |
| 10 | 2 | 31.27 ms | 46.57 ms | 47.05 ms | 16.85 ms | 166.26 ms | 158.12 ms | 0.5× |
| 11 | 1 | 35.6 µs | 35.1 µs | 176.4 µs | 25.4 µs | 124.1 µs | 225.7 µs | 0.7× |
| 11 | 2 | 79.8 µs | 129.9 µs | 354.1 µs | 60.4 µs | 504.9 µs | 1.06 ms | 0.8× |
| 12 | 1 | 26.45 ms | 27.81 ms | 35.26 ms | 22.75 ms | 186.04 ms | 339.64 ms | 0.9× |
| **all** | | **65.31 ms** | **87.85 ms** | **101.06 ms** | **48.35 ms** | **426.08 ms** | **580.97 ms** | 0.7× |

## Best per language: one call in a running process

| Day | Part | Rust | Go | Swift | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 15.1 µs | 91.8 µs | 257.3 µs | 31.1 µs | 161.2 µs | 430.4 µs | 2.1× |
| 1 | 2 | 15.2 µs | 91.7 µs | 241.2 µs | 31.0 µs | 161.8 µs | 427.2 µs | 2.0× |
| 2 | 1 | 1.1 µs | 1.5 µs | 8.8 µs | 3.0 µs | 4.0 µs | 19.5 µs | 2.8× |
| 2 | 2 | 729 ns | 992 ns | 7.5 µs | 2.7 µs | 1.9 µs | 2.4 µs | 3.7× |
| 3 | 1 | 27.1 µs | 102.5 µs | 117.0 µs | 47.4 µs | 189.4 µs | 344.8 µs | 1.7× |
| 3 | 2 | 596.9 µs | 1.09 ms | 1.64 ms | 1.80 ms | 4.55 ms | 7.52 ms | 3.0× |
| 4 | 1 | 99.3 µs | 205.8 µs | 658.6 µs | 237.6 µs | 1.13 ms | 1.02 ms | 2.4× |
| 4 | 2 | 95.5 µs | 255.1 µs | 697.5 µs | 254.5 µs | 494.4 µs | 432.8 µs | 2.7× |
| 5 | 1 | 1.3 µs | 9.9 µs | 17.6 µs | 3.1 µs | 20.6 µs | 29.1 µs | 2.4× |
| 5 | 2 | 488.2 µs | 497.4 µs | 823.5 µs | 975.8 µs | 4.45 ms | 3.54 ms | 2.0× |
| 6 | 1 | 89.2 µs | 405.1 µs | 1.73 ms | 357.2 µs | 970.6 µs | 1.81 ms | 4.0× |
| 6 | 2 | 117.0 µs | 411.5 µs | 1.74 ms | 356.9 µs | 1.18 ms | 2.10 ms | 3.1× |
| 7 | 1 | 104.5 µs | 756.8 µs | 1.60 ms | 545.1 µs | 2.64 ms | 5.08 ms | 5.2× |
| 7 | 2 | 462.9 µs | 756.8 µs | 1.57 ms | 545.6 µs | 2.62 ms | 4.96 ms | 1.2× |
| 8 | 1 | 802 ns | 752 ns | 6.9 µs | 5.6 µs | 2.6 µs | 6.1 µs | 7.0× |
| 8 | 2 | 391 ns | 1.4 µs | 9.4 µs | 9.8 µs | 3.4 µs | 7.6 µs | 25.0× |
| 9 | 1 | 839.4 µs | 907.9 µs | 2.72 ms | 1.53 ms | 14.86 ms | 13.32 ms | 1.8× |
| 9 | 2 | 919.1 µs | 1.48 ms | 3.02 ms | 1.71 ms | 17.68 ms | 15.95 ms | 1.9× |
| 10 | 1 | 25.1 µs | 343.4 µs | 238.8 µs | 216.6 µs | 900.6 µs | 1.85 ms | 8.6× |
| 10 | 2 | 25.87 ms | 20.02 ms | 16.89 ms | 16.85 ms | 162.96 ms | 136.31 ms | 0.7× |
| 11 | 1 | 13.3 µs | 35.1 µs | 176.4 µs | 25.4 µs | 124.1 µs | 225.7 µs | 1.9× |
| 11 | 2 | 79.8 µs | 129.9 µs | 354.1 µs | 60.4 µs | 504.9 µs | 1.06 ms | 0.8× |
| 12 | 1 | 15.83 ms | 20.19 ms | 35.26 ms | 22.75 ms | 186.04 ms | 339.64 ms | 1.4× |
| **all** | | **45.69 ms** | **47.78 ms** | **69.78 ms** | **48.35 ms** | **401.65 ms** | **536.09 ms** | 1.1× |

## Cold: the whole process for a whole day (the reference)

Every part of the day in one process, start-up included, median of 21 runs, each through `sh -c`
(the same overhead for all; timed by `go/cmd/cold`). Spinel is not in this table: its own cold run
(`rake spinel:cold`) times one part per process, with a start-up of about 1 ms against CRuby's
48 ms.

| Day | Rust | Go | Swift | Rattle | Ruby + YJIT |
|---|---|---|---|---|---|
| 1 | 1.52 ms | 2.53 ms | 3.11 ms | 1.04 ms | 266.74 ms |
| 2 | 1.43 ms | 2.22 ms | 2.46 ms | 0.97 ms | 267.68 ms |
| 3 | 3.21 ms | 3.52 ms | 4.37 ms | 2.93 ms | 289.06 ms |
| 4 | 2.03 ms | 2.83 ms | 4.17 ms | 1.75 ms | 272.59 ms |
| 5 | 2.59 ms | 3.65 ms | 4.51 ms | 2.10 ms | 280.08 ms |
| 6 | 2.32 ms | 3.40 ms | 6.16 ms | 1.99 ms | 280.31 ms |
| 7 | 2.89 ms | 4.05 ms | 5.83 ms | 2.40 ms | 290.72 ms |
| 8 | 1.37 ms | 2.30 ms | 2.48 ms | 0.98 ms | 267.42 ms |
| 9 | 3.52 ms | 10.21 ms | 11.65 ms | 5.02 ms | 317.74 ms |
| 10 | 33.35 ms | 52.14 ms | 53.90 ms | 21.64 ms | 456.89 ms |
| 11 | 1.50 ms | 2.61 ms | 3.06 ms | 1.13 ms | 274.43 ms |
| 12 | 28.23 ms | 31.54 ms | 39.93 ms | 24.69 ms | 627.92 ms |

Ruby's ~275 ms is mostly loading: `bin/solve` runs under Bundler and the port's library loads its
dependencies; CRuby + YJIT itself starts in about 48 ms on this machine.

## Reading the tables

- **Same algorithm: Rattle is fastest in total (48.4 ms), ahead of Rust (65.3 ms), Go (87.9 ms) and
  Swift (101.1 ms).** Rattle's largest gaps are on days with a hash map in the hot path (1, 5, 6, 7, 10).
  The likely reason is the default hasher, not the compiler: Rattle's `HashMap` hashes with a fixed
  seed (`FoldState`, per its `std` README), while Rust's default is SipHash with a random seed, which
  resists crafted keys and costs more per lookup (Go's map, slower still here on day 1, also seeds
  randomly, and Swift's Dictionary uses SipHash with a random seed). This was not measured separately.
  Rust is ahead where the work is arithmetic, bytes and arrays (days 2, 8, 9, 10 part one).
- **Swift is 1.2× slower than Go in total, but the total hides two sides.** On the days that are mostly
  text it is 2–8× slower than Go (1, 2, 4, 6, 7, 11), slower even than Spinel on days 1, 2 and 8, day 4 part
  two and day 11 part one; on day 9 it beats Go's reference, and on day 10 it is level with it.
- **Best per language: Rust (45.7 ms), Go (47.8 ms) and Rattle (48.4 ms) end up level; Swift follows
  (69.8 ms).** Rust's best variants win most single parts, day 12 included (bit masks, FxHash, dense
  arrays: day 1 15 µs, day 7 105 µs, day 12 15.8 ms); Go's best takes day 8 part one; Rattle, whose best
  is its reference, takes day 10 part two (16.9 ms), level with Swift's best (16.9 ms) and ahead of
  Go's 20.0 and Rust's 25.9. Swift has only two best variants (day 5 and day 10 part two), and day 12
  alone costs it 15 ms against Go and 19 ms against Rust.
- **Ruby: Spinel is about 1.3× faster than CRuby + YJIT in total,** much more on some days (6, 4)
  and slower on others (day 3 part two in the reference). Both are roughly 10× behind the compiled
  ports.
- **Cold: Rattle starts fastest** (a whole day often in about 1 ms), then Rust, then Go and Swift (about
  2.3 and 2.5 ms on the shortest days); for small days start-up is most of the time.
- **Where the reference is slower than a port's best, the difference is the algorithm or a
  language trick that the reference rules out** — that is the point of having both tables.

## Ruby on more cores: Ractors (2026-12-28)

Every table above is single-threaded. Ruby 4.1's Ractors run Ruby code on several cores at once, so
the Ruby port has parallel variants of the two days that split into independent pieces: day 10 part
two on 4+ cores 139 → 87 ms (1.6×, capped by its largest region), day 12 on 8+ cores 356 → 91 ms
(3.9×); on one core they cost 5–7 %. With them Ruby's best total would be about 241 ms instead of
558 ms, which is a different category, not a row to compare: the other ports could split these days
the same way. Ruby 4.1.0 itself was 2.5 % slower than 4.0.10 in total on this VM (588 → 603 ms, same
algorithm). Details: [`../ruby/docs/lessons.md`](../ruby/docs/lessons.md), section 9.
