# Advent of Code 2026 – Python

The same puzzles as the other ports next door, solved again from scratch in Python with nothing but the standard
library. The shared `../data/` holds the inputs, examples and `answers.txt`; nothing is copied here. Lessons learnt:
[`docs/lessons.md`](docs/lessons.md); public Python solutions compared with ours: [`docs/community.md`](docs/community.md).

## Setup

```sh
scripts/toolchain.sh    # Python 3.15 (mise.toml), ruff and mypy (requirements-dev.txt) into .toolchain/; needs mise
```

Everything stays in `python/.toolchain/` (gitignored, about 0.2 GB): delete that directory to uninstall it all. Without
it the `Makefile` uses the `python3` on `PATH`. The solutions and the harness need no package; ruff and mypy only check
them. In Claude Code's Bash sandbox everything runs except the installation.

## Commands

Run from `python/`. In a git worktree, whose own `data/` has no inputs, set `AOC_DATA=/path/to/data`.

| Command | What it does |
|---|---|
| `make check` | before a commit: ruff, mypy, every test, and the check that all versions agree |
| `make test FILTER=day01` | one day's tests with its accepted answers (without `FILTER`: all) |
| `make solve DAYS="1 7"` | answers on the real input with the time of this first call, checked against `data/answers.txt` |
| `make bench DAYS=1` | warm time of one call of every version, each in a process of its own |
| `make bench-check` | no timing: every version gives the same answer (it says where the naive one refuses the input) |
| `make format` | ruff's safe fixes and its formatter, in place |

`python -m aoc` lists the commands of the program itself, among them `solve --startup`, which measures the start alone, and
`bench --no-naive`.

**What `bench` measures.** CPython specialises hot bytecode while it runs, so a call repeats in rounds of half a second
until five in a row agree within 3 % (20 s at most, else the line says `NOT STEADY`). Then comes the measurement of the
other ports: the median of 21 samples of at least 10 ms, 5 samples for calls over 100 ms. The line also gives the very
first call, the length of the warm-up, the processor time per elapsed time, and whether the JIT is on, as the
interpreter itself reports it. The JIT is experimental and off by default; `PYTHON_JIT=1` turns it on.

Benchmark one thing after another on a quiet machine and record the load average.

## Layout and conventions

- `aoc/dayNN.py`: one function per version, `(str) -> int` (or `str` when the answer is not a number), and at the end
  `DAY = Day(...)`, which lists the parts and their versions. A limit or a setting that tests change is a second
  parameter with a default.
- Names: functions and methods used only in their file have a leading underscore; constants, types and classes never do.
  A note on a constant or a type is a string below it. The limit of a naive version is a constant `NAIVE_…`.
- Up to three versions of a part:
  - **naive** (`part_one_naive`): the first straightforward solution, the oracle for tests. It may refuse an input that
    would take it too long as unsupported.
  - **reference** (`part_one`): the algorithm every port shares, `../docs/algorithms.md`.
  - **best** (`part_one_best`, in `aoc/dayNN_best.py`): only where the reference takes over 10 ms and best is at least
    twice as fast. Otherwise best = reference. It takes the parser and checks from `dayNN.py` with `lazy from … import`,
    as that file imports it in turn.
- Order of a file: constants and types, naive, reference, helpers, parser, `DAY`.
- A breadth-first queue is a list and a `for` loop over it, which also visits what is appended meanwhile.
- Readability comes before speed; parts under 10 ms are not tuned.
- Errors (`aoc/errors.py`): `NoAnswer`, `Malformed` or `Unsupported`. A solution raises nothing else on any input and never
  returns a silently wrong value.
- **Integers are exact**, as in the Ruby port: where the other ports refuse what leaves 64 bits, Python goes on. No floats:
  `//` and `math.isqrt`, not `/` and `sqrt`; exact fractions are `fractions.Fraction`.
- Read words with `words` and `lines_of_words` and numbers with `to_number` (`aoc/text.py`), which also accepts a sign
  (`+7`). Rows of a map that hold no blanks are words too; read other maps line by line with `split("\n")`. Day 2 has a
  rule of its own, the same in every port. Do not use `split()` and `strip()` without an argument, `splitlines()` or
  `int()` on text from the input: they know the blanks and digits of every script, and `int` reads `1_000`.
- Nothing depends on the order of a set, which for strings changes with every run. Dicts keep the order of insertion.
- No recursion whose depth grows with the input: Python stops at about 1000 calls.
- Annotate everything (`mypy --strict`); no `Any`, `cast` or `type: ignore` in a solution.
- `tests/test_dayNN.py`: a `support.DayTest` with the examples, edge cases, random inputs on which the versions must agree,
  and the inherited check of the accepted answers.
- `docs/dayNN.md`: the task in our own words, the solution, measurements, rejected attempts.
