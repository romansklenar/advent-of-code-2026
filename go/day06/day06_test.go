package day06

import (
	"fmt"
	"math/rand/v2"
	"strconv"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 6

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

// placing runs both versions of part two with other anchors and another target, as the example
// does.
func placing(anchors [3]anchor, target int) aoctest.Versions[string] {
	return aoctest.NaiveAndOptimised(
		func(input string) (string, error) { return locate(input, embedNaive, anchors, target) },
		func(input string) (string, error) { return locate(input, embed, anchors, target) },
	)
}

var exampleAnchors = [3]anchor{{1, 11, 20}, {2, 10, 22}, {3, 12, 20}}

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 6)
	placing(exampleAnchors, 7).Expect(t, aoc.Example(day, 0), "12,22")
	// The example has no light 2026.
	partTwo.ExpectErr(t, aoc.Example(day, 0), aoc.ErrNoAnswer)
}

// The example grid, with columns x and rows y:  4 9 2 / 1 6 5 / 3 8 7.
func TestExampleAnchorsPlaceEveryLight(t *testing.T) {
	want := map[int]string{
		4: "10,20", 9: "10,21", 2: "10,22",
		1: "11,20", 6: "11,21", 5: "11,22",
		3: "12,20", 8: "12,21", 7: "12,22",
	}
	for id, xy := range want {
		placing(exampleAnchors, id).Expect(t, aoc.Example(day, 0), xy)
	}
}

func TestTurnedAndFlippedGrids(t *testing.T) {
	// In grid coordinates (column, row) light 1 is (0,1), 2 is (2,0), 3 is (0,2) and 7 is (2,2).
	for _, c := range []struct {
		anchors [3]anchor
		want    string
	}{
		{[3]anchor{{1, 0, 0}, {2, 2, -1}, {3, 0, 1}}, "2,1"},   // shifted only
		{[3]anchor{{1, 0, 0}, {2, -2, -1}, {3, 0, 1}}, "-2,1"}, // mirrored
		{[3]anchor{{1, 0, 0}, {2, 1, 2}, {3, -1, 0}}, "-1,2"},  // a quarter turn
		{[3]anchor{{1, 5, 5}, {2, 3, 6}, {3, 5, 4}}, "3,4"},    // a half turn
		{[3]anchor{{1, 0, 0}, {2, -1, 2}, {3, 1, 0}}, "1,2"},   // turned and mirrored
	} {
		placing(c.anchors, 7).Expect(t, aoc.Example(day, 0), c.want)
	}
}

func TestAnchorsThatFitNoGrid(t *testing.T) {
	example := aoc.Example(day, 0)
	for _, anchors := range [][3]anchor{
		{{1, 0, 0}, {2, 2, -1}, {3, 0, 2}}, // light 3 too far away
		{{1, 0, 0}, {2, 0, 0}, {3, 0, 0}},  // all on one point
		{{1, 0, 0}, {2, 4, -2}, {3, 0, 2}}, // lights two units apart: a scaled grid
		{{1, 0, 0}, {42, 1, 0}, {3, 0, 1}}, // no light 42
		{{1, 0, 0}, {1, 1, 0}, {3, 0, 1}},  // the same light twice
	} {
		placing(anchors, 7).ExpectErr(t, example, aoc.ErrNoAnswer)
	}
}

func TestCollinearAnchors(t *testing.T) {
	// 4, 1, 3 are the first column; light 6 is next to it, so its side is ambiguous, but light 1
	// itself is on the line.
	anchors := [3]anchor{{4, 0, 0}, {1, 0, 1}, {3, 0, 2}}
	placing(anchors, 6).ExpectErr(t, aoc.Example(day, 0), aoc.ErrNoAnswer)
	placing(anchors, 1).Expect(t, aoc.Example(day, 0), "0,1")
}

func TestEvenGridHasNoMiddle(t *testing.T) {
	partOne.ExpectErr(t, "1-2,3\n4-2,3\n", aoc.ErrNoAnswer) // 2×2
	partOne.ExpectErr(t, grid(4, nil), aoc.ErrNoAnswer)
}

