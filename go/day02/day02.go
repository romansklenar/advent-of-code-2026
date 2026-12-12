// Package day02 solves Day 2: Fulminating Farmland. Waypoints repeat in six colours (roygbv) and
// a program of colours sends a robot to the next waypoint of each colour in turn: the distance it
// travels (part one), and the longest distance after reordering the program greedily (part two).
// Notes and measurements: docs/day02.md.
package day02

import (
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

const colours = "roygbv"

// PartOne is the distance the program takes the robot, starting at a red waypoint.
// Allocation-free: it reads the trimmed string byte by byte through the colourOf table.
func PartOne(input string) (int, error) {
	program := strings.TrimSpace(input)
	if program == "" {
		return 0, aoc.ErrNoAnswer
	}
	total, at := 0, 0
	for i := range len(program) {
		c := colourOf[program[i]]
		if c < 0 {
			return 0, notAColour(program, i)
		}
		total += step[at][c]
		at = int(c)
	}
	return total, nil
}

// PartTwo is the distance after the greedy reordering. With the colour counts known, the robot
// first uses up every instruction of its own colour (distance 6 each, it stays put), then jumps to
// the farthest colour still left and uses that one up: at most six jumps after one counting pass.
func PartTwo(input string) (int, error) {
	counts, err := tally(input)
	if err != nil {
		return 0, err
	}
	total, at := 0, 0
	for {
		total += 6 * counts[at]
		counts[at] = 0
		next := farthest(at, &counts)
		if next < 0 {
			return total, nil
		}
		total += step[at][next]
		counts[next]--
		at = next
	}
}

// PartOneNaive is the first straightforward version: walk the waypoint ribbon one waypoint at a
// time until the colour matches.
func PartOneNaive(input string) (int, error) {
	program, err := parse(input)
	if err != nil {
		return 0, err
	}
	total, at := 0, 0
	for _, c := range program {
		for {
			at++
			total++
			if at%6 == int(c) {
				break
			}
		}
	}
	return total, nil
}

// PartTwoNaive simulates the reordered program instruction by instruction: at every step pick,
// among the colours still available, the one farthest away.
func PartTwoNaive(input string) (int, error) {
	counts, err := tally(input)
	if err != nil {
		return 0, err
	}
	total, at := 0, 0
	for {
		best, bestDist := -1, 0
		for c := range 6 {
			if counts[c] > 0 && step[at][c] > bestDist {
				best, bestDist = c, step[at][c]
			}
		}
		if best < 0 {
			return total, nil
		}
		total += bestDist
		counts[best]--
		at = best
	}
}

// step[a][b] is the distance from a waypoint of colour a to the next one of colour b: 1–6.
var step = func() (t [6][6]int) {
	for a := range 6 {
		for b := range 6 {
			t[a][b] = (b-a+5)%6 + 1
		}
	}
	return t
}()

// colourOf maps a byte to its colour index 0–5, or -1 for anything else.
var colourOf = func() (t [256]int8) {
	for i := range t {
		t[i] = -1
	}
	for c := range len(colours) {
		t[colours[c]] = int8(c)
	}
	return t
}()

func notAColour(program string, i int) error {
	return aoc.Inputf("not a colour at %d: %q", i, program[i])
}

// farthest is the available colour farthest from at, other than at itself (whose count is 0
// when this is called), or -1 when the program is used up. From at, the colour one before it
// is 5 away, two before 4, and so on.
func farthest(at int, counts *[6]int) int {
	for back := 1; back < 6; back++ {
		c := (at - back + 6) % 6
		if counts[c] > 0 {
			return c
		}
	}
	return -1
}

// parse (for PartOneNaive) turns the trimmed program into colour indices 0–5; any byte other
// than roygbv is malformed, an empty program has no answer.
func parse(input string) ([]byte, error) {
	program := []byte(strings.TrimSpace(input))
	if len(program) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	for i, ch := range program {
		c := strings.IndexByte(colours, ch)
		if c < 0 {
			return nil, notAColour(string(program), i)
		}
		program[i] = byte(c)
	}
	return program, nil
}

// tally counts the instructions of each colour (both part-two versions). It reads the trimmed
// string through the colourOf table, so it allocates nothing; an empty program has no answer.
func tally(input string) ([6]int, error) {
	var counts [6]int
	program := strings.TrimSpace(input)
	if program == "" {
		return counts, aoc.ErrNoAnswer
	}
	for i := range len(program) {
		c := colourOf[program[i]]
		if c < 0 {
			return counts, notAColour(program, i)
		}
		counts[c]++
	}
	return counts, nil
}
