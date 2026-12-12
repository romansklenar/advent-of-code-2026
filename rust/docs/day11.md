# Day 11: Sprawling Warehouse

Solution: [`src/bin/11.rs`](../src/bin/11.rs) · benchmark: [`benches/day11.rs`](../benches/day11.rs)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

> **Simplified on 2026-12-13:** the hand-written byte parser `parse_fast` (~70 lines and six
> tests, saving about 7 µs) was removed; both parts use `parse`, which got a strict `number`
> helper so it still rejects a leading `+`. `part_one` is now the plain simulation, so there is no
> separate `part_one_naive`. The measurements of `parse_fast` below stay as history. Why:
> `docs/lessons.md`, section 6.
> A/B measurement against the previous commit (alternating runs, two rounds): `part_one`
> 2.1–2.2 → 10.8–11.1 µs (the parser is now `split_once` + `str::parse` again), `part_two`
> unchanged (1.02–1.06 → 1.01–1.02 ms). We accept the ~9 µs.

The "from day 9 on" workflow: solve, pass the examples, verify independently and submit.
Optimisations, tests, review and this documentation came only after acceptance. The first star was
accepted at about 6:04, the second at 6:47.

## Part 1

**Task:** a program for a computer with a single register (the accumulator). There are only two kinds
of instruction: `acc = acc + X` and `acc = X − acc`. Each may have a condition `if acc < Y` or
`if acc > Y` and runs only when the condition holds. The accumulator starts at 2026 and the program is
run once from top to bottom; the result is the final value. The example from the puzzle
(12 instructions) gives 3545 (`data/examples/11.txt`).

Our input has 185 instructions, 93 of them with a condition and 73 of the `X − acc` kind. The numbers
have up to 14 digits, so we compute in `i128`. `i64` would be enough for the input, but `i128` leaves
headroom for the intermediate results in part two as well.

### Algorithm

Direct simulation (`run`): O(n) for n instructions.

### Optimisations and why

| Step | `part_one` (benchmark) | Why |
|---|---|---|
| `parse` via `split_once` + `str::parse` (`part_one_naive`) | 9.1 µs | starting point, 8.9 µs of it parsing |
| hand-written byte parser (`parse_fast`), only skips the fixed parts | 1.7 µs (−80 %) | see below |
| `parse_fast` checks every fixed part (after code review and `/simplify`) | 1.97 µs (−78 %) | correctness: see below |

The simulation itself takes a fraction of a microsecond, so the only thing that can be sped up is
reading the input. Every line has a fixed skeleton (`acc = `, ` - acc`, `acc + `, ` if acc < `).
`parse_fast` builds the numbers digit by digit, and at first it only skipped the fixed parts by their
length. The review showed that it then silently reads `acc = acc - 5` as `acc + 5`, or `5 + acc` as
`5 - acc`. Now it verifies every fixed part (`literal`) and fails with a message on anything else,
just like the strict `parse`.

At first the check cost 55 % of the time (1.7 → 2.65 µs, verified by alternating measurements of the
old and new version). The cause was building the error message directly in `literal`, which prevented
the function from being inlined into the loop. After moving the panic into a separate function with
`#[cold]` and `#[inline(never)]`, +10 % remained (1.92 µs; 1.87 µs with no check at all).

The strict `parse` stays as a reference, and the test `test_parsers_agree` verifies on 500 random
programs and on the example that both give the same instructions.

### Independent verification

A Python script (a regular expression per line, arbitrary-size integers) gave 3545 on the example and
the same number on the input.

### Result

On our input: the accepted answer, kept in the gitignored `data/answers.txt` (accepted on adventofcode.com on 2026-12-11).

## Part 2

**Task:** the program has to be used in reverse. We look for **how many integers** x (negative ones
included) the program turns into 2026. Example: 40 such numbers, all between 412 and 507.

### Why the answer is always finite

An instruction splits the numbers into at most two half-lines (where the condition holds and where it
does not). On each of them it is injective: either a shift by X, or the mirroring `X − acc`. So after
one instruction every value has at most 2 preimages, and after n instructions at most 2ⁿ. The answer
is therefore always finite, even though it can be huge. Ours is over 10¹⁴, so brute force is out of
the question.

### Algorithm 1 (rejected): forwards, piece by piece (`pieces`, `count_preimages`)

The program is a piecewise affine function. On each interval of inputs, acc = ±x + c. Running the
program with a set of pieces (an interval of x, a sign, an offset) splits a piece in two at each
condition, and at the end solves ±x + c = 2026 in every piece. It is exact, but there can be up to
2^(number of conditions) pieces: on the input with 93 conditions the computation did not finish in
5 minutes. It stayed only as an independent check in the tests on small programs.

### Algorithm 2: backwards via preimages of intervals (`part_two_naive`, `inputs_for`, `preimage`)

We go from the end with the set of values from which the program should end at 2026. At the start it
is just {2026}. The preimage of an interval under an instruction has two parts:

- **where the instruction runs:** the interval shifted by −X (for `acc + X`) or mirrored as
  `X − interval` (for `X − acc`), clipped to the half-line where the condition holds;
- **where it is skipped:** the interval unchanged, but only its part outside that half-line.

A condition is represented by the type `Guard` (`Always`, `Below(y)`, `Above(y)`). Its method `split`
divides an interval into the part where the instruction runs and the part where it is skipped. Because
the region where the instruction runs is a half-line, each part is a single interval. The simulation,
the backward computation and the forward piecewise version thus all read the condition the same way.
The backward computation also needs no "infinite" value, because the intervals start from a single
point and stay bounded.

