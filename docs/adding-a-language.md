# Adding a language

How to solve all of Advent of Code 2026 in another language and compare it with the ones already here: the
process, validation and benchmarking, step by step. For developers and for AI agents that start with an empty
context. Written on 2026-12-28 after the Swift port, the fifth language here, and extended after Kotlin, the sixth.
"The user" is the owner of this repository; "the lead" is the session or person that runs the port.

`<lang>` is the new directory (`swift`, `go`, …), `NN` a day with two digits, `N` without padding.

## 0. Read first, in this order

1. `AGENTS.md` (rules for every language), `README.md` (why the experiment exists).
2. `docs/algorithms.md`: the reference algorithm of each day, the error contract, known differences.
3. `docs/benchmarks.md`: what is measured and how.
4. `swift/README.md`, `swift/docs/lessons.md`, `swift/Makefile`, `swift/Sources/AdventOfCode/Support/`,
   `swift/Tests/AdventOfCodeTests/Support.swift`, `swift/Sources/bench/main.swift`: the leanest harness to
   imitate. `go/README.md` and `go/internal/aoctest` are the second model.
5. The lessons of the other ports: `<port>/docs/lessons.md`.

The lead may read all of this. The agents that solve days may not (section 4).

## 1. What the user wants (decisions, not suggestions)

**Goal:** learn what the algorithm, the language and the compiler each contribute. Honest, reproducible
numbers and lessons matter more than winning.

| Topic | Decision |
|---|---|
| Language of work | Chat in Czech; code, docs and commit messages in English |
| Installing | Check what is needed first, then **ask before installing** anything, with sizes. Everything goes into one gitignored directory, `<lang>/.toolchain/`, so that deleting it uninstalls it (model: `kotlin/scripts/toolchain.sh`: mise with all its directories redirected, package caches too). No Docker images of a gigabyte or more on the owner's machine |
| Solving | **Each day in its own subagent, in parallel, always with a clean context and good input instructions** |
| From scratch | Never translate another port. Own solution first, then the other ports' *docs*, never their source |
| Versions | At most three per part: naive (oracle), reference (shared algorithm), best. No micro-variants |
| Readability | Largely outweighs speed. Keep faster code only for a large, measured gain on a part that takes milliseconds |
| Docs against code | The code wins: follow it, and **list every inconsistency found in the final reply**. Fix docs only after checking the code |
| Drift | When the work leaves the session's goal, say so once and suggest returning or a separate session |
| Privacy | Never publish puzzle text, inputs or accepted answers, nor values that give them away (factors, sizes of the real input). Never name the employer or the cloud project id |
| Commits | Conventional Commits; tooling first, **then one commit per day**. No session trailer. Commit when asked; **push only after an explicit yes** |
| Submitting | Always ask before submitting an answer (the event is complete, so there should be nothing to submit) |
| Benchmarks | Final numbers only from the cloud VM: **same image, machine type and parameters as the other languages, all of them in one run**. Numbers from the Mac are provisional |
| VM | Delete it with its disk after every run and check that nothing is left |
| After day 1 | Stop and let the user approve the harness, the brief and the way of working before days 2–12 |
| Limits found on the way | Improve them if the code stays readable; research online first, with sources |
| Community | Compare with public solutions in the same language; adopt only what is simpler or clearly faster |

## 2. Preparation (lead)

1. **Ask the sessions that did it before**, if they are running (`ListAgents`, then `SendMessage`): what the docs do
   not say, what had to be redone, which numbers were wrong. Ask for user decisions and opinions separately.
2. **Check the toolchain:** compiler, test framework, formatter or linter, profiler. Prove it with a throwaway
   "hello world" package that builds, tests and runs optimised, *before* designing. Note:
   - what fails only inside the Bash sandbox (package managers and caches often do);
   - what differs outside it: `$TMPDIR` is another directory there, so use absolute paths;
   - Linux x86-64 support, because both CI and the benchmark VM run it.
