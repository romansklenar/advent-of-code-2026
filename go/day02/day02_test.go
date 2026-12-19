package day02

import (
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 2

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 16)
	partTwo.Expect(t, aoc.Example(day, 2), 32)
}

func TestMoreExamplesPartOne(t *testing.T) {
	for input, want := range map[string]int{"roygbv": 11, "vbgyor": 30, "vvvvvv": 35} {
		partOne.Expect(t, input, want)
	}
}

func TestMoreExamplesPartTwo(t *testing.T) {
	for input, want := range map[string]int{
		"rybryb":             32,
		"vrvbvg":             33,
		"groovyyoyo":         55,
		"roygbvroygbvroygbv": 103,
	} {
		partTwo.Expect(t, input, want)
	}
}

func TestEmptyProgramTravelsZero(t *testing.T) {
	for _, input := range []string{"", "\n", " \r\n"} {
		partOne.Expect(t, input, 0)
		partTwo.Expect(t, input, 0)
	}
}

func TestSingleInstruction(t *testing.T) {
	// From red: r is a full lap (6), o the next waypoint (1), v the last before red (5).
	for input, want := range map[string]int{"r": 6, "o": 1, "v": 5} {
		partOne.Expect(t, input, want)
		partTwo.Expect(t, input, want)
	}
}

func TestSkipsASCIIWhitespaceAnywhere(t *testing.T) {
	partOne.Expect(t, "  obbvb\r\n", 16)
	partOne.Expect(t, "ob b\tv\fb", 16)
	partTwo.Expect(t, "\nrybryb\r\n", 32)
	partTwo.Expect(t, "ryb\r\nryb", 32)
}

func TestRejectsOtherCharacters(t *testing.T) {
	// A vertical tab and a no-break space are not skipped (ASCII whitespace only, as elsewhere).
	for _, input := range []string{"roxgb", "ROY", "ro\vyg", "ro\u00a0gb", "rö"} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 2))
	for range 300 {
		// A random subset of the colours, so that some are missing entirely.
		palette := ""
		for _, c := range colours {
			if rng.IntN(3) > 0 {
				palette += string(c)
			}
		}
		if palette == "" {
			palette = "r"
		}
		var b strings.Builder
		for range 1 + rng.IntN(200) {
			b.WriteByte(palette[rng.IntN(len(palette))])
		}
		partOne.Agree(t, b.String())
		partTwo.Agree(t, b.String())
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 2)) }
