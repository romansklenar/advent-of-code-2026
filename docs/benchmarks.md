# Benchmarks: every language on one quiet machine

Measured on 2026-12-29, 00:35–01:31 UTC, on a dedicated x86-64 cloud VM (32 vCPU, Intel Xeon 2.80 GHz, 125 GiB, Ubuntu
24.04) that ran nothing else: one language after another, with the load average at about 1.0 (the benchmark itself). The
Bazel server of the proved Rattle build was stopped, and the run started at a load of 0.00. This replaces the run of the
evening before, which did not have Python, Elixir and Elm: the totals of the same algorithm came out within 5 % of it
(Rust, Swift, Rattle and Ruby within 1 %), only Kotlin/Native's 9 % lower; its day 10 part two did not get steady.

**Elm is from a run of its own,** later on the same day (14:59–15:19 UTC), after its code had changed: a new VM of the
same type, which ran nothing but Elm. Such a VM may stand on other hardware, so compare Elm with the other columns less
closely than those with each other. Its distance to them is far larger than that.

**Cores.** Every solution is single-threaded: no port uses threads, goroutines, Ractors or tasks in
its solutions or benchmarks (the Rust template's threads only run `cargo solve` processes). The run
was *not* pinned to one core, though: no `taskset`, and Go ran with its default `GOMAXPROCS` (32).
So a solution's own code uses one core, but a runtime may do background work on the idle ones.
Go's garbage collector does: its concurrent mark workers run beside the program, which helps Go
most on its allocation-heavy parts. So do the JVM's G1 collector and JIT compiler, and the collector of
Kotlin/Native, the schedulers of Erlang's virtual machine, and the collector of V8, which runs Elm: while the samples were
taken, the whole process used 0.97–1.08 (JVM), 1.00–1.20 (native) and 1.00–1.58 (Elm) seconds of processor time per second. CRuby's GC and YJIT's compilation run on the main thread;
CPython counts references on the main thread (1.00). Rust, Swift and Rattle have no collector; Spinel's runtime was not checked. A strict one-core run
of every language (`taskset -c 0`, `GOMAXPROCS=1`) has not been made; for Ruby alone it was
(2026-12-28): pinned to one core, its whole run took 1 % longer, so CRuby gains nothing from the
idle cores ([`../ruby/docs/lessons.md`](../ruby/docs/lessons.md), section 9).

Two tables, from the same runs:

- **Same algorithm**: every port runs the shared reference algorithm of each day
  ([`algorithms.md`](algorithms.md)) in its `part_one`/`part_two`, so a row compares languages.
- **Best per language**: each port's fastest solution, its best variant where it has one (Rust
  `best::`, Go `best.go`, Swift `DayNNBest.swift`, Kotlin `DayNNBest.kt`, Python `dayNN_best.py`, Elixir `dayNN/best.ex`, Elm
  `DayNN/Best.elm`, Ruby `*_best`), else its reference. Rattle's best is its reference on every day. This is what a determined programmer gets out of each language and its ecosystem.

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
| Python | CPython 3.15.3 | the `bench` of its own, with the warm-up rule of Kotlin, one process per version |
| Python + JIT | the same interpreter with `PYTHON_JIT=1` (experimental) | the same `bench` |
| Elixir | Elixir 1.20.5 on Erlang/OTP 29.2.1 | the same rule, one virtual machine per version |
| Elm | Elm 0.19.3 `--optimize`, Node 26.15.1 (V8 14.6) | the same rule, one Node per version |
| Elm + O2 | the same program after elm-optimize-level-2 0.4.0 | the same `bench` |

Every part starts from the input text, so parsing is included. Scripts:
`rattle/scripts/bench-setup.sh` (toolchains), `rattle/scripts/bench-vm.sh` (the run) and
`rattle/scripts/bench-table.py` (these tables). The inputs went to the VM; the answers and the
puzzle texts did not.

## Same algorithm: one call in a running process