3. **Check free disk space** and give sizes in the request to install.
4. **Agree on the plan with the user**: scope, versions, what counts as done. Then build.
5. **In a git worktree** (several ports at once): branch `port/<lang>` from `origin/main`. The gitignored files exist only in
   the main checkout, so point `AOC_DATA` to its `data/` and never copy it. Install the toolchain into the worktree's own
   `<lang>/.toolchain/`. Touch shared files only at the very end, in commits of their own, after a rebase on `origin/main`.

## 3. The harness (lead, before any day)

Keep it small; Swift's is about 460 lines, commands and Makefile included. It must have:

- **One solve signature:** raw input text → answer or a typed error. Three error kinds: *no answer*, *malformed*,
  *unsupported* (with overflow as a case of it). Decide now what overflow does in the language (wraps, traps,
  promotes) and add checked helpers if it can wrap or kill the process.
- **Data access:** `../data`, overridden by `AOC_DATA`; fail loudly when no examples are found, so that a wrong path
  cannot silently skip checks. Real inputs and `answers.txt` may be missing (CI) and answers alone may be
  missing (the VM).
- **A registry** of days, parts and versions (naive, reference, best) that `solve`, `bench` and the tests share.
- **Test helpers:** every version gives this answer; every version fails with this kind; all versions agree.
  Only the naive version may abstain (*unsupported*), and **the agreement check must fail when it abstains
  although the others answer**. Otherwise it compares nothing and passes.
- **An accepted-answers test** over every version of every part against `data/answers.txt`, skipped without data.
- **`solve [days]`** prints answer, ✓ or ✗ and time; `solve` with a start-up-only option.
- **`bench [days]`** prints one line per version, `day 1 part 1 reference: 80.53 µs`: median of 21 samples of at least
  10 ms. **`bench --check`** only checks agreement. Both reject days that do not exist.
- **What the harness must not let pass** (each happened): a naive version that refuses an input where the test expects an
  answer, unless the test says so; every version crashing with the same error in `bench --check`; a failing test that is
  not named; a message that prints the real input or the accepted answer.
- **`make check`** = lint + tests + `bench --check`. Tests of a compiled language run optimised.
- **A shared helper for splitting text into words**, on bytes. Without it every day writes its own.
- **`README.md`** with the conventions, and an empty stub per day so that the project always builds.

