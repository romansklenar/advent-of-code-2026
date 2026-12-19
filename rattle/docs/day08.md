# Day 8: Word Pass (Rattle)

Solution: [`day08/src/main.rt`](../day08/src/main.rt) · other languages:
[Rust](../../rust/docs/day08.md), [Ruby](../../ruby/docs/day08.md), [Go](../../go/docs/day08.md)

> We do not copy the puzzle text or input here (AoC does not allow it); this is in our own words.

## Task

A seed of letters grows step by step: step N takes the N letters starting at the Nth letter and
appends them in reverse order. The input gives the seed, a 1-based start position and a length. The
password is that slice of the grown string. Part two adds 10^14 to the start.

Edge cases:

- A missing or unreadable field, an empty seed or a start of 0: `Error::Input`.
- A one-letter seed: `Error::Unsupported`, because it cannot grow (step 2 would read past the end of
  the two-letter string).
- Positions beyond 2^60: `Error::Unsupported`.
- A length of 0 gives an empty password.

## The Rattle solution

The string is never built.

- After n steps the string is `L + n(n+1)/2` letters long, where L is the seed length.
- So block N occupies positions `L + N(N-1)/2 + 1 ..= L + N(N+1)/2`, and its k-th letter is a copy
  of position `2N - k`.
- A position beyond the seed is mapped back to its source. An integer binary search over N finds the
  block (no floating-point square root).
- The source is about the square root of the position, so a handful of hops reaches the seed even
  from 10^14.

That is O(length x log position) in total, a matter of microseconds.

One test checks the mapping against a direct simulation of the first 600 letters for three seeds.
Another checks it against the example's string after eleven steps.

## Rattle notes

- The code uses only `u64` arithmetic, `str::find`, slicing by byte index, `bytes()` and
  `String::push`.
- The `NoAnswer` variant is kept for the shared shape but never built, so `rustc` warns about dead
  code.
- Rattle build (compiler at commit `3237c14`, `o3 = True`): the program gets a verdict, so Rattle
  proves it safe (no undefined behaviour) with no contract and no proof by hand, and the binary that
  runs is the verdict's. Its tests pass under `rattle_test`, and both answers match `data/answers.txt`.
- Run time on the real input: 1 ms for the whole process, one run on a 32-vCPU x86-64 cloud VM
  (n2-standard-32); provisional, not a benchmark.
