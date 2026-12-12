package day03

import (
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 3

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

// grid joins rows into a map, so that the test maps read as pictures.
func grid(rows ...string) string { return strings.Join(rows, "\n") + "\n" }

func full(n int) string {
	rows := make([]string, n)
	for i := range rows {
		rows[i] = strings.Repeat("#", n)
	}
	return grid(rows...)
}

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 5)
}

func TestSmallExamplesPartOne(t *testing.T) {
	for _, tc := range []struct {
		input string
		want  int
	}{
		{grid("#...#", ".....", ".....", ".....", "#...#"), 1},
		{grid(".....", ".....", ".##..", ".##..", "....."), 1},
		{grid("#.###", ".##.#", "##.##", ".#.#.", ".##.#"), 1},
		{grid("#..#", ".##.", ".##.", "#..#"), 2},
		{grid(".##..", ".##.#", ".....", "#.##.", "..##."), 2},
		{full(5), 30},
	} {
		partOne.Expect(t, tc.input, tc.want)
	}
}

func TestSmallExamplesPartTwo(t *testing.T) {
	for _, tc := range []struct {
		input string
		want  int
	}{
		{grid("#...#", ".....", ".....", ".....", "#...#"), 1},
		{grid(".#...", "....#", ".....", "#....", "...#."), 1},
		{grid("..#..", ".....", "#...#", ".....", "..#.."), 1},
		{grid("#..#..#", ".......", ".......", "#..#..#", ".......", ".......", "#..#..#"), 6},
		{grid("#.###", ".##.#", "##.##", ".#.#.", ".##.#"), 5},
		{full(7), 196},
	} {
		partTwo.Expect(t, tc.input, tc.want)
	}
}

func TestEmptyInputHasNoAnswer(t *testing.T) {
	for _, input := range []string{"", "\n", " \r\n"} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestTreelessOrTinyMaps(t *testing.T) {
	for _, input := range []string{".....\n.....\n", "#\n", "##\n"} {
		partOne.Expect(t, input, 0)
		partTwo.Expect(t, input, 0)
	}
}

func TestRectangularMapAndCRLF(t *testing.T) {
	// 2×3 all trees: two unit squares, no rotated ones fit.
	input := "###\r\n###\r\n"
	partOne.Expect(t, input, 2)
	partTwo.Expect(t, input, 2)
}

func TestRejectsMalformedMaps(t *testing.T) {
	for _, input := range []string{"#.#\n##\n", "#.x\n...\n", "#.#\n#O#\n"} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestPartTwoCountsAtLeastPartOne(t *testing.T) {
	// Not a version check: the two parts must relate, every axis-aligned square is also a square.
	rng := rand.New(rand.NewPCG(2026, 30))
	for range 50 {
		input := randomForest(rng)
		one, _ := PartOne(input)
		two, _ := PartTwo(input)
		if two < one {
			t.Fatalf("part two %d < part one %d on %q", two, one, input)
		}
	}
}

func randomForest(rng *rand.Rand) string {
	h, w := 1+rng.IntN(14), 1+rng.IntN(14)
	density := 1 + rng.IntN(9) // in tenths
	rows := make([]string, h)
	for r := range rows {
		var b strings.Builder
		for range w {
			if rng.IntN(10) < density {
				b.WriteByte('#')
			} else {
				b.WriteByte('.')
			}
		}
		rows[r] = b.String()
	}
	return grid(rows...)
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 3))
	for range 300 {
		input := randomForest(rng)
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