| Day | Part | Rust | Go | Swift | Kotlin/JVM | Kotlin/Native | Rattle | Spinel | Ruby + YJIT | Python | Python + JIT | Elixir | Elm | Elm + O2 | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 75.6 µs | 90.3 µs | 257.3 µs | 93.3 µs | 301.9 µs | 31.1 µs | 161.6 µs | 483.4 µs | 410.7 µs | 345.0 µs | 715.5 µs | 1.32 ms | 1.27 ms | 0.4× |
| 1 | 2 | 75.5 µs | 90.0 µs | 240.8 µs | 95.9 µs | 294.4 µs | 31.0 µs | 162.1 µs | 489.1 µs | 407.7 µs | 341.6 µs | 630.3 µs | 1.35 ms | 1.23 ms | 0.4× |
| 2 | 1 | 1.1 µs | 1.4 µs | 8.8 µs | 26.9 µs | 75.1 µs | 3.0 µs | 4.0 µs | 24.1 µs | 126.5 µs | 116.8 µs | 80.0 µs | 89.7 µs | 82.7 µs | 2.6× |
| 2 | 2 | 731 ns | 993 ns | 7.5 µs | 19.9 µs | 63.5 µs | 2.7 µs | 1.9 µs | 2.3 µs | 9.5 µs | 11.9 µs | 67.9 µs | 119.3 µs | 71.3 µs | 3.6× |
| 3 | 1 | 94.2 µs | 95.7 µs | 120.9 µs | 193.7 µs | 211.4 µs | 47.0 µs | 664.5 µs | 1.04 ms | 1.49 ms | 1.19 ms | 1.02 ms | 484.6 µs | 389.8 µs | 0.5× |
| 3 | 2 | 1.48 ms | 1.08 ms | 1.64 ms | 2.02 ms | 2.71 ms | 1.76 ms | 22.16 ms | 18.00 ms | 27.19 ms | 20.17 ms | 17.03 ms | 15.11 ms | 12.56 ms | 1.2× |
| 4 | 1 | 212.6 µs | 206.4 µs | 665.7 µs | 583.5 µs | 1.44 ms | 242.6 µs | 723.4 µs | 3.12 ms | 10.11 ms | 10.09 ms | 2.85 ms | 2.58 ms | 2.18 ms | 1.1× |
| 4 | 2 | 228.4 µs | 253.7 µs | 696.9 µs | 549.9 µs | 1.16 ms | 255.1 µs | 483.3 µs | 695.0 µs | 5.06 ms | 4.97 ms | 1.95 ms | 2.01 ms | 1.61 ms | 1.1× |
| 5 | 1 | 7.1 µs | 11.0 µs | 17.6 µs | 7.0 µs | 29.3 µs | 3.1 µs | 21.4 µs | 30.8 µs | 40.6 µs | 40.3 µs | 52.8 µs | 67.7 µs | 54.3 µs | 0.4× |
| 5 | 2 | 1.22 ms | 1.27 ms | 1.83 ms | 2.06 ms | 10.74 ms | 972.3 µs | 3.78 ms | 7.15 ms | 12.03 ms | 10.97 ms | 13.41 ms | 15.97 ms | 15.78 ms | 0.8× |
| 6 | 1 | 427.1 µs | 387.9 µs | 1.75 ms | 755.4 µs | 1.95 ms | 358.3 µs | 2.81 ms | 4.54 ms | 5.09 ms | 5.08 ms | 5.49 ms | 9.59 ms | 7.71 ms | 0.8× |
| 6 | 2 | 415.7 µs | 390.7 µs | 1.75 ms | 752.4 µs | 1.93 ms | 359.3 µs | 3.53 ms | 5.05 ms | 5.11 ms | 5.15 ms | 5.57 ms | 10.97 ms | 8.35 ms | 0.9× |
| 7 | 1 | 687.0 µs | 734.4 µs | 1.62 ms | 771.7 µs | 1.94 ms | 545.7 µs | 2.63 ms | 4.58 ms | 7.21 ms | 6.88 ms | 2.88 ms | 9.31 ms | 6.97 ms | 0.8× |
| 7 | 2 | 683.8 µs | 733.8 µs | 1.61 ms | 770.8 µs | 1.93 ms | 545.8 µs | 2.64 ms | 4.54 ms | 6.94 ms | 7.10 ms | 2.86 ms | 9.32 ms | 6.87 ms | 0.8× |
| 8 | 1 | 2.6 µs | 3.7 µs | 6.9 µs | 4.0 µs | 6.0 µs | 5.7 µs | 3.0 µs | 19.4 µs | 35.0 µs | 31.2 µs | 12.5 µs | 33.4 µs | 33.8 µs | 2.2× |
| 8 | 2 | 4.3 µs | 6.4 µs | 9.4 µs | 6.7 µs | 8.7 µs | 9.8 µs | 5.1 µs | 51.9 µs | 159.8 µs | 138.9 µs | 47.1 µs | 52.0 µs | 50.7 µs | 2.3× |
| 9 | 1 | 842.0 µs | 3.39 ms | 2.71 ms | 1.76 ms | 2.34 ms | 1.53 ms | 14.81 ms | 14.37 ms | 29.81 ms | 26.42 ms | 81.19 ms | 233.69 ms | 186.03 ms | 1.8× |
| 9 | 2 | 917.4 µs | 3.79 ms | 3.01 ms | 2.34 ms | 3.01 ms | 1.70 ms | 17.72 ms | 17.01 ms | 39.48 ms | 35.13 ms | 112.49 ms | 310.67 ms | 252.15 ms | 1.9× |
| 10 | 1 | 76.3 µs | 326.9 µs | 235.9 µs | 430.7 µs | 1.42 ms | 217.5 µs | 906.2 µs | 2.00 ms | 2.79 ms | 2.77 ms | 4.01 ms | 6.00 ms | 4.23 ms | 2.8× |
| 10 | 2 | 31.49 ms | 44.26 ms | 46.84 ms | 69.95 ms | 151.25 ms | 16.73 ms | 172.52 ms | 164.16 ms | 870.32 ms | 872.64 ms | 286.40 ms | 1,060.00 ms | 795.51 ms | 0.5× |
| 11 | 1 | 37.6 µs | 32.5 µs | 176.4 µs | 41.4 µs | 129.8 µs | 25.5 µs | 123.4 µs | 208.8 µs | 319.5 µs | 289.7 µs | 101.7 µs | 177.5 µs | 119.5 µs | 0.7× |
| 11 | 2 | 78.6 µs | 127.2 µs | 349.4 µs | 275.9 µs | 1.01 ms | 60.1 µs | 505.9 µs | 956.8 µs | 2.37 ms | 2.14 ms | 839.2 µs | 1.34 ms | 883.8 µs | 0.8× |
| 12 | 1 | 26.53 ms | 27.83 ms | 35.53 ms | 36.69 ms | 90.80 ms | 22.74 ms | 197.29 ms | 357.03 ms | 432.52 ms | 400.95 ms | 223.76 ms | 1,190.00 ms | 1,070.00 ms | 0.9× |
| **all** | | **65.60 ms** | **85.12 ms** | **101.08 ms** | **120.20 ms** | **274.75 ms** | **48.17 ms** | **443.66 ms** | **605.55 ms** | **1,459.03 ms** | **1,412.97 ms** | **763.46 ms** | **2,880.25 ms** | **2,374.14 ms** | 0.7× |

