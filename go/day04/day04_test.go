package day04

import (
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 4

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 16)
	partTwo.Expect(t, aoc.Example(day, 2), 16)
}

func TestExampleBarcodesOneByOne(t *testing.T) {
	for input, want := range map[string]int{
		"rgbrgbrgbr": 3, "?rv": 2, "o??v???y": 5, "??bg?v??": 4, "??b?????": 1, "???": 1,
	} {
		partOne.Expect(t, input, want)
		partTwo.Expect(t, input, want) // a single line is the same barcode in both parts
	}
}

func TestUnknownMustNotRepresentItsClass(t *testing.T) {
	// The "?rg" trap: with p = 1, comparing each class with its first position (a ?) accepts
	// ?rg, and comparing only with the neighbour one period back accepts r?g; in both r and g
	// conflict.
	for input, want := range map[string]int{"?rg": 2, "r?g": 3, "r?r?g": 3, "?r?r": 1} {
		partOne.Expect(t, input, want)
		partTwo.Expect(t, input, want)
	}
}

func TestPartsDifferOnSplitLines(t *testing.T) {
	// "rg" and "rg" are period 2 each (sum 4); joined "rgrg" is still period 2.
	input := "rg\nrg\n"
	partOne.Expect(t, input, 4)
	partTwo.Expect(t, input, 2)
	// "r" + "g" alone are period 1 each, joined "rg" needs 2; "rgr" + "?" stays 2.
	partOne.Expect(t, "r\ng\n", 2)
	partTwo.Expect(t, "rgr\n?\n", 2)
}

func TestToleratesWhitespaceAndCRLF(t *testing.T) {
	input := "  rgbrgbrgbr\r\n\r\n?rv\r\n  "
	partOne.Expect(t, input, 5)
	partTwo.Expect(t, input, 13) // r g b r g b r g b r ? r v: the v breaks every shorter period
}

func TestEmptyInput(t *testing.T) {
	// No barcode: part one is an empty sum, part two has nothing to print.
	for _, input := range []string{"", "\n", " \r\n\n"} {
		partOne.Expect(t, input, 0)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestRejectsOtherCharacters(t *testing.T) {
	for _, input := range []string{"rgx\n", "RGB\n", "r.g\n", "rg\n!\n", "r g\n"} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 4))
	const alphabet = "roygbv"
	for range 300 {
		// Mostly ?, a few colours from a small palette, so that short periods often fit.
		palette := alphabet[:1+rng.IntN(len(alphabet))]
		unknown := rng.IntN(10)
		lines := make([]string, 1+rng.IntN(20))
		for l := range lines {
			var b strings.Builder
			for range 1 + rng.IntN(12) {
				if rng.IntN(10) < unknown {
					b.WriteByte('?')
				} else {
					b.WriteByte(palette[rng.IntN(len(palette))])
				}
			}
			lines[l] = b.String()
		}
		input := strings.Join(lines, "\n")
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 2)) }
