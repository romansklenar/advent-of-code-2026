# Day 8: Word Pass (Rattle)

Solution: [`day08/src/main.rt`](../day08/src/main.rt) · other languages:
[Rust](../../rust/docs/day08.md), [Ruby](../../ruby/docs/day08.md), [Go](../../go/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A seed of letters grows step by step: step N takes the N letters starting at the Nth letter and
appends them in reverse order. The input gives the seed, a 1-based start position and a length. The
password is that slice of the grown string. Part two adds 10^14 to the start.

Edge cases:

- A missing, repeated or unreadable field, an empty seed, a seed that is not lowercase letters or a
  start of 0: `Error::Input`.
- A one-letter seed grows to two letters only (step 2 would copy a third letter that does not
  exist). A password inside those two letters is returned; one that reaches beyond them is
  `Error::NoAnswer`.
- A password longer than 2^20 letters, or one that reaches beyond position 2^60:
  `Error::Unsupported`.
- A length of 0 gives an empty password (the Go port answers `NoAnswer` there).

## The Rattle solution

The string is never built.

- After n steps the string is `L + n(n+1)/2` letters long, where L is the seed length.
- So block N occupies positions `L + N(N-1)/2 + 1 ..= L + N(N+1)/2`, and its k-th letter is a copy
  of position `2N - k`.
- A position beyond the seed is mapped back to its source. An integer binary search over N finds the
  block (no floating-point square root).
- The source is about the square root of the position, so a handful of hops reaches the seed even
  from 10^14.

The window is checked once, before any letter is read: it must end by position 2^60 (so that the
block arithmetic cannot overflow), and for a one-letter seed it must end by position 2. After that
`letter_at` cannot fail and returns a plain `u8`.

That is O(length x log position) in total, a matter of microseconds. The run time is the floor of
`scripts/local.sh` (process start in Docker under Rosetta), 20 ms before and after the clean-up
below (median of 3 runs on an Apple M4 Pro, load average about 4).

One test checks the mapping against a direct simulation of the first 600 letters for three seeds.
Another checks it against the example's string after eleven steps.

## Rattle notes

- The code uses only `u64` arithmetic, `str::find`, slicing by byte index, `bytes().all(..)`,
  `Option::ok_or_else`, `Result::map_err`, a `match` on a tuple of `Option`s with a guard and
  `String::push`.
- Rattle build (compiler at commit `3237c14`, `o3 = True`), before the clean-up (window check,
  one-letter seed, length cap, repeated fields): the program got a verdict, so Rattle proved it
  safe (no undefined behaviour) with no contract and no proof by hand, and the binary that runs is
  the verdict's. Its tests passed under `rattle_test`, and both answers matched `data/answers.txt`.
  The current code has been built only without proofs (`scripts/local.sh`); the proofs have not
  been re-run.
- Run time on the real input: 1 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM;
  provisional, not a benchmark.
