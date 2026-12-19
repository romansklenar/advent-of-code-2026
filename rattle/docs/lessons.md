# Lessons from the Rattle port

What Rattle (and getting it to run at all) taught us, in the order we met it.

## Getting a compiler

- **No releases, x86-64 Linux with AVX2 only.** The compiler has to be bootstrapped from source:
  Cargo builds AnTT, AnTT runs a small compiler written in AnTT, and the real compiler then rebuilds
  itself until two O3 builds match byte for byte. On a 32-vCPU cloud VM (128 GiB) that took about
  2.5 hours, faster than the README's 4–6 hours on 12 cores. Stage 0 (Cargo) took about 10 minutes
  and ends in a long single-threaded link.
- **The bootstrap cannot resume.** `bootstrap.sh` deletes `build/stage1` to `build/stage5` when it
  starts, so an interrupted run starts again (only Cargo's stage 0 is reused). A VM time limit has
  to cover the whole run.
- **A cloud VM's maximum run duration cannot change while it runs.** Stopping it to change the limit
  kills the bootstrap, so set the limit before starting, or stop early, while little is lost.
- **Rattle's bootstrap needs nothing exotic:** gcc, git, rustup and Bazelisk installed as `bazel`.
  We pin Bazelisk by its SHA-256 and Rattle by its commit (`scripts/vm-setup.sh`).

## Building from another Bazel module

- Rattle's own `.bazelrc` sets `@rules_rust` options, which an outside module cannot see
  ("No repository visible as '@rules_rust'"). An outside module's `.bazelrc` only imports the
  user's options, as `rattle/tests/outside` does.
- `proved` is a rule attribute (`proved = False`), not a command-line flag; there is no
  `--@rattle//bazel:proved`. For builds without proofs, `rattle build --unproved` is the tool.
- The first build checks the logic, `core` and `std` once (a few minutes); after that a day's
  verdict takes seconds. Each `rattle_binary` also declares `NAME.tests`, so a `rattle_test`
  can point at a binary crate.
- A proved binary is "compiled whole, by its verdict": `bazel-bin/dayNN/dayNN` is byte for byte
  the `dayNN.verdict` file, so the program that ran is the one that was proved safe.

## The Rust dialect

- **`#![dialect(Rust)]` code is plain Rust,** so `rustc` compiles it once that line is dropped.
  Checking each day with `rustc` against the examples and `data/answers.txt` before Rattle saw it
  let three agents write days 2–12 while the compiler was still bootstrapping. When the compiler
  was ready, all twelve days built, got verdicts, passed their tests and matched every answer on
  the first try.
- Nothing that we flagged as a risk failed: `HashMap`/`HashSet`/`BTreeMap`, `VecDeque`,
  `BinaryHeap<Reverse<..>>`, closures that capture `&mut`, slice equality, `?` on `Option`,
  `u64::MAX` in a pattern, `#[allow(dead_code)]` (lint attributes are erased).
- A verdict for dialect code says only that the program is safe: in the dialect overflow and bad
  indices panic, so the proof is about memory safety, not the answers. Proving an answer correct
  needs plain Rattle with contracts (later work).
- There is no `include_str!`, so tests embed the examples as `#[cfg(test)] const` strings.

## A fast loop without the VM

- The bootstrapped `rattle` is a static x86-64 executable, and Rosetta on Apple silicon provides
  AVX2 (checked with a small program that runs `vpaddd ymm`; Docker's QEMU emulation did not report
  AVX2). In an x86-64 container under Rosetta an unproved build of a day takes about 0.5 s
  (0.01 s natively), and all 23 answers match. `scripts/local.sh` is the everyday loop; the VM is
  needed only for proofs.
- Remote round trips cost little (`gcloud compute ssh` is about 0.5 s a call); what makes a VM loop
  slow is rebuilding and re-uploading, so the local Rosetta loop replaced the planned rsync and
  connection-reuse work on `scripts/check.sh`.
