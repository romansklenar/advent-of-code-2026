# Advent of Code 2026 – Rattle

The same puzzles as the Rust, Ruby and Go solutions next door, solved again from scratch in
[Rattle](https://github.com/anthropics/rattle), a Rust-like language whose compiler proves programs
safe (and, with contracts, correct) down to the x86 executable. The shared `../data/` holds the
inputs, examples and `answers.txt`; nothing is copied here.

## Status

All 12 days (23 parts) build with Rattle's compiler (commit `3237c14`, `o3 = True`), and each
program gets a **verdict**: Rattle proves it safe, with no undefined behaviour. Every test passes
under `rattle_test`, and every answer matches `data/answers.txt`. Rattle is a research preview,
and its threat model lists what a verdict trusts.

Most days are in the Rust dialect with no contract, so their verdict says nothing about the
answers. Four days also prove part of an answer **correct** against a spec in AnTT:

| Day | What is proved | Spec |
|---|---|---|
| 02 | part one's distance, for any program of up to 2^40 instructions | a literal model: the robot steps waypoint by waypoint; checked against the puzzle's examples ([doc](docs/day02.md#proved-correct-part-one)) |
| 04 | both parts' core: the shortest instruction list for a barcode (`fits` both ways, `shortest` least) | the puzzle's meaning: legible positions printed by the same instruction agree ([doc](docs/day04.md#proved-correct-both-parts-core)) |
| 08 | both parts' letters: every letter `letter_at` returns is the grown string's letter there | the string grown step by step; checked against the puzzle's example ([doc](docs/day08.md#proved-correct-both-parts-letters)) |
| 11 | part one's machine: every value it returns is the program's result on unbounded integers | the machine's semantics as the puzzle defines it ([doc](docs/day11.md#proved-correct-part-one)) |

A proof is only as good as its spec, so a spec should be simpler and more obviously right than the
code: day 2's walks where its code uses a formula; day 11's is close to its code, so that proof
mostly rules out overflow and slips.

Measured times, with the other languages: [`docs/benchmarks.md`](../docs/benchmarks.md).

## Why a remote machine

Rattle supports only x86-64 Linux with AVX2, has no prebuilt releases, and bootstrapping its
compiler from source takes hours and about 32 GiB of memory. So the port is edited here and built
on an x86-64 Linux VM:

- `scripts/vm-setup.sh` runs on the VM: installs the tools (rustup, a checksum-pinned Bazelisk),
  checks out Rattle at a pinned commit and bootstraps the compiler. It writes `~/DONE` or
  `~/FAILED` when it ends.
- `rattle/vm.env` (gitignored, from `scripts/vm.env.example`) names the VM for the scripts.
- The built VM is kept as an image in the family `aoc-rattle` (Rattle `3237c14` bootstrapped, its
  Bazel cache, and the Go, Ruby, Rust and Spinel toolchains), so a new VM needs no bootstrap:
  `gcloud compute instances create "$RATTLE_VM" --project "$RATTLE_PROJECT" --zone "$RATTLE_ZONE"
  --image-family aoc-rattle --machine-type n2-standard-32 --subnet default --shielded-secure-boot
  --metadata enable-oslogin=TRUE --no-service-account --no-scopes --max-run-duration 6h
  --instance-termination-action STOP`. Its home folder holds the inputs (`~/aoc`, `~/bench`).
- `scripts/build-image.sh` rebuilds that image from scratch (a temporary VM, `vm-setup.sh`,
  `bench-setup.sh`, a first build of the port, then the image; about three hours). There is no
  Dockerfile: the compiler needs x86-64 with AVX2 and 32 GiB to bootstrap, which is why a VM.
- The inputs go to the VM; `data/answers.txt` and the puzzle texts never do. Answers are compared
  on this machine.

The compiler is a static x86-64 executable, so once it is built it also runs on a Mac in an
x86-64 Docker container under Rosetta, which has AVX2 (enable "Use Rosetta for x86/amd64
emulation" in Docker Desktop). There an unproved build of a day takes about 0.5 s and every answer
matches, so day-to-day work needs no VM; only the proofs (`scripts/check.sh`) do.

## Commands

Run from `rattle/`.

| Command | What it does |
|---|---|
| `scripts/rustc-check.sh [NN…]` | local and quick: drops the dialect line, compiles each day with `rustc`, runs its tests and compares its answers with `data/answers.txt` (prints ok, WRONG or MISSING per part and the run time, never an answer); skips the days with plain-Rattle modules (2, 4, 8, 11) |
| `scripts/check.sh [NN…]` | the real build: uploads the port and the inputs to the VM, `bazel build` (proves each day safe), `bazel test`, solves the inputs there, compares the answers here |
| `scripts/fetch-toolchain.sh` | once: downloads the built compiler and the compiled standard library from the VM into `out/toolchain` |
| `scripts/local.sh [NN…]` | the fast loop, no VM: compiles each day with the real Rattle compiler **without proofs** in an x86-64 Docker container (Rosetta on a Mac), runs it on the real input and compares the answers |
| `scripts/prove.sh NN [--only F]` | the proof loop: uploads the port and rechecks one day's proofs on the VM (`bazel run //dayNN:dayNN.dev`), printing each open goal and the facts it may use |
| `scripts/bench-setup.sh`, `scripts/bench-vm.sh`, `scripts/bench-table.py` | the cross-language benchmark: toolchains and the run on the VM, then the tables of [`docs/benchmarks.md`](../docs/benchmarks.md) from the downloaded logs |

## Layout and conventions

- `dayNN/src/main.rt`: one crate per day in Rattle's **Rust dialect** (`#![dialect(Rust)]`, the
  first line). In the dialect overflow, a bad index and division by zero panic (and a panic aborts),
  and the compiler proves the program memory-safe without contracts. Standard library only, and
  only its common parts (Rattle's library lacks many rarer methods); no `include_str!`.
  - `part_one(input: &str) -> Result<T, Error>` and `part_two` (day 12 has only part one); `T` is
    `i64`/`u64`, or `String` when the answer is not a number. `Error` is `NoAnswer` (well-formed,
    no answer), `Input(..)` (malformed) or `Unsupported(..)` (well-formed but beyond the solution,
    e.g. an answer that does not fit), never a silently wrong value.
  - `main` reads standard input and prints `NN P answer`, the format of `data/answers.txt`;
    errors go to standard error with exit status 1 (2 if standard input cannot be read).
  - Tests are `#[test]` functions in the same file, with the examples as constants (they hard-code
    only example values, never real answers or input fragments).
  - One clear solution per part; no naive twin as in the Go port, since the point here is what
    Rattle can prove. A day with contracts keeps the proved part in a plain-Rattle module
    (`#![dialect(Rattle)]`, e.g. `day02/src/travel.rt`) beside `specs/` and `proofs/` in AnTT; the
    dialect code calls it. `scripts/rustc-check.sh` cannot read such modules and skips those days.
  - `part_one`/`part_two` implement the reference algorithm of
    [`docs/algorithms.md`](../docs/algorithms.md), for the same-algorithm benchmark. No day has a
    separate best variant: the earlier solutions that the reference replaced (days 1, 2, 3, 7, 10,
    11) were slower or no faster, so Rattle's best is its reference.
  - `dayNN --bench` times each part in a running process (the shared `aoc` crate) and prints
    `NN P bench <ns> ns/op` instead of the answers.
- `dayNN/BUILD.bazel`: a `rattle_binary` (at O3; day 9 also `const_eval`, for a constant of
  tuples) and a `rattle_test` for its tests.
- `MODULE.bazel`: depends on Rattle through `toolchain`, a gitignored link to the `rattle/`
  folder of the checkout with the built compiler.
- `docs/lessons.md`: what Rattle, its bootstrap and the remote build taught us.
- `docs/dayNN.md`: the task in our own words (never the puzzle text), the algorithm, what is
  proved, Rattle notes and rejected attempts; measured times are in
  [`docs/benchmarks.md`](../docs/benchmarks.md). Docs never quote the accepted answers; see
  `data/answers.txt`.
