# Our Go solutions compared with community solutions

On 2026-12-12 we compared our Go port with seven public Go repositories for AoC 2026 found on
GitHub. We only read their code, pinned to one commit each, and never ran it: it is untrusted
code, and it would have run on our private inputs. Their timings are their own README claims
(other machines, sometimes parallel), not our measurements. Our side was compared as it stood
after `/code-review` and `/simplify`.

| Repository (pinned) | ★ | Days | Tests | Dependencies |
|---|---|---|---|---|
| [erik-adelbert/aoc](https://github.com/erik-adelbert/aoc/tree/481375174e3c6361efc2e833cadd01c86878fef6/2026) | 45 | 1–12 | every day, benchmarks, brute-force/random checks on days 3, 10, 11, 12 | stdlib; README claims 2.5 ms for all 12 days |
| [shraddhaag/aoc](https://github.com/shraddhaag/aoc/tree/5f59287029be72fc6a351b832270bed7dba44459/2026) | 59 | 1–11 | none | own library, gods, cgo LP solver on day 7 |
| [dbut2/advent-of-code](https://github.com/dbut2/advent-of-code/tree/f61814ced2112843e2841d1f127376498c4ca746/2026) | 17 | 1–9, 10 part one | examples checked by its harness, which also auto-submits | own generic `std` package |
| [pemoreau/advent-of-code](https://github.com/pemoreau/advent-of-code/tree/0501241470d7a15ac8e273b1f36b41b60fede162/go/2026) | 21 | 8 days | examples, benchmarks | own `utils`, x/exp |
| [alexchao26/advent-of-code-go](https://github.com/alexchao26/advent-of-code-go/tree/256c7629c742f68bd7089f3560ed7755d1cd24fb/2026) | 204 | 1–6 | examples | own utils |
| [lucianoq/adventofcode](https://github.com/lucianoq/adventofcode/tree/9437555d9acde08b41eba4bac2d91385d68e4c79/2026) | 64 | 1–6 | none | stdlib |
| [ayoubzulfiqar/advent-of-code](https://github.com/ayoubzulfiqar/advent-of-code/tree/d781541517603c0b15bd79faf34b6b418a151816/2026/Golang) | 7 | 1–11 | none | stdlib (`math/big`) |

About 150 other hits of `gh search repos … --language go` had only days 1–3 or stubs. Day 12 has a
single community source (erik).

## Summary

- **Robustness and tests: we are clearly ahead.** No community solution validates its input or
  returns errors. On unexpected input they panic (index out of range, empty heap, missing
  target), hang (endless re-queueing on days 7 and 9, an unknown letter on day 2), return a
  sentinel (0, −1, `MaxInt` multiplied into a product) or silently map unknown bytes to a valid
  value (`\r` as a colour). Many rely on properties of their own input: IDs below 1000 (day 1),
  single-digit operands or exactly three presses (day 5), unit scale (day 6), float truncation
  or hard-coded names (day 7), tree-shaped mazes (day 10), acyclic routes (day 12). Only erik has
  strong tests; nobody compares a naive and an optimised version on seeded random inputs.
- **Where others are better, and what we could borrow:**

  | Day | Idea | Source | Expected effect |
  |---|---|---|---|
  | 11 | unsorted boundary deltas instead of our sorted span overlay | erik | simpler *and* faster (README: 23 µs vs our ≈ 450 µs) — **adopted**: 440 → 51 µs, 319 → 259 lines |
  | 3 | per-cell prefix-count table instead of binary search; both parts in one pass | erik | faster; it is the "next step" our `day03.md` already names — **adopted**: part two 0.73 → 0.40–0.49 ms, part one +7 % (it builds the table) |
  | 5 | one BFS labelled by depth gives both parts | erik | less code — **rejected**: wrong in general (part one has no display limit, so its values can pass through numbers part two's search never visits); the correct shared form was 20 % slower or 3.4× slower, see `day05.md` |
  | 7 | target columns last, forward elimination, back-substitute only the targets | erik | less code, same exactness if done with our fractions |
  | 6 | part one: the last light dequeued by a BFS from the border is the centre | dbut2, shraddhaag | a few lines instead of our layout (but no grid verification) |
  | 2 | part two as a closed form | lucianoq, erik, ayoub | shorter, same speed |
  | 1 | dense array histogram instead of a map | erik, ayoub | faster, only with an ID bound |
  | 12 | cache the routes between doors across levels | erik | ≈ 35× faster, valid only for acyclic routes: needs a check plus our Dijkstra as fallback |
  | 10 | shortest-common-supersequence heuristic | erik | faster A*, valid only for tree mazes: needs a check |

- **Where we are better:** deterministic tie rules (day 1), exact arithmetic with contradiction
  detection (day 7; only ayoub is also exact), termination and uniqueness checks (day 9),
  generality (day 10 handles cycles and several shelters; day 12 is correct with cyclic routes
  and checks its own side-door assumption), and checked overflow everywhere.
- **Are we over-engineered? Partly.** Our files are 1.5–3× the size of erik's and 5–10× those of
  lucianoq or dbut2. Most of the extra lines are validation (legitimate under our error policy)
  and the naive twins. The twins pay off clearly on days 3, 4 (part two), 7 (the naive version
  is also the overflow fallback), 10 and 11 (oracles for random tests that nothing else can
  replace). They pay least on days 1, 2, 4 (part one) and 8, where the gain is microseconds;
  on day 9 the oracle could be a much smaller sweep. This matches the Ruby port's decision
  (`../../ruby/docs/community.md`): keep twins where the gain is substantial.
- **Idioms we do not use:**
  - shared generic helper packages (`Set[T]`, `Grid[T]`, `Astar[T]`): we deliberately keep each
    day self-contained apart from `internal/aoc`;
  - parallelism (`sync.WaitGroup.Go`, atomics; erik on days 3, 10, 12): we stay
    single-threaded, which keeps the language comparison fair but leaves a few × unused;
  - closures as data (lucianoq: day 5 buttons, day 6 symmetries): very readable;
  - `container/heap`: we measured it on day 12 and kept the hand-written heap (10.5 vs
    18–21 ms; `container/heap` boxes every push).
  Nobody uses `image.Point`; our `strings.Lines`/`FieldsSeq`, `slices`, `maps`, `cmp` and
  `for range n` are at least as modern as theirs.

## Per day, in short

1. **Day 1.** erik: `[1000]uint32` histogram and a fixed-width parser (IDs < 1000, LF only).
   Others sort with map lookups and break ties in map order. Ours is the only one with a tie rule
   and validation.
2. **Day 2.** Part two has a closed form in three repositories; ours now uses one too (derived
   and proved in `day02.md`; same speed, 12 lines fewer). Unknown letters: an endless loop (alexchao26), red (dbut2, ayoub), a panic
   (shraddhaag); ours rejects them.
3. **Day 3.** erik is the strongest: canonical edges, a prefix table and work-stealing
   goroutines. Ours visits the fewest pairs single-threaded; it now uses a prefix-count table too.
4. **Day 4.** Ours and erik's check the period class by class; others use our naive scratch
   array. alexchao26 part one is exponential (a regexp per prefix).
5. **Day 5.** erik's depth-labelled BFS does both parts but reads single-digit operands only;
   three repositories press *exactly* three times, which only works when some button is a no-op.
6. **Day 6.** Part one via the border BFS is a few lines everywhere else; nobody verifies the
   grid. erik's part two is a general affine map by Cramer's rule but panics on collinear anchors
   and does not check exactness; ours is a checked similarity.
7. **Day 7.** Forward propagation (dbut2, pemoreau) finds one target and not the other, as our
   doc's rejected attempt says. erik uses float64 with truncation; shraddhaag an LP solver over
   cgo whose number helper ignores non-numeric characters (so, most likely, minus signs too). Only ours and ayoub's are exact.
8. **Day 8.** erik maps a whole window back at once (the run mapping of our Rust and Ruby ports);
   ours maps letter by letter, which for a 16-letter password costs nothing measurable.
9. **Day 9.** Part one is equivalent everywhere; dbut2's 30-line sweep is the simplest correct
   one. erik matches our optimised design in two thirds of the code but re-queues undecided cells
   forever; ours always terminates and checks uniqueness.
10. **Day 10.** Ours is the most general (cycles, several shelters, no wall border) and the only
    validated one; erik is faster through an unchecked tree-only heuristic and parallel regions.
11. **Day 11.** erik counts forwards like us but with unsorted deltas over a finite window:
    strictly simpler and faster than our former sorted overlay (now adopted). Others go backwards (like our Rust and
    Ruby ports).
12. **Day 12.** erik uses the same four-door summary plus cached BFS routes, assuming acyclic
    routes and no side doors; ours checks the side-door assumption and stays correct with cycles,
    at ≈ 35× the time.

## What we did with it

Following the same rule as everywhere in this port (readability first, measured gains only),
each candidate was implemented from its description (not by copying code) and kept only if it
was simpler and not slower, or clearly faster:

- **Adopted:** day 11's unsorted deltas (8× faster, 60 lines fewer; an extreme overflow case
  now returns `aoc.ErrOverflow` instead of an answer), day 2's closed form (same speed, shorter),
  day 3's prefix table (part two 1.5–1.8× faster).
- **Rejected:** day 5's shared BFS (incorrect in general; correct variants slower).
- **Not attempted:** the guarded speed levers of days 12 (route caching) and 10 (supersequence
  heuristic). Both need a structural check plus our current algorithm as the fallback, which
  adds code; with day 12 at 10 ms and day 10 at 8 ms they stay a possible follow-up.
