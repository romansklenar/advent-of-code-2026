# Benchmarks: every language on one quiet machine

Measured on 2026-12-28, 18:08–18:47 UTC, on a dedicated x86-64 cloud VM (32 vCPU, Intel Xeon
2.80 GHz, 125 GiB, Ubuntu 24.04) that ran nothing else: one language after another, with the load
average at about 1.0 (the benchmark itself). Rust ran first, after the proved Rattle build; the Bazel
server was stopped and the run waited until the one-minute load was below 1. This replaces the run of
the same morning, which did not have Kotlin: the totals of Rust, Go, Swift and Rattle came out within
1 % of it, Spinel's within 3 %, and Ruby's 4 % higher, now with Ruby 4.1.0.

**Cores.** Every solution is single-threaded: no port uses threads, goroutines, Ractors or tasks in
its solutions or benchmarks (the Rust template's threads only run `cargo solve` processes). The run
was *not* pinned to one core, though: no `taskset`, and Go ran with its default `GOMAXPROCS` (32).
So a solution's own code uses one core, but a runtime may do background work on the idle ones.
Go's garbage collector does: its concurrent mark workers run beside the program, which helps Go
most on its allocation-heavy parts. So do the JVM's G1 collector and JIT compiler, and the collector of
Kotlin/Native: while the samples were taken, the whole process used 0.97–1.13 (JVM) and 1.01–1.26 (native)
seconds of processor time per second. CRuby's GC and YJIT's compilation run on the main thread;
Rust, Swift and Rattle have no collector; Spinel's runtime was not checked. A strict one-core run
of every language (`taskset -c 0`, `GOMAXPROCS=1`) has not been made; for Ruby alone it was
(2026-12-28): pinned to one core, its whole run took 1 % longer, so CRuby gains nothing from the
idle cores ([`../ruby/docs/lessons.md`](../ruby/docs/lessons.md), section 9).

Two tables, from the same run:

- **Same algorithm**: every port runs the shared reference algorithm of each day
  ([`algorithms.md`](algorithms.md)) in its `part_one`/`part_two`, so a row compares languages.
- **Best per language**: each port's fastest solution, its best variant where it has one (Rust
  `best::`, Go `best.go`, Swift `DayNNBest.swift`, Kotlin `DayNNBest.kt`, Ruby `*_best`), else its reference. Rattle's best
  is its reference on every day. This is what a determined programmer gets out of each language and its ecosystem.

