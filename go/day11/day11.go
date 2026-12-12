// Package day11 solves Day 11: Sprawling Warehouse. The input is a program for a one-register
// machine (add a constant, or subtract the register from a constant, each optionally guarded by
// a comparison): run it on 2026 (part one), then count every integer it maps to 2026 (part two).
// Notes and measurements: docs/day11.md.
package day11

import (
	"cmp"
	"math"
	"slices"
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// item is the number the puzzle starts from (part one) and looks for (part two).
const item = 2026

// PartOne runs the program on 2026.
func PartOne(input string) (int, error) {
	prog, err := parse(input)
	if err != nil {
		return 0, err
	}
	return prog.run(item)
}

// PartTwo counts the integers the program maps to 2026: it follows how many inputs reach each
// acc value, as a short list of spans with a count each.
func PartTwo(input string) (int, error) {
	prog, err := parse(input)
	if err != nil {
		return 0, err
	}
	return prog.countPreimages(item)
}

// PartTwoNaive tries every integer x with |x| <= 2026 + the sum of all |X| (no other x can reach
// 2026, see bound). It is the reference for small inputs; on larger ones it refuses to run.
func PartTwoNaive(input string) (int, error) {
	prog, err := parse(input)
	if err != nil {
		return 0, err
	}
	b, err := prog.bound(item)
	if err != nil {
		return 0, err
	}
	if b > naiveLimit {
		return 0, errTooLarge
	}
	count := 0
	for x := -b; x <= b; x++ {
		if got, err := prog.run(x); err != nil {
			return 0, err
		} else if got == item {
			count++
		}
	}
	return count, nil
}

// naiveLimit caps the brute force at 2 × 10^7 runs of the program.
const naiveLimit = 10_000_000

// errTooLarge: the brute force refuses windows above naiveLimit.
var errTooLarge = aoc.Unsupportedf("input too large for the brute force")

// instruction: acc = acc + x (flip false) or acc = x - acc (flip true), run only when acc < y
// (cond '<'), acc > y (cond '>') or always (cond 0).
type instruction struct {
	flip bool
	x    int
	cond byte
	y    int
}

type program []instruction

// parse reads one instruction per line: "acc = acc + X" or "acc = X - acc", optionally followed by
// "if acc < Y" or "if acc > Y". Blank lines are skipped; an empty program is the identity.
func parse(input string) (program, error) {
	var prog program
	for line := range strings.Lines(strings.TrimSpace(input)) {
		f := strings.Fields(line)
		if len(f) == 0 {
			continue
		}
		if len(f) != 5 && len(f) != 9 || f[0] != "acc" || f[1] != "=" {
			return nil, aoc.Inputf("not an instruction: %q", line)
		}
		var in instruction
		var number string
		switch {
		case f[2] == "acc" && f[3] == "+":
			number = f[4]
		case f[3] == "-" && f[4] == "acc":
			in.flip, number = true, f[2]
		default:
			return nil, aoc.Inputf("not an instruction: %q", line)
		}
		var err error
		if in.x, err = parseNumber(number); err != nil {
			return nil, err
		}
		if len(f) == 9 {
			if f[5] != "if" || f[6] != "acc" || f[7] != "<" && f[7] != ">" {
				return nil, aoc.Inputf("not a condition: %q", line)
			}
			in.cond = f[7][0]
			if in.y, err = parseNumber(f[8]); err != nil {
				return nil, err
			}
		}
		prog = append(prog, in)
	}
	return prog, nil
}

// parseNumber reads an int. MinInt and MaxInt stand for the infinities, so they and their
// neighbours are refused: a guard's y-1 or y+1 must stay finite.
func parseNumber(s string) (int, error) {
	n, err := strconv.Atoi(s)
	if err != nil || n <= math.MinInt+1 || n >= math.MaxInt-1 {
		return 0, aoc.Inputf("not a number in range: %q", s)
	}
	return n, nil
}

// run executes the program on acc, failing if a value leaves the int range.
func (p program) run(acc int) (int, error) {
	for _, in := range p {
		if in.cond == '<' && acc >= in.y || in.cond == '>' && acc <= in.y {
			continue
		}
		var ok bool
		if in.flip {
			acc, ok = aoc.Sub(in.x, acc)
		} else {
			acc, ok = aoc.Add(acc, in.x)
		}
		if !ok {
			return 0, aoc.ErrOverflow
		}
	}
	return acc, nil
}

// bound: every instruction changes |acc| by at most |X|, so |f(x)| >= |x| - sum|X|, and only
// inputs with |x| <= |target| + sum|X| can reach target.
func (p program) bound(target int) (int, error) {
	b := abs(target)
	for _, in := range p {
		var ok bool
		if b, ok = aoc.Add(b, abs(in.x)); !ok {
			return 0, aoc.ErrOverflow
		}
	}
	return b, nil
}

// span says that every acc value in [lo, hi] is reached by exactly count inputs (so far into the
// program). lo = MinInt and hi = MaxInt stand for -inf and +inf.
type span struct{ lo, hi, count int }

const (
	minusInf = math.MinInt
	plusInf  = math.MaxInt
)

// countPreimages follows how many inputs reach each acc value. It starts with every integer
// reached once, a single span; then each instruction moves the spans it runs on (shift or
// reflection) and lays them over the ones it skips, adding the counts where they overlap. Each
// instruction adds at most a few span boundaries, so the list stays short. At the end the count
// of the span holding target is the answer.
func (p program) countPreimages(target int) (int, error) {
	spans := []span{{minusInf, plusInf, 1}}
	var moved, stayed []span
	for _, in := range p {
		moved, stayed = moved[:0], stayed[:0]
		for _, s := range spans {
			run, skip := s.cut(in)
			if !run.empty() {
				r, err := run.apply(in)
				if err != nil {
					return 0, err
				}
				moved = append(moved, r)
			}
			if !skip.empty() {
				stayed = append(stayed, skip)
			}
		}
		var err error
		if spans, err = overlay(spans[:0], stayed, moved); err != nil {
			return 0, err
		}
	}
	for _, s := range spans {
		if s.lo <= target && target <= s.hi {
			return s.count, nil
		}
	}
	return 0, nil
}

// cut splits s at the instruction's guard into the part where it runs and the part where it is
// skipped. Either part may be empty.
func (s span) cut(in instruction) (run, skip span) {
	run, skip = s, s
	switch in.cond {
	case '<': // runs below y
		run.hi = min(s.hi, in.y-1)
		skip.lo = max(s.lo, in.y)
	case '>': // runs above y
		run.lo = max(s.lo, in.y+1)
		skip.hi = min(s.hi, in.y)
	default: // runs everywhere
		skip.count = 0
	}
	return run, skip
}

// empty: the span holds no values, or no inputs reach them.
func (s span) empty() bool { return s.lo > s.hi || s.count == 0 }

// apply runs the instruction on every value of the span: a shift moves it, a reflection
// x - acc mirrors it (and swaps the infinities).
func (s span) apply(in instruction) (span, error) {
	if in.flip {
		lo, err := reflect(in.x, s.hi)
		if err != nil {
			return s, err
		}
		hi, err := reflect(in.x, s.lo)
		return span{lo, hi, s.count}, err
	}
	lo, err := shift(s.lo, in.x)
	if err != nil {
		return s, err
	}
	hi, err := shift(s.hi, in.x)
	return span{lo, hi, s.count}, err
}

// shift is v + x for a finite v; the infinities stay. A finite result must not reach the sentinels.
func shift(v, x int) (int, error) {
	if v == minusInf || v == plusInf {
		return v, nil
	}
	r, ok := aoc.Add(v, x)
	if !ok || r == minusInf || r == plusInf {
		return 0, aoc.ErrOverflow
	}
	return r, nil
}

// reflect is x - v for a finite v; -inf and +inf swap.
func reflect(x, v int) (int, error) {
	switch v {
	case minusInf:
		return plusInf, nil
	case plusInf:
		return minusInf, nil
	}
	r, ok := aoc.Sub(x, v)
	if !ok || r == minusInf || r == plusInf {
		return 0, aoc.ErrOverflow
	}
	return r, nil
}

// overlay adds two lists of disjoint spans pointwise and appends the result, in order and with
// equal neighbours merged, to dst. A sweep over the span ends: +count where a span starts,
// -count just after it ends.
func overlay(dst, a, b []span) ([]span, error) {
	type event struct{ at, delta int }
	events := make([]event, 0, 2*(len(a)+len(b)))
	for _, list := range [2][]span{a, b} {
		for _, s := range list {
			events = append(events, event{s.lo, s.count})
			if s.hi != plusInf {
				events = append(events, event{s.hi + 1, -s.count})
			}
		}
	}
	slices.SortFunc(events, func(x, y event) int { return cmp.Compare(x.at, y.at) })
	count := 0
	for i := 0; i < len(events); {
		at := events[i].at
		for ; i < len(events) && events[i].at == at; i++ {
			var ok bool
			if count, ok = aoc.Add(count, events[i].delta); !ok {
				return nil, aoc.ErrOverflow
			}
		}
		end := plusInf
		if i < len(events) {
			end = events[i].at - 1
		}
		if count == 0 {
			continue
		}
		if n := len(dst); n > 0 && dst[n-1].count == count && dst[n-1].hi+1 == at {
			dst[n-1].hi = end
		} else {
			dst = append(dst, span{at, end, count})
		}
	}
	return dst, nil
}

func abs(a int) int {
	if a < 0 {
		return -a
	}
	return a
}