## Best per language: one call in a running process

| Day | Part | Rust | Go | Swift | Kotlin/JVM | Kotlin/Native | Rattle | Spinel | Ruby + YJIT | Python | Python + JIT | Elixir | Elm | Elm + O2 | Rattle / Rust |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 1 | 15.5 µs | 90.3 µs | 257.3 µs | 93.3 µs | 301.9 µs | 31.1 µs | 161.6 µs | 483.4 µs | 410.7 µs | 345.0 µs | 715.5 µs | 1.32 ms | 1.27 ms | 2.0× |
| 1 | 2 | 15.1 µs | 90.0 µs | 240.8 µs | 95.9 µs | 294.4 µs | 31.0 µs | 162.1 µs | 489.1 µs | 407.7 µs | 341.6 µs | 630.3 µs | 1.35 ms | 1.23 ms | 2.1× |
| 2 | 1 | 1.1 µs | 1.4 µs | 8.8 µs | 26.9 µs | 75.1 µs | 3.0 µs | 4.0 µs | 24.1 µs | 126.5 µs | 116.8 µs | 80.0 µs | 89.7 µs | 82.7 µs | 2.6× |
| 2 | 2 | 731 ns | 993 ns | 7.5 µs | 19.9 µs | 63.5 µs | 2.7 µs | 1.9 µs | 2.3 µs | 9.5 µs | 11.9 µs | 67.9 µs | 119.3 µs | 71.3 µs | 3.6× |
| 3 | 1 | 27.5 µs | 95.7 µs | 120.9 µs | 193.7 µs | 211.4 µs | 47.0 µs | 189.0 µs | 341.9 µs | 1.49 ms | 1.19 ms | 1.02 ms | 484.6 µs | 389.8 µs | 1.7× |
| 3 | 2 | 597.0 µs | 1.08 ms | 1.64 ms | 2.02 ms | 2.71 ms | 1.76 ms | 4.55 ms | 7.50 ms | 27.19 ms | 20.17 ms | 10.93 ms | 15.11 ms | 12.56 ms | 2.9× |
| 4 | 1 | 99.5 µs | 206.4 µs | 665.7 µs | 583.5 µs | 1.44 ms | 242.6 µs | 1.14 ms | 1.07 ms | 10.11 ms | 10.09 ms | 2.85 ms | 2.58 ms | 2.18 ms | 2.4× |
| 4 | 2 | 95.5 µs | 253.7 µs | 696.9 µs | 549.9 µs | 1.16 ms | 255.1 µs | 492.0 µs | 430.6 µs | 5.06 ms | 4.97 ms | 1.95 ms | 2.01 ms | 1.61 ms | 2.7× |
| 5 | 1 | 1.3 µs | 9.2 µs | 17.6 µs | 7.0 µs | 29.3 µs | 3.1 µs | 20.6 µs | 27.4 µs | 40.6 µs | 40.3 µs | 52.8 µs | 67.7 µs | 54.3 µs | 2.4× |
| 5 | 2 | 488.7 µs | 494.5 µs | 823.6 µs | 2.06 ms | 10.74 ms | 972.3 µs | 4.47 ms | 3.66 ms | 12.03 ms | 10.97 ms | 3.05 ms | 15.97 ms | 15.78 ms | 2.0× |
| 6 | 1 | 89.7 µs | 387.9 µs | 1.75 ms | 755.4 µs | 1.95 ms | 358.3 µs | 975.0 µs | 2.03 ms | 5.09 ms | 5.08 ms | 5.49 ms | 9.59 ms | 7.71 ms | 4.0× |
| 6 | 2 | 117.0 µs | 390.7 µs | 1.75 ms | 752.4 µs | 1.93 ms | 359.3 µs | 1.18 ms | 2.21 ms | 5.11 ms | 5.15 ms | 5.57 ms | 10.97 ms | 8.35 ms | 3.1× |
| 7 | 1 | 99.8 µs | 734.4 µs | 1.62 ms | 771.7 µs | 1.94 ms | 545.7 µs | 2.63 ms | 4.58 ms | 7.21 ms | 6.88 ms | 2.88 ms | 9.31 ms | 6.97 ms | 5.5× |
| 7 | 2 | 464.6 µs | 733.8 µs | 1.61 ms | 770.8 µs | 1.93 ms | 545.8 µs | 2.64 ms | 4.54 ms | 6.94 ms | 7.10 ms | 2.86 ms | 9.32 ms | 6.87 ms | 1.2× |
| 8 | 1 | 804 ns | 751 ns | 6.9 µs | 4.0 µs | 6.0 µs | 5.7 µs | 2.6 µs | 5.8 µs | 35.0 µs | 31.2 µs | 12.5 µs | 33.4 µs | 33.8 µs | 7.0× |
| 8 | 2 | 393 ns | 1.4 µs | 9.4 µs | 6.7 µs | 8.7 µs | 9.8 µs | 3.4 µs | 7.4 µs | 159.8 µs | 138.9 µs | 47.1 µs | 52.0 µs | 50.7 µs | 24.9× |
| 9 | 1 | 842.0 µs | 903.5 µs | 2.71 ms | 1.76 ms | 2.34 ms | 1.53 ms | 14.81 ms | 14.37 ms | 1.99 ms | 2.01 ms | 15.96 ms | 41.71 ms | 36.82 ms | 1.8× |
| 9 | 2 | 917.4 µs | 1.47 ms | 3.01 ms | 2.34 ms | 3.01 ms | 1.70 ms | 17.72 ms | 17.01 ms | 8.72 ms | 7.99 ms | 21.18 ms | 65.76 ms | 53.12 ms | 1.9× |
| 10 | 1 | 24.9 µs | 326.9 µs | 235.9 µs | 430.7 µs | 1.42 ms | 217.5 µs | 906.2 µs | 2.00 ms | 2.79 ms | 2.77 ms | 4.01 ms | 6.00 ms | 4.23 ms | 8.7× |
| 10 | 2 | 25.84 ms | 18.91 ms | 16.45 ms | 31.21 ms | 75.06 ms | 16.73 ms | 165.32 ms | 142.31 ms | 302.69 ms | 318.63 ms | 158.63 ms | 1,060.00 ms | 795.51 ms | 0.6× |
| 11 | 1 | 13.1 µs | 32.5 µs | 176.4 µs | 41.4 µs | 129.8 µs | 25.5 µs | 123.4 µs | 208.8 µs | 319.5 µs | 289.7 µs | 101.7 µs | 177.5 µs | 119.5 µs | 1.9× |
| 11 | 2 | 78.6 µs | 127.2 µs | 349.4 µs | 275.9 µs | 1.01 ms | 60.1 µs | 505.9 µs | 956.8 µs | 2.37 ms | 2.14 ms | 839.2 µs | 1.34 ms | 883.8 µs | 0.8× |
| 12 | 1 | 15.91 ms | 20.18 ms | 35.53 ms | 7.86 ms | 11.95 ms | 22.74 ms | 197.29 ms | 357.03 ms | 97.75 ms | 95.27 ms | 150.92 ms | 25.24 ms | 17.63 ms | 1.4× |
| **all** | | **45.74 ms** | **46.52 ms** | **69.69 ms** | **52.63 ms** | **119.71 ms** | **48.17 ms** | **415.32 ms** | **561.29 ms** | **498.05 ms** | **501.73 ms** | **389.85 ms** | **1,278.60 ms** | **973.53 ms** | 1.1× |

