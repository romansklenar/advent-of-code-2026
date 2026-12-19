package day10

import (
	"errors"
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 10

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	// The naive part two refuses the real input (more than naiveStates states) and abstains there.
	// The best variant has the same input contract as the reference, so every check runs it too.
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo).With("best", PartTwoBest)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), 28*36*48)
	partTwo.Expect(t, aoc.Example(day, 0), 21*16*34)
}

func TestExampleRegions(t *testing.T) {
	regions := strings.Split(strings.TrimSpace(aoc.Example(day, 0)), "\n\n")
	for i, want := range [][2]int{{28, 21}, {36, 16}, {48, 34}} {
		partOne.Expect(t, regions[i], want[0])
		partTwo.Expect(t, regions[i], want[1])
	}
}

func TestOneRobot(t *testing.T) {
	input := "######\n#@..S#\n######"
	partOne.Expect(t, input, 3)
	partTwo.Expect(t, input, 3)
}

func TestIdenticalCompartmentsMoveAsOne(t *testing.T) {
	input := "#########\n#@.S#@.S#\n#########"
	partOne.Expect(t, input, 4)
	partTwo.Expect(t, input, 2)
}

func TestNearestOfSeveralShelters(t *testing.T) {
	input := "########\n#S..@.S#\n####.###\n####S###\n########"
	partOne.Expect(t, input, 2)
	partTwo.Expect(t, input, 2)
}

func TestBroadcastCanNeverLineUp(t *testing.T) {
	// The left robot needs a move right, the right robot a move left: one is always off.
	input := "#######\n#@S#S@#\n#######"
	partOne.Expect(t, input, 2)
	partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
}

func TestRegionWithoutRobotsNeedsNoMoves(t *testing.T) {
	input := "#####\n#..S#\n#####\n\n#####\n#@.S#\n#####"
	partOne.Expect(t, input, 0)
	partTwo.Expect(t, input, 0)
}

func TestNoAnswer(t *testing.T) {
	for _, input := range []string{
		"", "\n\n",
		"#####\n#@..#\n#####",             // no shelter at all
		"#########\n#@..#..S#\n#########", // the shelter is in another compartment
	} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwo.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestMalformed(t *testing.T) {
	partOne.ExpectErr(t, "#####\n#@.x#\n#####", aoc.ErrInput) // unknown tile
	partTwo.ExpectErr(t, "#####\n#@.x#\n#####", aoc.ErrInput)
}

func TestSharedCompartmentIsUnsupported(t *testing.T) {
	input := "######\n#@.@S#\n######" // two robots in one compartment: outside the model
	partOne.ExpectErr(t, input, aoc.ErrUnsupported)
	partTwo.ExpectErr(t, input, aoc.ErrUnsupported)
}

func TestToleratesCRLFAndSurroundingWhitespace(t *testing.T) {
	example := aoc.Example(day, 0)
	input := "\n\n" + strings.ReplaceAll(example, "\n", "\r\n") + "\r\n\r\n"
	partOne.Expect(t, input, 28*36*48)
	partTwo.Expect(t, input, 21*16*34)
}

func TestNoWallBorderIsTheGridEdge(t *testing.T) {
	partOne.Expect(t, "@.S", 2)
	partTwo.Expect(t, "@.S", 2)
}

func TestProductOverflow(t *testing.T) {
	region := "#####\n#@.S#\n#####" // 2 moves in both parts
	input := strings.Repeat(region+"\n\n", 63)
	partOne.ExpectErr(t, input, aoc.ErrOverflow)
	partTwo.ExpectErr(t, input, aoc.ErrOverflow)
}

// naiveMustAnswer fails when the naive part two refuses input: Agree would then compare nothing.
func naiveMustAnswer(t *testing.T, input string) {
	t.Helper()
	if _, err := PartTwoNaive(input); errors.Is(err, aoc.ErrUnsupported) {
		t.Fatalf("the naive part two refuses a test input: %v", err)
	}
}

// randomRegion puts robots compartments side by side. Each is a random maze on a grid of rw × rh
// rooms (a spanning tree plus a few extra openings, so it may have cycles) with one robot and
// usually one or two shelters; sometimes a compartment repeats the previous one.
func randomRegion(rng *rand.Rand, robots, rw, rh int) string {
	w, h := 2*rw-1, 2*rh-1
	rows := make([][]byte, h+2)
	for y := range rows {
		rows[y] = []byte{'#'}
	}
	var prev [][]byte
	for range robots {
		comp := prev
		if comp == nil || rng.IntN(4) > 0 {
			comp = randomCompartment(rng, rw, rh)
		}
		prev = comp
		for y := range rows {
			if y == 0 || y == h+1 {
				rows[y] = append(rows[y], strings.Repeat("#", w+1)...)
			} else {
				rows[y] = append(append(rows[y], comp[y-1]...), '#')
			}
		}
	}
	lines := make([]string, len(rows))
	for i, r := range rows {
		lines[i] = string(r)
	}
	return strings.Join(lines, "\n")
}

func randomCompartment(rng *rand.Rand, rw, rh int) [][]byte {
	w, h := 2*rw-1, 2*rh-1
	g := make([][]byte, h)
	for y := range g {
		g[y] = []byte(strings.Repeat("#", w))
	}
	visited := make([]bool, rw*rh)
	var carve func(x, y int)
	carve = func(x, y int) {
		visited[y*rw+x] = true
		g[2*y][2*x] = '.'
		for _, d := range rng.Perm(4) {
			nx, ny := x+[]int{0, 0, -1, 1}[d], y+[]int{-1, 1, 0, 0}[d]
			if nx >= 0 && ny >= 0 && nx < rw && ny < rh && !visited[ny*rw+nx] {
				g[y+ny][x+nx] = '.'
				carve(nx, ny)
			}
		}
	}
	carve(rng.IntN(rw), rng.IntN(rh))
	for range rng.IntN(3) { // extra openings make cycles
		x, y := rng.IntN(w), rng.IntN(h)
		if (x+y)%2 == 1 {
			g[y][x] = '.'
		}
	}
	var open [][2]int
	for y := range g {
		for x := range g[y] {
			if g[y][x] == '.' {
				open = append(open, [2]int{x, y})
			}
		}
	}
	rng.Shuffle(len(open), func(i, j int) { open[i], open[j] = open[j], open[i] })
	g[open[0][1]][open[0][0]] = '@'
	shelters := 1 + rng.IntN(2)
	if rng.IntN(10) == 0 {
		shelters = 0
	}
	for _, p := range open[1:min(len(open), 1+shelters)] {
		g[p[1]][p[0]] = 'S'
	}
	return g
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 10))
	for range 300 {
		regions := make([]string, 1+rng.IntN(3))
		for i := range regions {
			regions[i] = randomRegion(rng, 1+rng.IntN(4), 1+rng.IntN(3), 1+rng.IntN(3))
		}
		input := strings.Join(regions, "\n\n")
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
		naiveMustAnswer(t, input)
	}
}

// Nine robots in compartments of 7+ cells: wide states and searches that must exhaust the map
// (in the best variant, states wider than bestDenseBits keep their costs in the map, not the
// array).
func TestOptimisedMatchesNaiveOnManyRobots(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 11))
	for range 60 { // most never line up: the search must exhaust the map
		input := randomRegion(rng, 9, 2, 2)
		partTwo.Agree(t, input)
		naiveMustAnswer(t, input)
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
	aoctest.AnswerNamed(t, day, 2, "best", PartTwoBest)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 0)) }
