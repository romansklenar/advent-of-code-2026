# Our Ruby solutions compared with community solutions

On 2026-12-12 we compared our Ruby port with eight public Ruby repositories for AoC 2026 found on
GitHub. We only read their code, from downloaded tarballs, and never ran it: it is untrusted code,
and it would have run on our private inputs. Statements about their speed are estimates from
complexity and allocation patterns, not measurements.

| Repository | Days | Tests |
|---|---|---|
| xathien/adventofcode-2026 | 1–12 | none |
| raul-glezz/AoC-2026 | 1–12 | none |
| francktrouillez/advent_of_code_2026 | 1–11 | example check in `solve.rb` |
| kamaradclimber/aoc2026 | 1–11 (days 10–11 part one only) | none |
| jeantessier/advent-of-code-2026 | 1–9 (days 7–8 part two unsolved) | none |
| jarhill0/aoc-2026 | 1–9 | none |
| tigerxy/aoc-2026-in-ruby | 1–8 | minitest, puzzle examples |
| ukdave/advent-of-code-2026 | 1–6 | RSpec, examples plus helper specs |

## Summary

- **No external solution had a better algorithm on any day.** Several had the same key idea
  independently:
  - day 2: tigerxy's closed form;
  - day 3: the "canonical side" of a square (five repositories);
  - day 7: the linear system (tigerxy, raul-glezz);
  - day 9: path ends plus the premature-loop cut (raul-glezz).
- **Ideas only we had:**
  - day 4: checking a period one residue class at a time, stopping at the first conflict;
  - day 11: joining the two half-lines without sorting, O(m) instead of O(m log m);
  - day 12: an exact summary over every port. The short day 12 solutions assume one centred
    opening per side; that holds for the real input but not for the puzzle's own example.
- **Correctness and tests: ours are clearly ahead.** Problems found in external solutions:
  - day 2: an infinite loop on an unknown letter;
  - day 5: multi-digit `[A]` / `[A->B]` handled wrongly in five repositories;
  - day 7: truncated half coordinates; a lost coefficient for `A is between B and B`;
  - hard-coded inputs, anchors or buttons, and inputs reformatted by hand.

  Only three repositories have tests at all. None has randomised cross-checks or independent
  oracles.
- **Speed:** by complexity and allocations, ours is the fastest Ruby on every day, often by orders
  of magnitude. The reasons are Integer states instead of Array keys, byte reads and pruning.

## Where we were worse, and what we changed

The comparison was also critical of our code. The user's decision of 2026-12-12 was that
readability mostly outweighs speed: keep a `*_fast` twin only for a substantial gain.

1. **Length.** Naive + optimised + fast made our files 2–3× longer than needed. We dropped
   twins with small gains (days 1, 10 and 12, 1.04–1.5× or microseconds) and day 8's run tracing,
   which saved ~0.5 µs on a 16-letter window. We now trace letter by letter, which is exact with
   `Integer.sqrt`, as in raul-glezz.
2. **Robustness gaps:**
   - Day 6 did not deduplicate wires: a wire listed twice would break every degree test. Every
     `Set`-based external solution is immune to this.
   - Day 7 parsed loosely: `A is between B` became A = B. tigerxy and raul-glezz use anchored
     patterns that raise. Day 7 also had a recursion limit (~3,500-link reversed chain). tigerxy
     avoids it with a fixed pivot order.
   - Day 10 assumes one robot per room, which raul-glezz solves generally with a Hungarian
     assignment.
3. **Readability ideas adopted or considered:**
   - day 1: `max_by(3)` / `min_by(3)` (tigerxy, kamaradclimber);
   - day 2: "rearrange, then reuse part one" as a test oracle (ukdave);
   - day 3: the two-line uniqueness proof (raul-glezz);
   - day 5: one reachability search for both parts (raul-glezz);
   - day 6: orientations as `Complex` rotations (tigerxy);
   - day 11: a condition as two intervals and one clip helper (raul-glezz).

The per-day results of these changes, with before/after measurements, are in the respective
`dayNN.md` files.

## Not adopted

- `eval` of the input lines (xathien day 11: the instructions happen to be valid Ruby).
- Day 10 triple pattern tables (raul-glezz): pairs already leave few expansions, and in Ruby the
  bigger tables cost more than they save.
- Day 12 side-to-side or centre-door tables: they are shorter, but exact only for the real input.
