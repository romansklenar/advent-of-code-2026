package day09

import (
	"math/bits"
	"math/rand/v2"
	"slices"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 9

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
	// With the best variant (its contract differs only on an empty input in part one).
	partOneAll = partOne.With("best", PartOneBest)
	partTwoAll = partTwo.With("best", PartTwoBest)
)

func TestExample(t *testing.T) {
	partOneAll.Expect(t, aoc.Example(day, 0), 290521)
	partOneAll.Expect(t, aoc.Example(day, 2), 50104)
	partOneAll.Expect(t, aoc.Example(day, 3), 1853455)
	partTwoAll.Expect(t, aoc.Example(day, 0), 662985)
	partTwoAll.Expect(t, aoc.Example(day, 2), 50104)
	partTwoAll.Expect(t, aoc.Example(day, 3), 2663193)
}

func TestEmptyBoards(t *testing.T) {
	// 4 × 4 without hints: only the corners follow locally; F 5·1, 7 7·3001, L 11·4, J 13·3004.
	partOneAll.Expect(t, "....\n....\n....\n....\n", 5+7*3001+11*4+13*3004)
	// 2 × 2: one loop, F 7 / L J.
	partTwoAll.Expect(t, "..\n..\n", 5+7*1001+11*2+13*1002)
	// 4 × 4 has several loops through all cells: ambiguous, no answer.
	partTwoAll.ExpectErr(t, "....\n....\n....\n....\n", aoc.ErrNoAnswer)
	// 3 × 3 has an odd number of cells: no loop at all.
	partTwoAll.ExpectErr(t, "...\n...\n...\n", aoc.ErrNoAnswer)
	// Only obstructions: nothing to print in part one, no loop in part two.
	partOneAll.Expect(t, "##\n##\n", 0)
	partTwoAll.ExpectErr(t, "##\n##\n", aoc.ErrNoAnswer)
	// No board at all: nothing to print (an empty sum) and no loop.
	for _, input := range []string{"", "\n\n", " \r\n"} {
		partOne.Expect(t, input, 0)
		partTwoAll.ExpectErr(t, input, aoc.ErrNoAnswer)
		// The best variant keeps the contract from before 2026-12-19: no board, no answer.
		aoctest.One("best", PartOneBest).ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

// Two rooms, each with one cell too many of one chessboard colour, have no loop, and it takes the
// search forever to see that. It must give up soon, however far apart the rooms are.
func TestHopelessSearchIsUnsupported(t *testing.T) {
	for _, distance := range []int{2, 10_000} {
		row := "......." + strings.Repeat("#", distance) + ".......\n"
		partTwoAll.ExpectErr(t, strings.Repeat(row, 7), aoc.ErrUnsupported)
	}
}

func TestTwoSeparateLoopsAreNotOne(t *testing.T) {
	input := "F7#F7\nLJ#LJ\n"
	partOneAll.Expect(t, input, 5+7*1001+11*2+13*1002+5*3001+7*4001+11*3002+13*4002)
	partTwoAll.ExpectErr(t, input, aoc.ErrNoAnswer)
}

func TestContradictionsHaveNoAnswer(t *testing.T) {
	for _, input := range []string{
		"-..\n...\n",      // points off the board
		"F#.\n...\n",      // points at an obstruction
		"F|.\n...\n",      // neighbour does not point back
		"...\n.#.\n.J.\n", // J's north is an obstruction
	} {
		partOneAll.ExpectErr(t, input, aoc.ErrNoAnswer)
		partTwoAll.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestToleratesCRLFAndWhitespace(t *testing.T) {
	input := "\r\n" + strings.ReplaceAll(aoc.Example(day, 0), "\n", "\r\n") + "\r\n\r\n"
	partOneAll.Expect(t, input, 290521)
	partTwoAll.Expect(t, input, 662985)
}

func TestRejectsMalformed(t *testing.T) {
	for _, input := range []string{"...\n..\n", "F7\n\nLJ\n", ".. .\n....\n", "..x\n...\n", "F-7\n|S|\nL-J\n"} {
		partOneAll.ExpectErr(t, input, aoc.ErrInput)
		partTwoAll.ExpectErr(t, input, aoc.ErrInput)
	}
}

// randomLoopBoard draws a board that has at least one loop through every trace: a random tree on
// a coarse grid, walked around on the doubled grid (each coarse cell becomes a 2 × 2 block, each
// tree edge merges two neighbouring blocks' small loops into one). Cells outside the tree are
// obstructions; a fraction hide of the traces is replaced by '.'. It returns the board and the
// same board with nothing hidden.
func randomLoopBoard(rng *rand.Rand, hide float64) (board, full string) {
	ch, cw := 1+rng.IntN(4), 1+rng.IntN(4)
	in := make([]bool, ch*cw)
	start := rng.IntN(ch * cw)
	in[start] = true
	type edge struct{ a, b int }
	var tree []edge
	frontier := []int{start}
	for len(frontier) > 0 {
		k := rng.IntN(len(frontier))
		cur := frontier[k]
		frontier = append(frontier[:k], frontier[k+1:]...)
		r, c := cur/cw, cur%cw
		for _, n := range [][2]int{{r - 1, c}, {r + 1, c}, {r, c - 1}, {r, c + 1}} {
			if n[0] < 0 || n[0] >= ch || n[1] < 0 || n[1] >= cw || rng.Float64() < 0.2 {
				continue
			}
			if j := n[0]*cw + n[1]; !in[j] {
				in[j] = true
				tree = append(tree, edge{cur, j})
				frontier = append(frontier, j)
			}
		}
	}
	h, w := 2*ch, 2*cw
	dirs := make([]uint8, h*w)
	link := func(r1, c1, r2, c2 int, on bool) { // set or clear the connection of two fine cells
		d1, d2 := uint8(east), uint8(west)
		if r1 != r2 {
			d1, d2 = south, north
		}
		if on {
			dirs[r1*w+c1] |= d1
			dirs[r2*w+c2] |= d2
		} else {
			dirs[r1*w+c1] &^= d1
			dirs[r2*w+c2] &^= d2
		}
	}
	for k, ok := range in {
		if ok {
			r, c := 2*(k/cw), 2*(k%cw)
			link(r, c, r, c+1, true)
			link(r+1, c, r+1, c+1, true)
			link(r, c, r+1, c, true)
			link(r, c+1, r+1, c+1, true)
		}
	}
	for _, e := range tree {
		a, b := min(e.a, e.b), max(e.a, e.b)
		r, c := 2*(a/cw), 2*(a%cw)
		if b == a+1 && b%cw != 0 { // b to the right: open the facing sides, join top and bottom rows
			link(r, c+1, r+1, c+1, false)
			link(r, c+2, r+1, c+2, false)
			link(r, c+1, r, c+2, true)
			link(r+1, c+1, r+1, c+2, true)
		} else { // b below
			link(r+1, c, r+1, c+1, false)
			link(r+2, c, r+2, c+1, false)
			link(r+1, c, r+2, c, true)
			link(r+1, c+1, r+2, c+1, true)
		}
	}
	var sb, fb strings.Builder
	for i, d := range dirs {
		tile := byte('#')
		for s, sd := range shapeDirs {
			if sd == d {
				tile = shapeChars[s]
			}
		}
		fb.WriteByte(tile)
		if tile != '#' && rng.Float64() < hide {
			tile = '.'
		}
		sb.WriteByte(tile)
		if i%w == w-1 {
			sb.WriteByte('\n')
			fb.WriteByte('\n')
		}
	}
	return sb.String(), fb.String()
}

func TestRandomLoopBoardsAreLoops(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 90))
	for range 50 {
		input, _ := randomLoopBoard(rng, 0) // nothing hidden: the board is its own unique answer
		want, err := PartOneNaive(input)
		if err != nil {
			t.Fatalf("PartOneNaive(%q): %v", input, err)
		}
		partTwoAll.Expect(t, input, want)
	}
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 9))
	searched, bestSearched, answered := 0, 0, 0
	for range 400 {
		input, full := randomLoopBoard(rng, []float64{0.3, 0.6, 0.8, 0.95}[rng.IntN(4)])
		partOneAll.Agree(t, input)
		partTwoAll.Agree(t, input)
		// An independent check: a unique loop must be the one the board was drawn from.
		if got, err := PartTwo(input); err == nil {
			answered++
			if want, _ := PartOneNaive(full); got != want {
				t.Errorf("PartTwo(%q) = %d, the drawn loop costs %d", input, got, want)
			}
		}
		// Count the boards where propagation alone leaves unknown edges, so we know the random
		// set exercises the depth-first search.
		if b, ok, _ := parseEdges(input, true); ok && b.propagate() && b.choose() >= 0 {
			searched++
		}
		// The same for the best variant's masks: propagation leaves a cell with several shapes.
		if b, err := bestParse(input); err == nil {
			if s := newBestSolver(b, true); s.run() && slices.ContainsFunc(s.masks, func(m uint8) bool {
				return bits.OnesCount8(m) > 1
			}) {
				bestSearched++
			}
		}
	}
	if searched < 20 || bestSearched < 20 || answered < 20 {
		t.Errorf("weak random set: %d (best: %d) boards needed a search, %d had an answer",
			searched, bestSearched, answered)
	}
	t.Logf("%d of 400 boards needed a search (best: %d), %d had a unique loop", searched, bestSearched, answered)
	// Random tiles, mostly contradictory: every version must fail the same way.
	for range 300 {
		h, w := 1+rng.IntN(5), 1+rng.IntN(5)
		var sb strings.Builder
		for r := range h {
			for range w {
				sb.WriteByte("....##|-F7LJ"[rng.IntN(12)])
			}
			if r < h-1 {
				sb.WriteByte('\n')
			}
		}
		partOneAll.Agree(t, sb.String())
		partTwoAll.Agree(t, sb.String())
	}
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
	aoctest.AnswerNamed(t, day, 1, "best", PartOneBest)
	aoctest.AnswerNamed(t, day, 2, "best", PartTwoBest)
}

func BenchmarkPartOne(b *testing.B) { partOneAll.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwoAll.Bench(b, aoc.BenchInput(day, 0)) }
