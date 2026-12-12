package day11

import (
	"errors"
	"fmt"
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 11

var (
	// Part one is a plain simulation: one version, nothing to compare it with.
	partOne = aoctest.One("simulation", PartOne)
	// The brute force refuses the real input (errTooLarge) and abstains there.
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 3545)
	partTwo.Expect(t, aoc.Example(day, 0), 40)
}

func TestEmptyProgramIsTheIdentity(t *testing.T) {
	for _, input := range []string{"", "\n\n", "  \r\n"} {
		partOne.Expect(t, input, 2026)
		partTwo.Expect(t, input, 1)
	}
}

func TestFoldGivesTwoPreimages(t *testing.T) {
	input := "acc = 0 - acc if acc < 0" // |x|: 2026 and -2026
	partOne.Expect(t, input, 2026)
	partTwo.Expect(t, input, 2)
}

func TestOverlapOnAHalfLine(t *testing.T) {
	input := "acc = acc + 3000 if acc < 0" // -974 and 2026 itself
	partOne.Expect(t, input, 2026)
	partTwo.Expect(t, input, 2)
}

func TestNoPreimageIsAValidAnswer(t *testing.T) {
	input := "acc = acc + 1 if acc > 2025" // 2025 stays, 2026 moves on
	partOne.Expect(t, input, 2027)
	partTwo.Expect(t, input, 0)
}

func TestConditionBoundariesAreStrict(t *testing.T) {
	input := "acc = acc + 1 if acc < 2026\nacc = acc + -1 if acc > 2026" // 2025 → 2026, 2027 → 2026
	partOne.Expect(t, input, 2026)
	partTwo.Expect(t, input, 3)
}

func TestToleratesCRLFAndBlankLines(t *testing.T) {
	input := "\r\n" + strings.ReplaceAll(aoc.Example(day, 0), "\n", "\r\n\r\n")
	partOne.Expect(t, input, 3545)
	partTwo.Expect(t, input, 40)
}

func TestMalformed(t *testing.T) {
	for _, input := range []string{
		"acc = acc - 5",
		"acc = acc + x",
		"acc = acc - acc",
		"acc = acc + 5 if acc = 3",
		"acc = acc + 5 if acc <",
		"acc = acc + 5 when acc < 3",
		"bcc = acc + 5",
		"acc = acc + 99999999999999999999",
		"acc = acc + -9223372036854775808",            // MinInt stands for -infinity
		"acc = acc + 1 if acc < -9223372036854775807", // y-1 would be -infinity
	} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestOverflow(t *testing.T) {
	input := "acc = acc + 9223372036854775000\nacc = acc + 9223372036854775000"
	partOne.ExpectErr(t, input, aoc.ErrOverflow)
	// Inputs are unbounded integers: the one preimage, 2026 - 2X, lies outside int, but it exists.
	// The brute force's window overflows.
	aoctest.One("optimised", PartTwo).Expect(t, input, 1)
	aoctest.One("naive", PartTwoNaive).ExpectErr(t, input, aoc.ErrOverflow)
}

// randomProgram has 1–10 instructions with constants and thresholds around ±2026, so that guards
// and folds actually cut through the values that reach 2026.
func randomProgram(rng *rand.Rand) string {
	lines := make([]string, 1+rng.IntN(10))
	for i := range lines {
		x := rng.IntN(6001) - 3000
		if rng.IntN(2) == 0 {
			lines[i] = fmt.Sprintf("acc = acc + %d", x)
		} else {
			lines[i] = fmt.Sprintf("acc = %d - acc", x+2*rng.IntN(2026))
		}
		switch rng.IntN(3) {
		case 0:
			lines[i] += fmt.Sprintf(" if acc < %d", rng.IntN(8001)-4000)
		case 1:
			lines[i] += fmt.Sprintf(" if acc > %d", rng.IntN(8001)-4000)
		}
	}
	return strings.Join(lines, "\n")
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 11))
	nonzero := 0
	for range 300 {
		input := randomProgram(rng)
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
		if _, err := PartTwoNaive(input); errors.Is(err, aoc.ErrUnsupported) {
			t.Fatalf("the brute force refuses %q, so the check compares nothing", input)
		}
		if n, _ := PartTwo(input); n > 0 {
			nonzero++
		}
	}
	if nonzero < 100 {
		t.Errorf("only %d of 300 random programs reach 2026: the check is too weak", nonzero)
	}
}

// countPreimages must match a brute-force tally for every target in a window, not just 2026:
// small constants put the guard boundaries right among the counted values.
func TestPreimageCountsMatchATallyForEveryTarget(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 111))
	for range 300 {
		prog := make(program, 1+rng.IntN(8))
		for i := range prog {
			prog[i] = instruction{flip: rng.IntN(2) == 0, x: rng.IntN(41) - 20}
			if c := rng.IntN(3); c > 0 {
				prog[i].cond, prog[i].y = "<>"[c-1], rng.IntN(41)-20
			}
		}
		const window = 30
		b, _ := prog.bound(window)
		tally := map[int]int{}
		for x := -b; x <= b; x++ {
			v, _ := prog.run(x)
			tally[v]++
		}
		for target := -window; target <= window; target++ {
			if got, err := prog.countPreimages(target); err != nil || got != tally[target] {
				t.Fatalf("%v: %d preimages of %d, tally %d (%v)", prog, got, target, tally[target], err)
			}
		}
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