## Cold: the whole process for a whole day (the reference)

Every part of the day in one process, start-up included, median of 21 runs, each through `sh -c`
(the same overhead for all; timed by `go/cmd/cold`). Spinel is not in this table: its own cold run
(`rake spinel:cold`) times one part per process, with a start-up of about 1 ms against CRuby's
33 ms.

| Day | Rust | Go | Swift | Kotlin/JVM | JVM + AOT cache | Kotlin/Native | Rattle | Ruby + YJIT | Python¹ | Python + JIT¹ | Elixir | Elm |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| start-up only | – | – | – | 69.28 ms | 42.64 ms | 1.93 ms | – | – | – | – | 188.20 ms | 43.76 ms |
| 1 | 1.46 ms | 2.43 ms | 2.90 ms | 142.26 ms | 50.88 ms | 4.16 ms | 1.08 ms | 234.68 ms | – | – | 226.96 ms | 66.24 ms |
| 2 | 1.39 ms | 2.09 ms | 2.59 ms | 136.59 ms | 48.51 ms | 3.12 ms | 0.94 ms | 234.04 ms | – | – | 226.45 ms | 57.52 ms |
| 3 | 3.19 ms | 3.47 ms | 4.32 ms | 153.12 ms | 62.03 ms | 6.21 ms | 2.98 ms | 256.06 ms | – | – | 245.98 ms | 90.72 ms |
| 4 | 1.93 ms | 2.75 ms | 4.04 ms | 148.83 ms | 62.51 ms | 6.48 ms | 1.73 ms | 240.46 ms | – | – | 234.86 ms | 70.19 ms |
| 5 | 2.71 ms | 3.53 ms | 4.41 ms | 161.05 ms | 63.56 ms | 17.36 ms | 2.04 ms | 252.05 ms | – | – | 247.44 ms | 91.21 ms |
| 6 | 2.42 ms | 3.11 ms | 6.39 ms | 165.37 ms | 72.34 ms | 9.43 ms | 1.98 ms | 257.00 ms | – | – | 243.99 ms | 94.41 ms |
| 7 | 2.90 ms | 4.11 ms | 6.17 ms | 157.87 ms | 68.41 ms | 9.06 ms | 2.33 ms | 267.25 ms | – | – | 233.86 ms | 101.45 ms |
| 8 | 1.33 ms | 2.06 ms | 2.51 ms | 138.75 ms | 45.48 ms | 2.77 ms | 0.90 ms | 237.00 ms | – | – | 229.46 ms | 55.16 ms |
| 9 | 3.51 ms | 9.99 ms | 11.49 ms | 190.11 ms | 80.19 ms | 9.13 ms | 4.92 ms | 293.81 ms | – | – | 438.53 ms | 700.84 ms |
| 10 | 33.69 ms | 49.66 ms | 53.67 ms | 312.04 ms | 179.57 ms | 158.43 ms | 21.72 ms | 433.21 ms | – | – | 518.52 ms | 1,240.54 ms |
| 11 | 1.50 ms | 2.27 ms | 2.98 ms | 140.57 ms | 56.64 ms | 7.82 ms | 1.17 ms | 244.37 ms | – | – | 224.76 ms | 61.90 ms |
| 12 | 28.22 ms | 31.49 ms | 39.96 ms | 263.45 ms | 135.75 ms | 96.38 ms | 24.56 ms | 635.12 ms | – | – | 467.86 ms | 1,333.49 ms |