So the preimage of an interval is at most two intervals. After each step the overlapping or adjacent
intervals are sorted and merged (`normalise`). The answer is the sum of the lengths. The final list
has **74,860 intervals** and covers numbers from −3.6 · 10¹³ to 1.05 · 10¹⁴. Interestingly, for the
first 100 steps from the end it stays a single interval; the set only falls apart in the upper part of
the program (546 intervals after 150 steps).

Complexity: O(n · m log m), where m is the number of intervals (sorting in every step).

### Independent verification

1. **Brute force on the example:** all 40 numbers in the window ±20,000 (412 to 507) lie in the found
   intervals.
2. **Python:** its own backward computation (a different representation, Python integers, ∞ as 10⁴⁰)
   gave the same 74,860 intervals and the same sum.
3. **Checking the bounds with forward runs:** for each of the 74,860 intervals the program gave 2026
   at both ends and at 50 random points inside, and a different value just past both ends. This
   verifies that the intervals are neither too wide nor cut short.

### Algorithm 3 (final): merging instead of sorting (`part_two`, `inputs_for_merge`)

Sorting in every step is unnecessary:

- a **shift by −X** keeps the order of a sorted list, **mirroring** only reverses it;
- **clipping to a half-line** selects a contiguous run of the sorted list;
- the **skipped parts** stay where they are.

The result is thus a merge of two sorted lists in one linear pass, applying the rule about adjacent
intervals along the way. Two buffers alternate between steps (`std::mem::swap`), and the helper buffer
for the parts where the instruction runs is reused.

| Step | `part_two` (benchmark) | Why |
|---|---|---|
| backwards with sorting (`part_two_naive`) | 4.1 ms | starting point |
| merging instead of sorting + `parse_fast` (`part_two`) | 1.36 ms (−67 %) | O(n · m) instead of O(n · m log m), fewer allocations |
| + instructions without a condition only shift or mirror the list, without merging; one skipped part per interval (`Guard::split`) | 0.97 ms (−76 %) | 92 of the 185 steps have no condition, and both shifting and mirroring keep the list disjoint |

## Tests

- `test_part_one`, `test_part_two`: the example from the puzzle and the samples from the text
  (11 → 8 → 85, condition 90 → 100), in part two also brute force on the example;
- `test_parser_rejects_unknown_operator`, `test_parser_rejects_plus_sign`,
  `test_parser_checks_fixed_parts`, `test_parser_checks_the_mirror_form`,
  `test_strict_parser_rejects_unknown_operator`: a malformed line ends with an error and a message,
  never with a silently wrong result (until 2026-12-13 these ran on `parse_fast`, and
  `test_parsers_agree` compared both parsers on 500 random programs);
- `test_part_two_versions_agree_on_random_programs`: 1,000 random programs with 1–12 instructions and
  small numbers. The naive and the final backward version must give the same intervals, brute force
  in the window ±400 must match membership in the intervals exactly, the forward piecewise version
  must give the same count, and the count must not exceed 2ⁿ;
- `test_preimage_bounds`: an empty program (exactly one solution, 2026) and a single conditional
  instruction with one or two preimages.

## Benchmark and profiling

`cargo bench --bench day11` (Apple Silicon, release, real input):

| Function | Time |
|---|---|
| `parse` | 8.5 µs |
| `parse_fast` | 1.8 µs |
| `part_one_naive` | 8.7 µs |
| `part_one` | 1.97 µs |
| `part_two_naive` | 4.05 ms |
| `part_two` | 0.97 ms |

Measured on a heavily loaded machine (load average 14–25, other jobs running at the same time). The
absolute numbers therefore vary by up to tens of percent. Decisions were made by alternating
measurements of both versions right after each other.

DHAT (`cargo solve 11 --dhat`):

| Part | Total allocated | Peak | Blocks |
|---|---|---|---|
| 1 | 14.8 kB | 14.8 kB | 1 |
| 2 (before `/simplify`) | 25 MB | 12.6 MB | 50 |
| 2 | 21 MB | 10.5 MB | 49 |

Part one allocates only the vector of instructions. In part two the memory is three vectors of
intervals at 32 bytes each (`(i128, i128)`): the current one, the next one and the parts where the
instruction runs. While growing to 74,860 entries they double their capacity several times.

## Code review and simplification (2026-12-11)

- **Code review:**
  - the fast parser now fails on malformed input just like the strict one (see part 1);
  - both parsers reject any operator other than `<` and `>`;
  - the doc comment of the forward version says that it grows exponentially;
  - the benchmark also measures `parse_fast`.
- **`/simplify`:**
  - a type `Guard` with a method `split` instead of `Option<(bool, i128)>`, which every algorithm
    converted in its own way;
  - `Instruction::apply` and `undo`;
  - a shared `push_merged` for the naive and the merging version, and `count` in the naive version
    too;
  - `split` for pieces computes the threshold directly in x coordinates;
  - the ∞ sentinel remains only for the initial region of the forward version.
- **Not adopted:**
  - **`i64` instead of `i128`:** the values in the input are below 2⁴⁶ and the intermediate results
    below roughly 2⁵⁴, so `i64` would be enough and merging would be an estimated 1.3–1.8× faster.
    Safety would, however, rest on a hand-made estimate of the bounds, so `i128` stays;
  - **a shared number parser:** days 6 and 7 have similar functions, but a shared version in `lib.rs`
    would touch finished days;
  - **a deferred affine map** for instructions without a condition (shifts and mirrorings would only
    be composed and applied at the next condition). The fast path without merging gave most of the
    gain more simply.

## Operational note

The push after part one hung over HTTPS for 16 minutes (network). After killing it and retrying with
`timeout` it went through immediately. From now on, pushes run with a time limit.
