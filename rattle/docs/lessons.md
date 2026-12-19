# What we learnt: the Rattle port (2026-12-19)

Days 1–12 written again from scratch in Rattle's Rust dialect on 2026-12-19, after the Rust, Ruby
and Go versions. Rattle is a research preview whose compiler proves a program safe down to the x86
executable, and, with contracts, correct. The process: bootstrap the compiler on a cloud VM; while
it built, three agents wrote days 2–12 against plain `rustc`; then the proved builds, a review
against the other ports, proofs of correctness for four days, the shared reference algorithm per
day ([`docs/algorithms.md`](../../docs/algorithms.md)) with each port's best solution beside it,
a performance review, and the measurements in [`docs/benchmarks.md`](../../docs/benchmarks.md).
Lessons from the other ports: [Rust](../../rust/docs/lessons.md), [Ruby](../../ruby/docs/lessons.md),
[Go](../../go/docs/lessons.md).

## 0. The ports side by side

The comparison of all ports (results, method, what is common to them) is in the repository root:
[`README.md`](../../README.md) and [`docs/benchmarks.md`](../../docs/benchmarks.md). This page keeps
what is specific to Rattle.

## 1. What a verdict buys, and what it does not

- **Safety comes for free; correctness costs a spec.** Every day is in the Rust dialect and gets a
  verdict with no contract and no proof by hand: no undefined behaviour, the binary that runs is
  byte for byte the one that was proved (`dayNN` = `dayNN.verdict`). That says nothing about the
  answers. Four days (2, 4, 8, 11) also prove part of an answer correct, in plain-Rattle modules
  with contracts, specs and proofs in AnTT.
- **A proof is only as good as its spec.** Day 2's first spec repeated the code's formula, so the
  proof showed little beyond "no overflow". The second spec models the puzzle literally (the robot
  steps waypoint by waypoint) and is checked against the puzzle's own examples by computation
  (`example : travel [ … ] ≡ 16 = refl`), so a wrong spec fails the build too. Rule since then: the
  spec must be simpler and more obviously right than the code; where it is not (day 11 part one,
  whose code is close to its semantics), say so in the doc.
- **Not every day is worth proving.** The specs follow easily from the puzzles; the proofs do not.
  Days with a literal spec and a clever implementation (2, 4, 8) were worth it; day 3 would need a
  combinatorial bijection between sets of four trees and the code's enumeration, and the search
  days (7, 9, 10, 12) proofs of optimality or of an elimination — hours to days each.
- **Break the code on purpose** after a proof passes: a contract can be too weak and still prove.
  Every proof here was checked against two mutations that the build had to refuse — and a mutation
  must change behaviour (a first day-4 mutation sat in a branch that returned `false` anyway).

## 2. Getting a compiler at all

- **No releases, x86-64 Linux with AVX2 only, 32 GiB to bootstrap.** Cargo builds AnTT, AnTT runs a
  small compiler written in AnTT, and the real compiler rebuilds itself until two O3 builds match
  byte for byte. On a 32-vCPU cloud VM that took about 2.5 hours (the README says 4–6 hours on
  12 cores). The bootstrap cannot resume (it deletes its stages at start), and a VM's maximum run
  duration cannot change while it runs — set the limit before starting.
- **Keep the result as an image, not as a disk.** The bootstrapped VM became an image (about
  10.6 GB compressed) with the compiler, the Bazel cache and every language's toolchain; a new VM
  starts from it in a minute, and the disk can be deleted between uses.
  `scripts/build-image.sh` rebuilds the image from scratch.