"JVM + AOT cache" is the same JVM with the ahead-of-time cache of JDK 25 (`-XX:AOTCache`), made by one training run
over all days. The first row is `solve --startup`, which does nothing; Ruby has no such command (219 ms the evening before,
most of it Bundler loading with YJIT on). A JVM process first loads and interprets the code, so a cold day costs far more
than its warm time.

¹ **Python's cold times of this run were wrong and are left out;** they will be measured again. The Python archive for Linux
has no bytecode, and its directory on the VM belonged to root, so every start compiled the standard library again.
`bench-setup.sh` is fixed. The warm times are not affected.

A part of Elixir's start comes from the 32 visible cores, one scheduler each: on a Mac, 32 schedulers instead of its own
number made the start alone 16 ms longer (105 → 122 ms) and day 1 34 ms (122 → 156 ms).

## Reading the tables

**The compiled languages**

- **Same algorithm: Rattle is fastest in total (48.2 ms), ahead of Rust (65.6 ms), Go (85.1 ms), Swift (101.1 ms) and
  Kotlin on the JVM (120.2 ms).** Rattle's largest gaps are on days with a hash map in the hot path (1, 5, 6, 7, 10). The
  likely reason is the default hasher, not the compiler: Rattle's `HashMap` hashes with a fixed seed (`FoldState`, per
  its `std` README), while Rust's default is SipHash with a random seed, which resists crafted keys and costs more per
  lookup (Go's map, slower still here on day 1, also seeds randomly, and Swift's Dictionary uses SipHash with a random
  seed). This was not measured separately. Rust is ahead where the work is arithmetic, bytes and arrays (days 2, 8, 9, 10
  part one).
