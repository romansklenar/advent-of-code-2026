# Day 8: Word Pass (Rattle)

Solution: [`day08/src/main.rt`](../day08/src/main.rt) · other languages:
[Rust](../../rust/docs/day08.md), [Go](../../go/docs/day08.md), [Swift](../../swift/docs/day08.md),
[Kotlin](../../kotlin/docs/day08.md), [Python](../../python/docs/day08.md),
[Elixir](../../elixir/docs/day08.md), [Elm](../../elm/docs/day08.md),
[Ruby](../../ruby/docs/day08.md)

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
- A length of 0 gives an empty password (only Go's best variant answers `NoAnswer` there).

## The Rattle solution

The string is never built. After n steps it is `L + n(n+1)/2` letters long (L the seed length), so
the k-th letter of block N is a copy of position `2N - k`. A position beyond the seed is mapped
back to its source, with an integer binary search over N for the block, until it lands in the
seed; the source is about the square root of the position, so a handful of hops suffices even from
10^14. O(length · log position) in total.

The dialect checks the window once, before any letter is read: it must end by position 2^60 (so
the block arithmetic cannot overflow), and for a one-letter seed by position 2.

Tests check the mapping against a direct simulation of the first 600 letters for three seeds and
against the example's string after eleven steps.

Best variant: best = reference, no `best.rt`. Times: [`docs/benchmarks.md`](../../docs/benchmarks.md).

## Proved correct (both parts' letters)

The letter at a position is plain Rattle with contracts, in [`day08/src/grow.rt`](../day08/src/grow.rt)
(`letter_at`); parsing and the window checks stay in the Rust dialect, which asks it for each letter.

- **The spec grows the string literally** ([`specs/Lib.antt`](../day08/specs/Lib.antt)): `grow n seed`
  is the string after n steps, and step N appends, reversed, the N letters that start at the N-th.
  It is **checked against the puzzle's example**: the seed `abcde` after eleven steps evaluates to
  the string the puzzle shows (`example-abcde`, proved by computation).
- **The contract**: every letter that `letter_at` returns is the letter at that position of every
  grown string long enough to have it. It returns `None` only outside what it handles (an empty
  seed or one over 2^32 letters, a position outside 1..=2^60, a one-letter seed past position 2),
  which the dialect turns into `Unsupported`; it is `#[total]`.
- **The proof**: loop invariants in [`proofs/Invariants.antt`](../day08/proofs/Invariants.antt) (the
  outer loop: the tracked position holds the same letter as the asked one in every long-enough
  string; the binary search: the step lies in `lo..=hi`) and lemmas in
  [`proofs/Grow.antt`](../day08/proofs/Grow.antt): a later string starts with an earlier one, the
  length is the seed plus 1 + 2 + … + n, the letters of a block are a reversed copy, and one jump
  keeps the invariant. Two goals are answered by hand; the default tactic does the rest, including
  the binary search and every overflow check.
- **Checked against itself**: copying the block without reversing it, or a binary search that
  overshoots (`hi = mid - 1`), makes the build fail.

Not covered: parsing and the window checks in the dialect.

## Rattle notes

- The dialect side needs only `u64` arithmetic, `str::find`, byte slicing and a `match` on a tuple
  of `Option`s with a guard.
- The proved build (`scripts/check.sh`, compiler `3237c14`, `o3 = True`) gives a verdict and proves
  `letter_at`'s contract; its tests pass under `rattle_test` and both answers match
  `data/answers.txt`.