- **The compiler is static, and Rosetta has AVX2.** So it also runs in an x86-64 Docker container
  on Apple silicon (Docker's QEMU emulation did not report AVX2). An unproved build takes about
  0.5 s there (0.01 s natively), so the everyday loop needs no VM: `scripts/local.sh`. The VM is
  for proofs (`scripts/check.sh`, `scripts/prove.sh`) and quiet measurements.

## 3. Writing it in the Rust dialect

- **Dialect code is plain Rust,** so `rustc` compiles it once the first line is dropped
  (`scripts/rustc-check.sh`). Checking every day with `rustc` against the examples and the
  accepted answers let three agents write days 2–12 while the compiler was still bootstrapping;
  when it was ready, all twelve days built, got verdicts, passed their tests and matched every
  answer on the first try.
- **The library was enough.** Nothing flagged as a risk failed: `HashMap`, `HashSet`, `BTreeMap`,
  `VecDeque`, `BinaryHeap<Reverse<..>>`, closures capturing `&mut`, slice equality, `?` on
  `Option`, and later `strip_prefix`, `extend_from_slice`, `HashMap::entry`. Gaps: no
  `include_str!` (tests embed the examples as constants), a constant holding tuples needs
  `const_eval = True` on its rule, and `rattle build` has no `--tests` option.
- **Plain Rattle and the dialect mix per module.** A proved part is a `#![dialect(Rattle)]` module
  that the dialect calls; it may not have a `requires`, because dialect code cannot prove one, so
  it returns `Option` and says `None` only outside what it handles (day 8's `letter_at`).

## 4. Proofs in practice

- **The default tactic does most of the work.** It proved, unaided, day 8's binary search, every
  loop measure and overflow check, and day 4's `false` branch with its witnesses. By hand: a loop
  invariant per loop, one loop step per proved function, and day 8's final answer.
- **What it does not do:** instantiate a quantified `ensures` (`(p : ℕ) → …`: a two-line answer
  with `let step = known.distance.ensures.value …`), or `grind` a whole invariant at once (prove
  the tuple's parts one by one with `grind only (…)`). A lemma stated over plain numbers and lists,
  with the invariant written out, can be checked alone and then applied to `known.…`.
- **Finding names:** importing a name that does not exist lists those that begin alike
  (`from Rattle.day11.types use machine-zzz`); `machine::Op`'s type is `machine-Op`, its variants
  plain `Add`; the compiler's `integer_lt` is the logic's `ltb_ℤ` renamed; `grep -R`, not
  `grep -r`, because the logic's files are links.
- **Syntax that bit:** a clause of several lines starts below its `{`; a `.rt` clause names AnTT
  functions only after `ghost { from native.List use get_or };`; `rw` as a `let` needs a type;
  `rw e refl` fails on a `≤` goal (`rw e omega`); native `n + 0` and `suc n - 1` do not compute;
  `pub mod Classes` must be the first line of `specs/Lib.antt`.

## 5. Speed

- **With the same algorithm, Rattle is the fastest port** (48.7 ms over all 23 parts, against
  Rust's 65.9 ms and Go's 86.4 ms, on one quiet VM). The gap is largest on days with a hash map in
  the hot path; the likely reason is Rattle's default hasher, which uses a fixed seed (`FoldState`),
  while Rust's default is the slower, attack-resistant SipHash. Rust stays ahead on arithmetic and
  arrays (days 2, 8, 9). Before the reference rewrite, with each port's own algorithms, Rattle was
  the slowest compiled port (64.6 ms against 51.3 and 47.3 ms).
- **With each language's best, Go, Rust and Rattle end up level** (46.3, 46.7 and 48.7 ms): Rust's
  bit masks and FxHash win most single parts, Rattle wins day 10 part two. Rattle also starts
  fastest: a whole day often runs in about 1 ms in its own process.
- **The algorithm beats the language, again.** The review against the other ports turned day 7's
  dense elimination into a sparse one (309 → 6 ms on the VM); the reference algorithms took day 3
  from 11 to 3 ms and day 11 from 8 to 1 ms. Rattle's best variant is its reference on every day:
  no earlier version was repeatably faster.
- **Readability first, measured.** Day 10's array store for joint states saved about 8 ms under
  Rosetta for some 30 lines; natively the plain `HashMap` was even faster (23 against 27 ms), so
  the array went. The performance review kept only changes that read as well (day 9: the
  cell-rule pass only on failure, −45 %).

## 6. Against the Rust port

The same puzzles, the same reference algorithms and nearly the same source language
([`rust/`](../../rust/), [Rust lessons](../../rust/docs/lessons.md)); the totals are in section 5.

- **The code.** The Rust port keeps three versions per part (naive twin, reference, best) with
  criterion benches; Rattle keeps one solution per part, plus a plain-Rattle proof module on four
  days. The dialect's code reads like the Rust port's and needed no Rattle-specific idiom.
- **What is guaranteed.** Both are memory safe. Rattle adds a proof that the binary has no
  undefined behaviour and is the one that was checked, and on four days that an answer meets its
  spec. Like Rust in debug, the dialect still checks overflow and indices at run time; Rust's
  release build wraps on overflow instead.
- **Where each one wins** (same algorithm, warm): Rattle on 13 of 23 parts, at 0.4–0.9× Rust's
  time, including every part of the days that use a hash map (1, 5, 6, 7, 12, and day 10's part
  two); Rust on arithmetic, bits and arrays (days 2, 8, 9 and day 10's part one, 1.8–3.7×) and
  narrowly on days 3 part two and 4 (1.1–1.2×). Upstream issue
  [#128](https://github.com/anthropics/rattle/issues/128) shows the dialect's overflow checks
  keeping a loop scalar where plain Rattle or wrapping arithmetic vectorizes; whether that explains
  our arithmetic days was not measured. Cold, Rattle starts faster than Rust on 11 of 12 days
  (not on day 9).
- **Tools.** Rust has cargo, clippy, criterion, DHAT and `cargo test` in seconds. Rattle builds with
  Bazel: no package manager, no criterion (the shared `aoc` crate times a call), no
  `include_str!`, no `--tests` on `rattle build`, and the compiler only on x86-64 Linux.
- **The feedback loop.** Logic: plain `rustc` on the Mac (`scripts/rustc-check.sh`), as fast as the
  Rust port. The real compiler without proofs: Docker under Rosetta (`scripts/local.sh`). Proofs,
  verdicts, tests and answers: about 8 minutes on a VM started from the saved image
  (`scripts/check.sh`), against hours for a first bootstrap.

## 7. Measurement: first be clear about what is measured

- **Three different builds.** `scripts/local.sh` builds without `-O3` under Rosetta, Bazel builds
  with `o3 = True` natively; a ranking can flip between them (day 2 and day 10 part two did), and
  in a separate binary the code layout alone moved day 10 by about 15 %. Only the proved O3 build
  on the quiet VM counts.
- **A shared Mac is no benchmark.** With other agents running the load average reached 4–46; every
  number taken there is a ratio within one run at best. The cross-language tables were measured
  one language after another on the VM at load about 1.
- **Whole-process time is mostly start-up for small days.** Rosetta adds about 20 ms per process;
  `dayNN --bench` (the shared `aoc` crate) times one call in a running process instead.

## 8. Working with agents

- **Parallel agents need a quick, local oracle.** `rustc-check.sh` and the accepted answers let
  agents work without the compiler and without the VM; the main session then verified every
  claim (tests, answers, a scan for leaked answers) before committing per day.
- **Shared files need one owner.** Agents changed only their own port; root docs, CI and scripts
  stayed with the main session, and an agent's "no changes outside my folder" was checked with
  `git status`, not trusted.
- **The privacy scan must know every notation.** A scan for answers in plain and comma-formatted
  form missed day 6's `(x, y)` in another port's notes and Czech space-separated thousands in old
  history; both were found later, removed, and the history was rewritten. Benchmark logs print
  answers too, so they stay out of the repository.

## 9. Sandbox, cloud and tools

- **`$TMPDIR` differs inside and outside the sandbox.** A command run outside it read the wrong
  `$TMPDIR`, found nothing and overwrote four files with a header; git restored them. Use fixed
  paths in commands that leave the sandbox.
- **zsh does not split variables into words** (`gcloud … $G` failed; a list of files became one
  path); scripts that need it run under `bash -c`, and macOS's bash 3.2 has no associative arrays.
- **The working directory moves.** A `cd` in one command carries to the next, so relative paths and
  `cd ..` went wrong several times; absolute paths avoid it.
- **The cloud project's policies shape the VM:** Shielded VM with Secure Boot is required, a VM gets
  no service account and uses OS Login, and no project names go into the repository (`vm.env` is
  gitignored).

## 10. Read the upstream skills first, all of them

- **Rattle ships two skills** (`skills/rattle`, `skills/antt`), now installed in this repository's
  `.claude/skills/`. We read both `SKILL.md` files and the guide before the first proof, but not
  `references/errors.md` and `references/large.md`, and paid for it in iterations.
- **`errors.md` answers what we found by trial:** how types are named in specs
  (`from Rattle.CRATE.types use m-E as E`), the `with_elements` rule set that bridges `get_elem?`
  and `get_or` (we called the lemma by hand), and that "grind found no proof" means "do the
  induction yourself".
- **`large.md` confirms the order we ended up with** — run, test and time before proving; put the
  mathematics in lemmas that cite no goal; plant bugs at the end — and adds one idea we did not use:
  keep heuristics out of the proof (prove bounds and termination, and check a search's result
  through a narrow function or at run time). That would make parts of the search days provable
  without proving the search itself.