- **Kotlin on the JVM, once warm, is 1.4× slower than Go and 1.2× slower than Swift in total.** Day 10 part two alone
  makes up more than half of its time: a `HashMap<Long, Int>` stores every key and value as an object. It is level with
  Go on days 1, 7 and 8, up to twice as fast on day 9, and 1.6–2.8× slower on days 3, 4, 5 part two, 6 and 11 part two.
  Day 2 is its worst (19–20× slower than Go, but only 20–27 µs): it builds lists of boxed numbers where the others loop
  over bytes.
- **Kotlin/Native, from the same sources, is 2.3× slower than the warm JVM in total** and slower on every part, up to 5×
  (day 5 part two). It gains the start: 2 ms instead of 69 ms.
- **Swift is 1.2× slower than Go in total, but the total hides two sides.** On the days that are mostly text it is 2–8×
  slower than Go (1, 2, 4, 6, 7, 11), slower even than Spinel on days 1, 2 and 8, day 4 part two and day 11 part one; on
  day 9 it beats Go's reference, and on day 10 it is level with it.
- **Best per language: Rust (45.7 ms), Go (46.5 ms), Rattle (48.2 ms) and Kotlin on the JVM (52.6 ms) end up close;
  Swift follows (69.7 ms).** Rust's best variants win most single parts (bit masks, FxHash, dense arrays: day 1 15 µs, day
  7 part one 100 µs); Go's best takes day 8 part one; Swift's (16.5 ms) and Rattle's reference (16.7 ms) take day 10 part
  two, ahead of Go's 18.9, Rust's 25.8 and Kotlin's 31.2. **Day 12 goes to Kotlin (7.9 ms, natively 12.0 ms),** ahead of
  Rust's 15.9: that is mostly the algorithm, a plain queue where the other ports keep a heap, not the language.