Avoid heavy libraries in the harness: they show up in the cold-start numbers (Swift's Foundation: about 1 ms).

## 4. Solving the days

**Order:** day 1 alone, to try out the brief. Review it critically, fix brief and harness. Then days 2–12 in waves of
four at most, hardest first: 12, 10, 9, 7, then 11, 3, 5, 6, 4, 8, 2. Start the next agent when one finishes. One day took
an agent 4 to 15 minutes and about 100,000 to 160,000 tokens in the Swift port, 8 to 30 minutes and 120,000 to 190,000 in
the Kotlin port. Spawn agents **without a name**: with `teammateMode: iterm2` a named one starts in a terminal pane, where its
command line was cut off and it never ran.

**Isolation:** give each agent a private copy of `<lang>/` in the scratchpad, with `AOC_DATA` pointing to the real
`data/`. It copies back only its own files. So one agent's broken build cannot stop another.

### Brief for a day agent (template)

Write it to a file, point each agent to it, and add the day's traps in the prompt.

```text
You solve ONE day from scratch in <language>. Aim: clear, idiomatic code and an honest comparison.
Paths: REPO (read-only except the final copy), WORK (your private copy). Your files, the only ones you change:
solution, best variant (only if justified), tests, docs/dayNN.md.
Read first: WORK/README.md, the harness, day 1 with its tests and docs (the model), data/puzzles/NN.md,
data/examples/NN*.txt, data/inputs/NN.txt.

Order of work
1. Your OWN naive solution of both parts from the puzzle text. Until it gives the accepted answers, do not open
   any other port's docs, nor docs/algorithms.md.
2. Examples in tests, then `solve N` must print ✓ for each part.
3. Only then read your day in docs/algorithms.md and REPO/*/docs/dayNN.md. NEVER other ports' source or tests.
4. Write the reference with the shared algorithm, its validation inside the timed call, and its error contract.
   If the naive version already is that algorithm, find a really different oracle or list only the reference.
5. Measure. A best variant only where the reference takes over about 1 ms AND best is at least 1.5× faster.
   Rejected attempts go into the docs, not the code.
6. Reread as a reviewer: remove, rename after the puzzle, then write the docs.

Code: standard library only (or the packages the user has allowed for this language, as `elmcraft/core-extra` for
Elm); default map and set; bad input never crashes; nothing depends on hash order;
a naive version that cannot finish refuses BEFORE it uses time or memory.
Tests: examples, edge cases, malformed, empty, overflow, seeded random inputs against the naive version, under
5 s in total. Break the reference once on purpose and see the tests fail.
Never: git (not even status), submitting, installing, changing files outside WORK, puzzle text, accepted answers
or values that give them away.
Docs (50–110 lines): task in own words, solution, what the language brought, measurements with the load average,
rejected attempts, tests. Separate what was measured from what is a guess.
Finish: lint, tests, `solve N` ✓, `bench --check N`; copy your files back.
Report (250 words): checks, algorithms, times with load, what the language helped or hindered, every
disagreement between docs and code, anything uncertain.
```

Exact commands belong in the brief too, with the note which of them must run outside the sandbox. What the Kotlin port
added to its brief:

- `data/puzzles/NN.md` contains the accepted answers: never copy them anywhere.
- `solve` runs the version named *reference*; register the naive one there until the reference exists. On days 9, 10 and
  12 a naive version cannot reach the accepted answer, so the own real solution comes first.
- Where the prompt and `docs/algorithms.md` disagree, `docs/algorithms.md` wins. The lead's own traps were wrong twice.
- To measure a rejected variant, register it for a while as an extra part and run it in turns with the reference. Other
  agents keep the machine busy: do not wait for quiet, call every number provisional.
- Keep a command under about 90 s, or the tool moves it to the background.
- Say at the top of the *prompt*, not only in the brief: no git at all, not even `git status`.

### Traps per day

| Day | Trap |
|---|---|
| all | Only `\n` ends a line, and only characters up to the space are blank: library functions often know more (a lone `\r`, U+00A0, digits of other scripts, a leading `+`, `1_000`). Decide on purpose, compare with "Contract differences" |
| 1 | Ties go to the smaller ID; product can overflow; fewer than three distinct IDs is *no answer* |
| 2 | Input ends with a newline; keep a naive version that really simulates |
| 3 | Ragged maps; `a..<b` with b < a crashes in some languages |
| 4 | `?` matches anything but matching is not transitive: compare with the first *legible* colour; no small cut-off for the length |
| 5 | A digit after a displayed 0 replaces it; multi-digit replacements go left to right without overlaps; one search for both parts is wrong in general |
| 6 | Check that the wiring really is a grid; repeated wires count once; anchors on one line still have an answer when all fitting orientations agree. The examples never use the puzzle's own anchors: test them on a made-up grid |
| 7 | The input repeats names; solve a linear system with exact fractions; prove that the target is unique; contradictions are *malformed*; reduce fractions before multiplying |
| 8 | Integer binary search, no floating point; a naive version must refuse before it allocates |
| 9 | Propagation alone may finish the real input, so test the search on made-up boards; chessboard parity rules out many boards at once. A limit on guesses does not bound the time: try two 7 × 7 rooms with 10,000 columns of wall between them |
| 10 | Hardest search: plain joint search is impossible on the real input; state what is unsupported; limit states and memory for the whole input, not per region |
| 11 | Part one is a plain simulation (no twin); for part two a set of ranges walked backwards is a good oracle that solves the real input |
| 12 | Part one only; 64-bit distances; the full map can never be built. A plain queue with flat arrays beat the heap 5–6× |

## 5. Validation

1. **All days together:** tests, lint, `solve` with 23 ✓, `bench --check`.
2. **Examples only:** run the same with `AOC_DATA` pointing to a directory that has just `examples/` (this is CI).
3. **Three reviews with clean contexts, read-only** (let them compare the error kinds with other ports' *code*, and let the
   readability reviewer try its proposals in its own copy): correctness of days 1–6, of days 7–12 (both must reproduce every
   finding in their own copy, with random and mutated inputs), and readability across all days.
4. **Apply the findings once**, after all reviews are in, then repeat step 1.
5. **Test the tests:** break about five solutions in a copy and see the right tests fail, again after any mass edit of
   assertions. Every new test must fail once on broken code: one passed for the wrong reason.
6. **Search the files for accepted answers** (plain and with thousands separators) and read the measurement sections
   for sizes of the real input. In every commit, not only at the end.
7. **Linux:** build and test on the VM. Tests must skip, not fail, where inputs exist but answers do not. Compare the VM's
   answers on the Mac; `answers.txt` never leaves it.
8. **CI job** in `.github/workflows/ci.yml`: lint, tests, `bench --check` on `ubuntu-latest`. An official container saves
   an installation.

What the reviews found in the Swift port: no wrong answer, but a missing test for a limit, a memory limit that many tiny
regions slipped under, a benchmark command that accepted day 99, and text splitting written eleven times.

What the reviews added in the Python port: again no wrong answer, but inputs of some kilobytes that took minutes or
gigabytes (days 5, 7, 10 and 12), so let the reviewer build inputs *against* each limit and queue; a benchmark that timed a
version that crashed; and twelve styles of names and limits, so write those rules into the README before day 1.

What the reviews added in the Elixir port: a best version that refused what the reference answered; limits that bounded
memory but not time; and gaps that the agreement check hides, as all versions share the parser. So test limits and allowed
characters with fixed answers. Measure a shared helper on the days with many lines, not only on day 1.

What the reviews added in the Elm port: a limit that did not count the most expensive steps, so an input of 43 kB took
11 s; and tests that a broken limit passed, as only lowered limits were tried. Removing a best version can take away the
only oracle of a test, which then compares the reference with itself and always passes: look for it.

## 6. Benchmarking

**While developing (Mac):** compare versions only with each other, alternately, with the load average noted. Look at a
profile before optimising. Repository numbers from the Mac are marked provisional.

**Final run (VM), about an hour in total:**

1. Prepare the scripts in `rattle/scripts/`: toolchain with a pinned checksum in `bench-setup.sh`; warm run and a cold
   line in `bench-vm.sh`; a parser and the column in `bench-table.py` (`LANGS` and `order`).
   Link statically if that is how the language ships programs, as Go and Rust do; say so in the docs.
2. Settings of the VM are in the gitignored `vm.env`, at present only in `.claude/worktrees/rattle-port/rattle/vm.env`
   on the owner's machine (template: `rattle/scripts/vm.env.example`). Mask the project id in all output,
   and the login name on the VM too: it appears in home paths and prompts and can name the employer.
3. Create the VM from the image family `aoc-rattle`, type `n2-standard-32`, with the options in `rattle/README.md`, plus
   `--max-run-duration 3h --instance-termination-action DELETE`, so that it removes itself if anything goes wrong.
4. **The image is out of date:** it has no Swift and an older Rattle build. Run `bench-setup.sh` on the VM, and
   `rattle/scripts/check.sh` with `RATTLE_PROJECT`, `RATTLE_ZONE` and `RATTLE_VM` set (about 8 minutes, with proofs).
   Then stop the Bazel server.
5. Upload with `git archive HEAD` (committed code only) over `~/bench`. The inputs are already on the image; answers and
   puzzle texts never go there.
   Delete the old port directories in `~/bench` first (keep `data/`), and run `bundle install` in `ruby/`.
6. Wait until the one-minute load is below 1, then start `bench-vm.sh` detached with `nohup`. It took 33 minutes for six
   columns and 57 for thirteen. Start it with `setsid … < /dev/null &`, or the `ssh` call hangs. Poll for
   `~/bench-results/DONE`, and copy the logs while it runs: `gcloud` may log the owner out at any time, and then nobody
   can reach the VM before it deletes itself.
7. Download the logs, run `bench-table.py`, look for errors in the logs, and compare the other languages with the
   previous run: totals should agree within a few per cent.
8. Delete the VM with `--delete-disks=all` and list instances and disks to confirm.
9. Replace the tables and rewrite the text of `docs/benchmarks.md`; update the table in `README.md`.

**Reading the numbers:** the total is a *sum* over 23 parts, and days 10 and 12 make up most of it (82 % for Swift). Also say
how the language does per kind of day: text, hashing, arrays, search. Same-algorithm compares languages;
best-per-language compares whole solutions. Never compare numbers from different runs or machines.

**Mistakes that made numbers wrong before:** machine under load (up to 1.5×); a stale build; environment variables leaking
into child processes (Ruby's start-up more than doubled); comparing the same binary twice because of `$TMPDIR`; publishing
provisional numbers that another session copied. Flags that get lost: Bundler restarted Ruby as the version pinned
in `Gemfile.lock` and dropped `--yjit`; ask the runtime itself what is on. For a JIT language: report warm and cold separately
and state the warm-up, run each version in a process of its own, and print the first call and the processor time.

## 7. Finishing

1. **Community comparison** (`<lang>/docs/community.md`): 3 to 6 public repositories for 2026, pinned to a commit. Read them,
   never run them; copy no code. Rank ideas; adopt few.
2. **`<lang>/docs/lessons.md`:** speed, what the language is like, memory, tests and review, rejected ideas, tools.
3. **Shared files:** `AGENTS.md` (layout row, answers check, a section for the port), `README.md` (language, why, results,
   outputs), `docs/algorithms.md` (contract differences), CI. Tell the other sessions before you touch them.
4. **Check statements about other ports** against their code; they go stale.
5. **Commits:** harness, one per day (let the registry grow, so that every commit builds), lessons, then the rest by topic.
   Explicit paths only. Scan the commits for answers and for the employer's name.
6. **Push** after the user agrees: fetch first, merge what is new, `timeout 120 git push`, then watch CI to the end.
7. **Clean up:** scratch copies take gigabytes (1.6 GB for Swift). Deleting may need the user's approval; do not work around
   a denial. Save lasting facts to memory.

## 8. Working environment

- Several sessions share one working tree and `main`: never revert or stash what is not yours; a push by one
  publishes the local commits of all.
- Outside the sandbox: package managers, SwiftPM, `gcloud`, `git push`, `git fetch`, `gh`. Everything else inside.
- An automated check may deny a command. Report it; do not reach the same goal another way.
- Reports of subagents are claims: check status, diffs and tests yourself.
- Subagents often run `git status` first even when the brief forbids git; harmless, but say it clearly.
- In shell scripts use `local` in functions: a clobbered loop variable stopped the commit script halfway.
- Slow commands: split independent ones and run them in parallel, but never benchmarks.

## 9. Action plan (checklist)

- [ ] Read section 0; ask earlier sessions; check toolchain, sandbox, Linux support and disk
- [ ] Ask the user to approve installs and the plan
- [ ] Harness, README, day stubs, `make check`
- [ ] Brief; day 1 by one agent; review; correct brief and harness
- [ ] Days 2–12, one clean agent each, about four at a time
- [ ] All 23 parts ✓; examples-only run; three reviews; fixes; broken-solution check
- [ ] Privacy scan; commits (harness, days, lessons) when the user agrees
- [ ] Community comparison; adopt little
- [ ] VM: Linux build and tests, then all languages in one run; delete the VM
- [ ] Benchmarks, README, AGENTS, algorithms, CI, lessons
- [ ] Final report: results, limits, inconsistencies; ask for the push; watch CI
- [ ] Clean up; update memory

## 10. State on 2026-12-28

- Rust, Go, Ruby (with Spinel), Rattle, Swift and Kotlin (JVM and native) are complete (Rattle has no CI job).
- Python, Elixir and Elm are complete too, all nine measured in one run on 2026-12-29 (about two hours of the VM).
- A VM run costs money (n2-standard-32: about 1.7 USD per hour, list price): tell the user the price when asking.
- Known leftover: the VM image is out of date (section 6).
