# Advent of Code 2026 – Rattle

The same puzzles as the Rust, Ruby and Go solutions next door, solved again from scratch in
[Rattle](https://github.com/anthropics/rattle), a Rust-like language whose compiler proves programs
safe (and, with contracts, correct) down to the x86 executable. The shared `../data/` holds the
inputs, examples and `answers.txt`; nothing is copied here.

## Status

All 12 days (23 parts) build with Rattle's compiler (commit `3237c14`, `o3 = True`), and each
program gets a **verdict**: Rattle proves it safe, with no undefined behaviour, without a single
contract or handwritten proof, since every day is in the Rust dialect. That proves nothing about
the answers. Every test passes under `rattle_test`, and every answer matches `data/answers.txt`.
Rattle is a research preview, and its threat model lists what a verdict trusts.

| Day | Run time | Day | Run time | Day | Run time |
|---|---|---|---|---|---|
| 01 | 1 ms | 05 | 2 ms | 09 | 11 ms |
| 02 | 1 ms | 06 | 2 ms | 10 | 74 ms |
| 03 | 10 ms | 07 | 309 ms | 11 | 7 ms |
| 04 | 3 ms | 08 | 1 ms | 12 | 30 ms |

These are whole-process times on the real input, from one run on a 32-vCPU x86-64 cloud VM, so
they are provisional and not a benchmark. Day 07 repeats at 309–310 ms there; its unproved build under
Rosetta on an Apple M4 Pro takes about 240 ms, presumably because that core is faster than the
VM's 2.8 GHz Xeon (not measured further).

Next, for later work: contracts that prove a day's answers correct, and a measured comparison with
the other languages.

## Why a remote machine

Rattle supports only x86-64 Linux with AVX2, has no prebuilt releases, and bootstrapping its
compiler from source takes hours and about 32 GiB of memory. So the port is edited here and built
on an x86-64 Linux VM:

- `scripts/vm-setup.sh` runs on the VM: installs the tools (rustup, a checksum-pinned Bazelisk),
  checks out Rattle at a pinned commit and bootstraps the compiler. It writes `~/DONE` or
  `~/FAILED` when it ends.
- `rattle/vm.env` (gitignored, from `scripts/vm.env.example`) names the VM for the scripts.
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
| `scripts/rustc-check.sh [NN…]` | local and quick: drops the dialect line, compiles each day with `rustc`, runs its tests and compares its answers with `data/answers.txt` (prints ok, WRONG or MISSING per part and the run time, never an answer) |
| `scripts/check.sh [NN…]` | the real build: uploads the port and the inputs to the VM, `bazel build` (proves each day safe), `bazel test`, solves the inputs there, compares the answers here |
| `scripts/fetch-toolchain.sh` | once: downloads the built compiler and the compiled standard library from the VM into `out/toolchain` |
| `scripts/local.sh [NN…]` | the fast loop, no VM: compiles each day with the real Rattle compiler **without proofs** in an x86-64 Docker container (Rosetta on a Mac), runs it on the real input and compares the answers |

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
    Rattle can prove.
- `dayNN/BUILD.bazel`: a `rattle_binary` (at O3) and a `rattle_test` for its tests.
- `MODULE.bazel`: depends on Rattle through `toolchain`, a gitignored link to the `rattle/`
  folder of the checkout with the built compiler.
- `docs/lessons.md`: what Rattle, its bootstrap and the remote build taught us.
- `docs/dayNN.md`: the task in our own words (never the puzzle text), the approach, Rattle notes
  and measurements. Docs never quote the accepted answers; see `data/answers.txt`.
