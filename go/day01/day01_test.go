package day01

import (
	"math/rand/v2"
	"strconv"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 1

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 186276)
	partTwo.Expect(t, aoc.Example(day, 0), 193050)
}

func TestTiesGoToTheSmallerID(t *testing.T) {
	// 7 and 9 both occur twice, 3 and 5 once, 1 three times.
	input := "9\n7\n9\n7\n5\n3\n1\n1\n1\n"
	partOne.Expect(t, input, 1*7*9)
	partTwo.Expect(t, input, 3*5*7)
}

func TestNeedsThreeDistinctIDs(t *testing.T) {
	for _, input := range []string{"5\n5\n6\n", "", "\n\n"} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestToleratesBlankLinesAndCRLF(t *testing.T) {
	input := "4\r\n\r\n4\r\n2\r\n3\r\n"
	partOne.Expect(t, input, 24)
	partTwo.Expect(t, input, 24)
}

func TestRejectsWords(t *testing.T) {
	for _, input := range []string{"1\n2\nx\n3\n", "1\n2\n3.5\n3\n"} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestNegativeIDs(t *testing.T) {
	input := "-3\n-2\n-2\n-1\n-1\n-1\n"
	partOne.Expect(t, input, -6)
	partTwo.Expect(t, input, -6)
}

func TestProductOverflow(t *testing.T) {
	input := "3037000500\n3037000501\n3037000502\n"
	partOne.ExpectErr(t, input, aoc.ErrOverflow)
	partTwo.ExpectErr(t, input, aoc.ErrOverflow)
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 1))
	for range 300 {
		ids := make([]string, 3+rng.IntN(300))
		spread := 3 + rng.IntN(1000)
		for i := range ids {
			ids[i] = strconv.Itoa(rng.IntN(spread) - spread/4)
		}
		input := strings.Join(ids, "\n")
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
