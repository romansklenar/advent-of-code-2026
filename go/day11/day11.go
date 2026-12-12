// Package day11 solves Day 11: Sprawling Warehouse. The input is a program for a one-register
// machine (add a constant, or subtract the register from a constant, each optionally guarded by
// a comparison): run it on 2026 (part one), then count every integer it maps to 2026 (part two).
// Notes and measurements: docs/day11.md.
package day11

import (
	"math"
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
// acc value, as a short unsorted list of the places where that count changes.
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

// runs reports whether the instruction's guard lets it run on acc.
func (in instruction) runs(acc int) bool {
	return in.cond == 0 || in.cond == '<' && acc < in.y || in.cond == '>' && acc > in.y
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

// parseNumber reads an int. The two values at each end of the int range are refused, so that a
// guard's y+1 and every |X| (bound) fit.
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
		if !in.runs(acc) {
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

// delta says that, from acc value at upwards, count more inputs reach each value (count < 0:
// fewer). The number of inputs reaching v is the sum of the counts of all deltas at <= v.
type delta struct{ at, count int }

// countPreimages follows how many inputs reach each acc value, as an unsorted list of deltas. Only
// inputs with |x| <= bound can reach target, so it starts with each of them reached once: +1 at
// -bound, -1 just after +bound. Each instruction moves the deltas on the side of its guard where
// it runs (a shift, or a mirror image) and leaves the others; a guard cuts the count at its
// boundary, which takes one delta on each side (so the list grows by at most two per guard and
// needs no sorting or merging). At the end the count at target is the answer.
// (Idea seen in community solutions, see community.md.)
func (p program) countPreimages(target int) (int, error) {
	b, err := p.bound(target)
	if err != nil {
		return 0, err
	}
	end, ok := aoc.Add(b, 1)
	if !ok {
		return 0, aoc.ErrOverflow
	}
	deltas := []delta{{-b, 1}, {end, -1}}
	for _, in := range p {
		// cut is the first value above the guard's boundary; below counts the inputs that reach
		// cut-1, the count the boundary cuts off.
		cut, below := in.y, 0
		if in.cond == '>' {
			cut++ // the parser keeps y+1 finite
		}
		for i, d := range deltas {
			if d.at < cut {
				if below, ok = aoc.Add(below, d.count); !ok {
					return 0, aoc.ErrOverflow
				}
			}
			if in.runs(d.at) {
				if deltas[i], err = d.move(in); err != nil {
					return 0, err
				}
			}
		}
		if in.cond == 0 || below == 0 {
			continue
		}
		// The count drops by below at cut on the lower side and rises by below at cut on the
		// upper side; the delta on the side where the instruction runs moves with it.
		// below is a count of inputs, 0 <= below <= 2*bound+1, so -below cannot overflow.
		lower, upper := delta{cut, -below}, delta{cut, below}
		if in.cond == '<' {
			lower, err = lower.move(in)
		} else {
			upper, err = upper.move(in)
		}
		if err != nil {
			return 0, err
		}
		deltas = append(deltas, lower, upper)
	}
	count := 0
	for _, d := range deltas {
		if d.at <= target {
			if count, ok = aoc.Add(count, d.count); !ok {
				return 0, aoc.ErrOverflow
			}
		}
	}
	return count, nil
}

// move applies the instruction to a delta: a shift moves it by x; the mirror image acc -> x - acc
// turns a step at at (between at-1 and at) into the opposite step between x-at and x-at+1.
func (d delta) move(in instruction) (delta, error) {
	if !in.flip {
		at, ok := aoc.Add(d.at, in.x)
		if !ok {
			return d, aoc.ErrOverflow
		}
		return delta{at, d.count}, nil
	}
	at, ok := aoc.Sub(in.x, d.at)
	if ok {
		at, ok = aoc.Add(at, 1)
	}
	if !ok {
		return d, aoc.ErrOverflow
	}
	return delta{at, -d.count}, nil
}

func abs(a int) int {
	if a < 0 {
		return -a
	}
	return a
}
