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

## Proving answers correct

- **A proof is only as good as its spec.** Day 2's first spec repeated the code's formula, so the
  proof showed little beyond "no overflow". The second spec models the puzzle literally (the
  robot steps waypoint by waypoint) and is checked against the puzzle's own examples by
  computation (`example : travel [ … ] ≡ 16 = refl`), so a wrong spec fails the build too. The
  proof then bridges the walk to the code's arithmetic with two small lemmas.
- **Break the code on purpose** after a proof passes: a contract can be too weak and still prove.
  Every proof here was checked against two mutations that the build had to refuse.
- **The default tactic does most of the work.** Day 2's `distance`, day 11's `holds`, `apply` and
  `run` needed nothing but a loop invariant. What it does not do is instantiate a quantified
  `ensures` (`(p : ℕ) → …`): that took a two-line answer with `let step = known.distance.ensures.value …`.
  A `grind` over a whole invariant hit its depth limit; proving the tuple's parts one by one, with
  `grind only (…)` and the facts each needs, worked.
- **Plain Rattle and the dialect mix per module.** The proved part is a `#![dialect(Rattle)]`
  module; the dialect parses and calls it, and can build and match its types (`Instr { op, cond }`).
- **Finding names:** importing a name that does not exist lists the names that begin alike
  (`from Rattle.day11.types use machine-zzz`). An enum `machine::Op`'s type is `machine-Op` and its
  variants are plain `Add`, `SubFrom`. The integer comparison the compiler emits, `integer_lt`, is
  the logic's `ltb_ℤ` (from `RattleIntegers.Integer`) renamed, so a spec writes `ltb_ℤ`.
- **Small gaps:** a constant that holds tuples needs `const_eval = True` on its rule, but only once
  the tests are built (`day09`); `grep -r` misses the logic's files, which are links (`grep -R`).

## After comparing with the other ports

- A review against the Rust, Go and Ruby solutions found two real bugs (day 9 gave `NoAnswer` for
  malformed input that only propagation detects; day 8 refused a one-letter seed outright) and the
  big speed-up: day 7's dense Gauss–Jordan became an incremental sparse one (309 → 6 ms on the VM).
- Readability first: day 10's array store for joint states saved about 8 ms under Rosetta for some
  30 lines; natively the plain `HashMap` was even faster (23 against 27 ms), so the array went.

## Days 4 and 8

- **No `requires` on what the dialect calls.** Dialect code cannot prove a precondition, so a proved
  function it calls returns `Option` instead and says `None` only outside what it handles (day 8's
  `letter_at`), or needs no precondition at all (day 4's `shortest`).
- **Mutations must change behaviour.** A first day-4 mutation put `first = colour` into a branch
  that returns `false` anyway, so it "passed"; the real bug (comparing with the previous position,
  even a `?`) was refused at once.
- **Helpers for invariants and lemmas** go in a spec submodule (`specs/Classes.antt`, with
  `pub mod Classes` as the *first* line of `specs/Lib.antt`), and longer lemmas in
  `proofs/Grow.antt` (`pub mod Grow` in `proofs/Lib.antt`). A lemma stated over plain numbers and
  lists, with the invariant written out, can be checked on its own and then applied to `known.…`.
- **What the tactic did alone was a surprise**: day 8's binary search, both loop measures and every
  overflow check, and day 4's `false` branch with its witnesses. Hand-written: one loop step each,
  and day 8's final answer.
- **Syntax that bit:** a clause of several lines starts below its `{`; a `.rt` clause names AnTT
  functions only after `ghost { from native.List use get_or };`; `rw` as a `let` needs a type; a
  proof by `rw e refl` fails where the goal is `≤` (use `rw e omega`); native `n + 0` and
  `suc n - 1` do not compute, so recursion goes on `zero`/`suc` and `suc n - 1 ≡ n` comes from
  `omega`.