| Language | Version | Warm harness |
|---|---|---|
| Rust | rustc 1.101.0, `--release` | criterion (`cargo bench --bench dayNN`), its median |
| Go | go 1.27.5 | `go test -bench -count 5`, the median of the five |
| Swift | swift 6.4.2, `-c release --static-swift-stdlib` | `bench`: median of 21 samples of ≥ 10 ms |
| Kotlin/JVM | Kotlin 2.5.0, Temurin JDK 25.0.5.1, default settings (G1, 32 cores visible, a heap of up to a quarter of the 125 GiB) | `bench`: each version in a new JVM, warmed up for 3–10 s until five rounds of 0.5 s agree within 3 %, then the median of 21 samples of ≥ 10 ms (5 for calls over 100 ms) |
| Kotlin/Native | Kotlin 2.5.0, release build of the same sources | the same `bench` |
| Rattle | compiler `3237c14`, proved O3 builds | `dayNN --bench` (`rattle/aoc`): median of 21 samples of ≥ 10 ms |
| Spinel | 7f5ce427d7 (Ruby AOT, gcc 13.3) | `rake spinel:bench` (the Ruby port's runner) |
| Ruby | CRuby 4.1.0 + YJIT | benchmark-ips (`rake bench`) |

Every part starts from the input text, so parsing is included. Scripts:
`rattle/scripts/bench-setup.sh` (toolchains), `rattle/scripts/bench-vm.sh` (the run) and
`rattle/scripts/bench-table.py` (these tables). The inputs went to the VM; the answers and the
puzzle texts did not.

## Same algorithm: one call in a running process

| Day | Part | Rust | Go | Swift | Kotlin/JVM | Kotlin/Native | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 75.4 µs | 91.8 µs | 257.0 µs | 93.7 µs | 293.4 µs | 31.3 µs | 161.4 µs | 486.4 µs | 0.4× |
| 1 | 2 | 75.2 µs | 91.9 µs | 242.0 µs | 94.0 µs | 315.4 µs | 31.2 µs | 162.3 µs | 488.6 µs | 0.4× |
| 2 | 1 | 1.1 µs | 1.5 µs | 8.7 µs | 26.2 µs | 75.1 µs | 3.0 µs | 4.0 µs | 23.9 µs | 2.7× |
| 2 | 2 | 745 ns | 992 ns | 7.5 µs | 19.7 µs | 68.0 µs | 3.0 µs | 1.9 µs | 2.3 µs | 4.0× |
| 3 | 1 | 93.9 µs | 103.2 µs | 112.8 µs | 173.4 µs | 212.9 µs | 47.5 µs | 662.9 µs | 1.02 ms | 0.5× |
| 3 | 2 | 1.48 ms | 1.09 ms | 1.65 ms | 2.02 ms | 2.70 ms | 1.75 ms | 22.04 ms | 17.43 ms | 1.2× |
| 4 | 1 | 211.6 µs | 205.8 µs | 666.5 µs | 577.0 µs | 1.39 ms | 239.7 µs | 722.1 µs | 3.08 ms | 1.1× |
| 4 | 2 | 229.3 µs | 255.2 µs | 696.4 µs | 550.5 µs | 1.21 ms | 255.5 µs | 482.5 µs | 747.5 µs | 1.1× |
| 5 | 1 | 7.0 µs | 11.6 µs | 17.7 µs | 6.9 µs | 30.6 µs | 3.1 µs | 21.2 µs | 30.6 µs | 0.4× |
| 5 | 2 | 1.22 ms | 1.27 ms | 1.86 ms | 2.05 ms | 10.64 ms | 975.4 µs | 3.75 ms | 7.33 ms | 0.8× |
| 6 | 1 | 419.1 µs | 401.9 µs | 1.75 ms | 745.4 µs | 1.96 ms | 359.7 µs | 2.79 ms | 4.55 ms | 0.9× |
| 6 | 2 | 420.2 µs | 402.5 µs | 1.73 ms | 749.9 µs | 1.99 ms | 359.2 µs | 3.52 ms | 4.95 ms | 0.9× |
| 7 | 1 | 684.0 µs | 758.1 µs | 1.61 ms | 769.0 µs | 2.14 ms | 546.2 µs | 2.62 ms | 4.60 ms | 0.8× |
| 7 | 2 | 682.1 µs | 757.6 µs | 1.58 ms | 776.4 µs | 2.09 ms | 547.4 µs | 2.62 ms | 4.55 ms | 0.8× |
| 8 | 1 | 2.6 µs | 3.7 µs | 7.0 µs | 4.0 µs | 6.2 µs | 5.7 µs | 2.9 µs | 21.3 µs | 2.2× |
| 8 | 2 | 4.3 µs | 6.4 µs | 9.5 µs | 6.5 µs | 8.7 µs | 9.8 µs | 5.1 µs | 54.0 µs | 2.3× |
| 9 | 1 | 844.3 µs | 3.49 ms | 2.70 ms | 1.63 ms | 2.39 ms | 1.54 ms | 14.78 ms | 14.28 ms | 1.8× |
| 9 | 2 | 915.2 µs | 3.94 ms | 3.02 ms | 2.33 ms | 3.02 ms | 1.71 ms | 17.59 ms | 16.79 ms | 1.9× |
| 10 | 1 | 79.4 µs | 341.7 µs | 240.0 µs | 429.1 µs | 1.44 ms | 221.3 µs | 901.9 µs | 1.97 ms | 2.8× |
| 10 | 2 | 31.14 ms | 46.81 ms | 46.78 ms | 65.49 ms | 174.95 ms | 16.77 ms | 163.34 ms | 162.55 ms | 0.5× |
| 11 | 1 | 36.4 µs | 34.6 µs | 175.0 µs | 39.9 µs | 131.8 µs | 25.4 µs | 123.1 µs | 206.1 µs | 0.7× |
| 11 | 2 | 78.6 µs | 128.9 µs | 349.3 µs | 275.8 µs | 1.00 ms | 60.0 µs | 504.6 µs | 956.0 µs | 0.8× |
| 12 | 1 | 26.57 ms | 27.83 ms | 35.28 ms | 36.14 ms | 92.61 ms | 22.73 ms | 196.29 ms | 355.81 ms | 0.9× |
| **all** | | **65.28 ms** | **88.03 ms** | **100.75 ms** | **115.00 ms** | **300.67 ms** | **48.22 ms** | **433.10 ms** | **601.93 ms** | 0.7× |

## Best per language: one call in a running process

| Day | Part | Rust | Go | Swift | Kotlin/JVM | Kotlin/Native | Rattle | Spinel | Ruby + YJIT | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 15.2 µs | 91.8 µs | 257.0 µs | 93.7 µs | 293.4 µs | 31.3 µs | 161.4 µs | 486.4 µs | 2.1× |
| 1 | 2 | 15.0 µs | 91.9 µs | 242.0 µs | 94.0 µs | 315.4 µs | 31.2 µs | 162.3 µs | 488.6 µs | 2.1× |
| 2 | 1 | 1.1 µs | 1.5 µs | 8.7 µs | 26.2 µs | 75.1 µs | 3.0 µs | 4.0 µs | 23.9 µs | 2.7× |
| 2 | 2 | 745 ns | 992 ns | 7.5 µs | 19.7 µs | 68.0 µs | 3.0 µs | 1.9 µs | 2.3 µs | 4.0× |
| 3 | 1 | 27.2 µs | 103.2 µs | 112.8 µs | 173.4 µs | 212.9 µs | 47.5 µs | 189.0 µs | 337.3 µs | 1.7× |
| 3 | 2 | 596.2 µs | 1.09 ms | 1.65 ms | 2.02 ms | 2.70 ms | 1.75 ms | 4.54 ms | 7.42 ms | 2.9× |
| 4 | 1 | 99.2 µs | 205.8 µs | 666.5 µs | 577.0 µs | 1.39 ms | 239.7 µs | 1.13 ms | 1.09 ms | 2.4× |
| 4 | 2 | 95.4 µs | 255.2 µs | 696.4 µs | 550.5 µs | 1.21 ms | 255.5 µs | 492.2 µs | 452.8 µs | 2.7× |
| 5 | 1 | 1.2 µs | 9.8 µs | 17.7 µs | 6.9 µs | 30.6 µs | 3.1 µs | 20.5 µs | 26.8 µs | 2.6× |
| 5 | 2 | 488.7 µs | 496.5 µs | 824.0 µs | 2.05 ms | 10.64 ms | 975.4 µs | 4.46 ms | 3.63 ms | 2.0× |
| 6 | 1 | 89.7 µs | 401.9 µs | 1.75 ms | 745.4 µs | 1.96 ms | 359.7 µs | 973.0 µs | 2.08 ms | 4.0× |
| 6 | 2 | 116.8 µs | 402.5 µs | 1.73 ms | 749.9 µs | 1.99 ms | 359.2 µs | 1.18 ms | 2.25 ms | 3.1× |
| 7 | 1 | 95.8 µs | 758.1 µs | 1.61 ms | 769.0 µs | 2.14 ms | 546.2 µs | 2.62 ms | 4.60 ms | 5.7× |
| 7 | 2 | 461.7 µs | 757.6 µs | 1.58 ms | 776.4 µs | 2.09 ms | 547.4 µs | 2.62 ms | 4.55 ms | 1.2× |
| 8 | 1 | 802 ns | 751 ns | 7.0 µs | 4.0 µs | 6.2 µs | 5.7 µs | 2.6 µs | 5.9 µs | 7.1× |
| 8 | 2 | 392 ns | 1.4 µs | 9.5 µs | 6.5 µs | 8.7 µs | 9.8 µs | 3.4 µs | 7.4 µs | 25.0× |
| 9 | 1 | 844.3 µs | 903.8 µs | 2.70 ms | 1.63 ms | 2.39 ms | 1.54 ms | 14.78 ms | 14.28 ms | 1.8× |
| 9 | 2 | 915.2 µs | 1.47 ms | 3.02 ms | 2.33 ms | 3.02 ms | 1.71 ms | 17.59 ms | 16.79 ms | 1.9× |
| 10 | 1 | 25.1 µs | 341.7 µs | 240.0 µs | 429.1 µs | 1.44 ms | 221.3 µs | 901.9 µs | 1.97 ms | 8.8× |
| 10 | 2 | 25.51 ms | 20.22 ms | 16.61 ms | 31.16 ms | 76.04 ms | 16.77 ms | 165.53 ms | 141.28 ms | 0.7× |
| 11 | 1 | 13.0 µs | 34.6 µs | 175.0 µs | 39.9 µs | 131.8 µs | 25.4 µs | 123.1 µs | 206.1 µs | 2.0× |
| 11 | 2 | 78.6 µs | 128.9 µs | 349.3 µs | 275.8 µs | 1.00 ms | 60.0 µs | 504.6 µs | 956.0 µs | 0.8× |
| 12 | 1 | 15.77 ms | 20.22 ms | 35.28 ms | 7.85 ms | 12.62 ms | 22.73 ms | 196.29 ms | 355.81 ms | 1.4× |
| **all** | | **45.27 ms** | **47.99 ms** | **69.54 ms** | **52.38 ms** | **121.77 ms** | **48.22 ms** | **414.28 ms** | **558.74 ms** | 1.1× |

## Cold: the whole process for a whole day (the reference)

Every part of the day in one process, start-up included, median of 21 runs, each through `sh -c`
(the same overhead for all; timed by `go/cmd/cold`). Spinel is not in this table: its own cold run
(`rake spinel:cold`) times one part per process, with a start-up of about 1 ms against CRuby's
33 ms.

| Day | Rust | Go | Swift | Kotlin/JVM | JVM + AOT cache | Kotlin/Native | Rattle | Ruby, no YJIT¹ |
|---|---|---|---|---|---|---|---|---|
| start-up only | – | – | – | 70.88 ms | 44.50 ms | 1.97 ms | – | – |
| 1 | 1.49 ms | 2.48 ms | 3.09 ms | 145.73 ms | 54.08 ms | 4.32 ms | 1.05 ms | 101.75 ms |
| 2 | 1.25 ms | 2.26 ms | 2.37 ms | 138.95 ms | 49.06 ms | 3.17 ms | 0.93 ms | 100.88 ms |
| 3 | 3.15 ms | 3.71 ms | 4.22 ms | 155.83 ms | 64.37 ms | 5.91 ms | 2.91 ms | 164.53 ms |
| 4 | 1.92 ms | 2.77 ms | 3.90 ms | 152.56 ms | 64.93 ms | 6.51 ms | 1.74 ms | 111.02 ms |
| 5 | 2.75 ms | 3.69 ms | 4.46 ms | 163.32 ms | 66.95 ms | 17.36 ms | 1.99 ms | 118.69 ms |
| 6 | 2.45 ms | 3.38 ms | 6.46 ms | 167.69 ms | 74.47 ms | 9.49 ms | 1.98 ms | 115.10 ms |
| 7 | 2.90 ms | 3.97 ms | 6.11 ms | 160.04 ms | 70.20 ms | 8.51 ms | 2.37 ms | 113.40 ms |
| 8 | 1.27 ms | 2.20 ms | 2.39 ms | 140.46 ms | 47.78 ms | 2.62 ms | 0.93 ms | 100.97 ms |
| 9 | 3.49 ms | 10.03 ms | 11.33 ms | 189.42 ms | 86.14 ms | 9.16 ms | 4.72 ms | 181.04 ms |
| 10 | 33.92 ms | 51.69 ms | 53.84 ms | 311.38 ms | 177.15 ms | 155.54 ms | 21.48 ms | 609.97 ms |
| 11 | 1.49 ms | 2.51 ms | 2.96 ms | 146.73 ms | 59.53 ms | 7.60 ms | 1.05 ms | 105.17 ms |
| 12 | 28.24 ms | 31.42 ms | 40.00 ms | 268.03 ms | 136.86 ms | 96.16 ms | 24.61 ms | 1103.54 ms |

"JVM + AOT cache" is the same JVM with the ahead-of-time cache of JDK 25 (`-XX:AOTCache`), made by one training run
over all days. The first row is `solve --startup`, which does nothing. A JVM process first loads and interprets
the code, so a cold day costs far more than its warm time.

¹ **Ruby ran without YJIT here, by mistake:** the `Gemfile.lock` pinned an older Bundler than Ruby 4.1.0 brings (fixed since), so Bundler
restarted the program and dropped the `--yjit` flag. That hardly matters on short days and doubles or triples days 10 and
12. In the morning's run, with Ruby 4.0.10 and YJIT, a short day took about 270 ms, day 10 457 ms and day 12 628 ms.
Why short days are now so much faster we did not find out; loading the libraries was most of their time.
`bench-vm.sh` now sets `RUBYOPT` instead; the column has not been measured again. The warm tables are not affected.

## Reading the tables

- **Same algorithm: Rattle is fastest in total (48.2 ms), ahead of Rust (65.3 ms), Go (88.0 ms),
  Swift (100.8 ms) and Kotlin on the JVM (115.0 ms).** Rattle's largest gaps are on days with a hash map in the hot
  path (1, 5, 6, 7, 10). The likely reason is the default hasher, not the compiler: Rattle's `HashMap` hashes with a
  fixed seed (`FoldState`, per its `std` README), while Rust's default is SipHash with a random seed, which
  resists crafted keys and costs more per lookup (Go's map, slower still here on day 1, also seeds
  randomly, and Swift's Dictionary uses SipHash with a random seed). This was not measured separately.
  Rust is ahead where the work is arithmetic, bytes and arrays (days 2, 8, 9, 10 part one).
- **Kotlin on the JVM, once warm, is 1.3× slower than Go and 1.1× slower than Swift in total.** Day 10 part two alone
  makes up more than half of its time: a `HashMap<Long, Int>` stores every key and value as an object. On most
  days it is between Go and Swift: level with Go on days 1, 7, 8 and 11 part one, about twice as fast on day 9, 1.6–2.8×
  slower on days 3, 4, 5 part two, 6 and 11 part two. Day 2 is its worst (17–20× slower than Go, but only 20–26 µs): it builds lists of
  boxed numbers where the others loop over bytes.
- **Kotlin/Native, from the same sources, is 2.6× slower than the warm JVM in total** and slower on every part, up to 5×
  (day 5 part two). It gains the start: 2 ms instead of 71 ms.
- **Swift is 1.1× slower than Go in total, but the total hides two sides.** On the days that are mostly
  text it is 2–8× slower than Go (1, 2, 4, 6, 7, 11), slower even than Spinel on days 1, 2 and 8, day 4 part
  two and day 11 part one; on day 9 it beats Go's reference, and on day 10 it is level with it.
- **Best per language: Rust (45.3 ms), Go (48.0 ms), Rattle (48.2 ms) and Kotlin on the JVM (52.4 ms) end up close;
  Swift follows (69.5 ms).** Rust's best variants win most single parts (bit masks, FxHash, dense arrays: day 1
  15 µs, day 7 part one 96 µs); Go's best takes day 8 part one; Swift's (16.6 ms) and Rattle's reference (16.8 ms) take day
  10 part two, ahead of Go's 20.2, Rust's 25.5 and Kotlin's 31.2. **Day 12 goes to Kotlin (7.9 ms, natively 12.6 ms),**
  ahead of Rust's 15.8: that is mostly the algorithm, a plain queue where the other ports keep a heap, not the language.
- **Ruby: Spinel is about 1.4× faster than CRuby + YJIT in total,** much more on some days (6, 4)
  and slower on others (day 3 part two in the reference). Both are roughly 10× behind the compiled
  ports.
- **Cold: Rattle starts fastest** (a whole day often in about 1 ms), then Rust, then Go, Swift and Kotlin/Native (about
  2 to 4 ms on the shortest days). A cold day on the JVM takes 139–311 ms, with the AOT cache 48–177 ms; even its longest
  days are faster as a native program. For small days start-up is most of the time.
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