func TestToleratesWiresBothWaysAndCRLF(t *testing.T) {
	input := "\r\n7-8\r\n8-7\r\n6-9,8\r\n1-4,6,4\r\n5-7,6,2\r\n9-2,4\r\n3-1\r\n8-3\r\n\r\n"
	partOne.Expect(t, input, 6)
	placing(exampleAnchors, 7).Expect(t, input, "12,22")
}

func TestEmptyInput(t *testing.T) {
	for _, input := range []string{"", "\n \n"} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestRejectsWiringThatIsNoGrid(t *testing.T) {
	for _, input := range []string{
		"1-2",                            // two lights
		"1-2\n2-3\n3-4\n4-1\n1-3",        // a square with a diagonal
		"1-2\n2-3\n3-1\n4-5,6\n7-8\n9-8", // nine lights, wrong number of wires
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-1",          // 3 and 8 swapped
		"1-2,3\n2-4\n3-4\n5-6,7\n6-8\n7-8\n1-5\n2-6\n3-7\n4-8", // 8 lights
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-x",          // not an ID
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-",           // empty list
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3,8",        // wired to itself
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8:3",          // no dash
		"7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8--3",         // negative
	} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
		partTwo.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestRejectsRightCountsWrongShape(t *testing.T) {
	// Grid 1..9 row by row, but the wire 8-9 replaced by 1-9.
	input := "1-2,4\n2-3,5\n3-6\n4-5,7\n5-6,8\n6-9\n7-8\n1-9"
	partOne.ExpectErr(t, input, aoc.ErrInput)
}

func TestOptimisedMatchesNaiveOnRandomGrids(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 6))
	for range 100 {
		n := 2 + rng.IntN(12)
		input := grid(n, rng)
		partOne.Agree(t, input)
		anchors := [3]anchor{
			{1, rng.IntN(100), rng.IntN(100)},
			{2, rng.IntN(100), rng.IntN(100)},
			{3, rng.IntN(100), rng.IntN(100)},
		}
		for target := 1; target <= n*n; target += 1 + rng.IntN(5) {
			placing(anchors, target).Agree(t, input)
		}
	}
}

func TestRandomGridsHaveTheirMiddle(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 66))
	for n := 3; n <= 11; n += 2 {
		labels := rng.Perm(n * n)
		input := gridWith(n, labels, rng)
		partOne.Expect(t, input, labels[n/2*n+n/2]+1)
		// Pin three lights of the grid to their own (column, row) turned a quarter and shifted.
		var anchors [3]anchor
		for i, pos := range []int{0, n - 1, n * n / 3} {
			anchors[i] = anchor{labels[pos] + 1, -(pos / n) + 5, pos%n - 7}
		}
		for pos, label := range labels {
			want := fmt.Sprintf("%d,%d", -(pos/n)+5, pos%n-7)
			placing(anchors, label+1).Expect(t, input, want)
		}
	}
}

// grid writes an n×n grid of lights 1..n², shuffled by rng when it is not nil.
func grid(n int, rng *rand.Rand) string {
	labels := make([]int, n*n)
	for i := range labels {
		labels[i] = i
	}
	if rng != nil {
		rng.Shuffle(len(labels), func(i, j int) { labels[i], labels[j] = labels[j], labels[i] })
	}
	return gridWith(n, labels, rng)
}

// gridWith lists each wire once, from a random end and in random line order.
func gridWith(n int, labels []int, rng *rand.Rand) string {
	var lines []string
	for pos := range n * n {
		id := strconv.Itoa(labels[pos] + 1)
		var nbs []string
		if pos%n+1 < n {
			nbs = append(nbs, strconv.Itoa(labels[pos+1]+1))
		}
		if pos+n < n*n {
			nbs = append(nbs, strconv.Itoa(labels[pos+n]+1))
		}
		for _, nb := range nbs {
			if rng != nil && rng.IntN(2) == 0 {
				lines = append(lines, nb+"-"+id)
			} else {
				lines = append(lines, id+"-"+nb)
			}
		}
	}
	if rng != nil {
		rng.Shuffle(len(lines), func(i, j int) { lines[i], lines[j] = lines[j], lines[i] })
	}
	return strings.Join(lines, "\n")
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