**The dynamic and the functional languages**

- **With the same algorithm Spinel (444 ms) and Ruby (606 ms) lead, then Elixir (763 ms), Python (1.46 s) and Elm
  (2.88 s).** Without days 9, 10 and 12, which search and change a large state, they are close together: 40, 51, 56, 84 and
  80 ms. So the order is decided by what a language offers for such a state.
- **Python** loses most on day 10 part two (870 ms, 5.3× slower than Ruby) and on characters read one by one (day 2, day
  4). It beats Ruby on day 1. **The JIT gains 3 % in total:** up to 1.35× on day 3, 1.1× on day 9 and nothing on day 10,
  so it is no reason yet to turn it on. Its best variants help more: day 9 part one falls from 30 to 2 ms, day 12 from 433
  to 98 ms.
- **Elixir** has immutable maps, and day 9 shows their price: 5.7–6.6× slower than Ruby, 2.8× slower than Python. It is 2.4
  to 3.6× faster than Python on days 4, 7, 8, 10 part two and 11. **Its row of day 12 does not compare languages alone:** its
  reference takes a shortcut the other ports do not have ([`algorithms.md`](algorithms.md)), which halved its time on the
  Mac. With the best variants it leads this group (390 ms, Spinel 415, Python 498, Ruby 561).
- **Elm** is the slowest in total, and days 10 and 12 are 78 % of that. It has no hash map: `Dict` and `Set` are trees that
  compare their keys through one generic function, slow with tuples as keys. That makes day 9 7.9× slower than Python and
  day 12 2.8×. Elsewhere it is between 4× faster (day 4) and 3× slower (day 1) than Python, apart from the tiny day 2.
  In the best table day 10 part two, for which it has no variant, is
  83 % of its total. Its 25 ms on day 12, close to Rattle and Go, come from another algorithm, which finds each route
  once and then only adds.
- **elm-optimize-level-2 makes Elm 1.21× faster in total,** 1.0 to 1.7× on single parts, from
  the same sources and with the same answers.
- **Ruby: Spinel is about 1.4× faster than CRuby + YJIT in total,** much more on some days (2, 4, 8) and slower on others
  (day 3 part two in the reference).

**Start and method**

- **Cold: Rattle starts fastest** (a whole day often in about 1 ms), then Rust, then Go, Swift and Kotlin/Native (about
  2 to 4 ms on the shortest days). Doing nothing takes Elm on Node 44 ms, the JVM 69 ms (43 ms with the AOT cache) and
  Elixir 188 ms. On most days that is the larger part of a cold run; so Elm, last when warm,
  beats Elixir, Ruby and the plain JVM on every day but 9, 10 and 12.
- **Where the reference is slower than a port's best, the difference is the algorithm or a language trick that the
  reference rules out:** that is the point of having both tables.

## Ruby on more cores: Ractors (2026-12-28)

Every table above is single-threaded. Ruby 4.1's Ractors run Ruby code on several cores at once, so
the Ruby port has parallel variants of the two days that split into independent pieces: day 10 part
two on 4+ cores 139 → 87 ms (1.6×, capped by its largest region), day 12 on 8+ cores 356 → 91 ms
(3.9×); on one core they cost 5–7 %. With them Ruby's best total would be about 241 ms instead of
558 ms, which is a different category, not a row to compare: the other ports could split these days
the same way. Ruby 4.1.0 itself was 2.5 % slower than 4.0.10 in total on this VM (588 → 603 ms, same
algorithm). Details: [`../ruby/docs/lessons.md`](../ruby/docs/lessons.md), section 9.
