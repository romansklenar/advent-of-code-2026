package day09

import (
	"math/bits"
	"slices"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The best variant: the port's fastest solution, the optimised code from before the shared
// reference (docs/day09.md, "Best variant"). Cell masks of candidate shapes on a padded grid with
// a LIFO work queue and table-driven pruning instead of the reference's edge states; for part two
// the chains of forced connections are joined incrementally (each chain end knows the other end
// and the chain's length), so only the newly joined ends can close a short loop, with a guess on
// a copy where propagation stalls. It reuses the naive versions' board, with, opposite and
// printTime, and keeps the contract of that time: no board at all has no answer in part one too
// (aoc.ErrNoAnswer).

// PartOneBest sums the print times of the traces whose shape follows from the local rules.
func PartOneBest(input string) (int, error) { return bestSolve(input, false) }

// PartTwoBest sums the print times of the single closed loop through every trace.
func PartTwoBest(input string) (int, error) { return bestSolve(input, true) }

// bestParse reads the rows with the contract from before the shared one: as rows, except that
// an empty board has no answer.
func bestParse(input string) (*board, error) {
	var lines []string
	for line := range strings.Lines(strings.TrimSpace(input)) {
		lines = append(lines, strings.TrimSpace(line))
	}
	if len(lines) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	b := &board{h: len(lines), w: len(lines[0])}
	b.masks = make([]uint8, b.h*b.w)
	for r, line := range lines {
		if len(line) != b.w {
			return nil, aoc.Inputf("row %d has %d tiles, want %d", r+1, len(line), b.w)
		}
		for c := range len(line) {
			i := r*b.w + c
			switch ch := line[c]; ch {
			case '#': // a wall: mask 0
			case '.':
				b.masks[i] = allShapes
				b.traces++
			default:
				s := strings.IndexByte(string(shapeChars[:]), ch)
				if s < 0 {
					return nil, aoc.Inputf("unknown tile %q", ch)
				}
				b.masks[i] = 1 << s
				b.traces++
			}
		}
	}
	return b, nil
}

// bestSolver is a work queue instead of sweeps, and for part two the loop rule kept up to
// date incrementally. Every connection that becomes forced joins two chains; the two outer ends of
// every chain know each other (end) and the chain's length (size, valid at the ends). Joining is
// O(1), and only the new pair of ends can now close a short loop.
type bestSolver struct {
	b      *board
	w      int      // row length of the padded grid: the board plus a frame of walls
	off    [4]int32 // index offsets of the neighbours N, E, S, W
	masks  []uint8  // padded; 0 for walls and the frame
	conn   []uint8  // directions already joined into chains (loop rule only)
	end    []int32  // for a chain end: the other end; a lone cell is its own end
	size   []int32  // for a chain end: the number of cells on the chain
	queue  []int32
	queued []bool
	loop   bool
}

// newBestSolver copies the board into a grid with a frame of walls, so that every cell has four
// neighbours at fixed offsets and a wall needs no test: its mask 0 points nowhere.
func newBestSolver(b *board, loop bool) *bestSolver {
	w := b.w + 2
	n := (b.h + 2) * w
	s := &bestSolver{b: b, w: w, off: [4]int32{int32(-w), 1, int32(w), -1},
		masks: make([]uint8, n), queue: make([]int32, 0, n), queued: make([]bool, n), loop: loop}
	for r := range b.h {
		copy(s.masks[(r+1)*w+1:], b.masks[r*b.w:(r+1)*b.w])
	}
	if loop {
		s.conn = make([]uint8, n)
		s.end = make([]int32, n)
		s.size = make([]int32, n)
		for i := range s.end {
			s.end[i], s.size[i] = int32(i), 1
		}
	}
	for i, m := range s.masks {
		if m != 0 {
			s.push(int32(i))
		}
	}
	return s
}

func (s *bestSolver) push(i int32) {
	if !s.queued[i] {
		s.queue = append(s.queue, i)
		s.queued[i] = true
	}
}

// set stores a smaller mask for cell i and queues it and its neighbours that are traces.
func (s *bestSolver) set(i int32, m uint8) {
	s.masks[i] = m
	s.push(i)
	for _, o := range s.off {
		if s.masks[i+o] != 0 {
			s.push(i + o)
		}
	}
}

// bestAllow[d][n] is board.prune's rule as a table: the shapes a cell may keep when its neighbour
// in direction d has the mask n. bestMustGo[m] is the set of directions that every shape in m has.
var bestAllow, bestMustGo = bestTables()

// bestTables builds both tables from shapeDirs. It computes its own copy of with: package
// variables are initialised before any init function runs, and best.go's would also run before
// day09.go's (files go in name order), so the with that day09.go's init fills is still empty here.
func bestTables() (allow [4][64]uint8, mustGo [64]uint8) {
	var with [4]uint8
	for s, dirs := range shapeDirs {
		for d := range 4 {
			if dirs&(1<<d) != 0 {
				with[d] |= 1 << s
			}
		}
	}
	for d := range 4 {
		back := with[opposite(d)]
		for n := range 64 {
			switch {
			case uint8(n)&back == 0:
				allow[d][n] = allShapes &^ with[d]
			case uint8(n)&^back == 0:
				allow[d][n] = with[d]
			default:
				allow[d][n] = allShapes
			}
		}
	}
	for m := range 64 {
		for d := range 4 {
			if uint8(m)&^with[d] == 0 {
				mustGo[m] |= 1 << d
			}
		}
	}
	return allow, mustGo
}

// prune is board.prune on the padded grid, without branches.
func (s *bestSolver) prune(i int32) uint8 {
	return s.masks[i] & bestAllow[0][s.masks[i+s.off[0]]] & bestAllow[1][s.masks[i+1]] &
		bestAllow[2][s.masks[i+s.off[2]]] & bestAllow[3][s.masks[i-1]]
}

// run empties the queue; false on a contradiction.
func (s *bestSolver) run() bool {
	for len(s.queue) > 0 {
		i := s.queue[len(s.queue)-1]
		s.queue = s.queue[:len(s.queue)-1]
		s.queued[i] = false
		m := s.prune(i)
		if m == 0 {
			return false
		}
		if m != s.masks[i] {
			s.set(i, m)
		}
		if !s.loop {
			continue
		}
		// Directions every remaining shape has, and that are not joined yet.
		for forced := bestMustGo[m] &^ s.conn[i]; forced != 0; forced &= forced - 1 {
			if !s.join(i, bits.TrailingZeros8(forced)) {
				return false
			}
		}
	}
	return true
}

// join connects cell i to its neighbour in direction d (prune guarantees it is a trace).
func (s *bestSolver) join(i int32, d int) bool {
	j := i + s.off[d]
	s.conn[i] |= 1 << d
	s.conn[j] |= 1 << opposite(d)
	s.push(j)
	a, c := s.end[i], s.end[j] // the far ends of the two chains
	if a == j {
		// Closes a loop: fine only through every trace. A guard: the short-loop rule below removes
		// such an edge as soon as the chain's ends become neighbours, so it is not reached.
		return int(s.size[i]) == s.b.traces
	}
	n := s.size[i] + s.size[j]
	s.end[a], s.end[c] = c, a
	s.size[a], s.size[c] = n, n
	if int(n) == s.b.traces {
		return true
	}
	for e, o := range s.off {
		if a+o == c && s.conn[a]&(1<<e) == 0 { // a–c would close a short loop
			ma, mc := s.masks[a]&^with[e], s.masks[c]&^with[opposite(e)]
			if ma == 0 || mc == 0 {
				return false
			}
			s.set(a, ma)
			s.set(c, mc)
		}
	}
	return true
}

// cost is board.cost on the padded grid.
func (s *bestSolver) cost() int {
	total := 0
	for i, m := range s.masks {
		total += printTime(m, i/s.w-1, i%s.w-1)
	}
	return total
}

func (s *bestSolver) clone() *bestSolver {
	t := *s
	t.masks = slices.Clone(s.masks)
	t.conn = slices.Clone(s.conn)
	t.end = slices.Clone(s.end)
	t.size = slices.Clone(s.size)
	t.queue = slices.Clone(s.queue)
	t.queued = slices.Clone(s.queued)
	return &t
}

func bestSolve(input string, loop bool) (int, error) {
	b, err := bestParse(input)
	if err != nil {
		return 0, err
	}
	if loop && b.traces == 0 {
		return 0, aoc.ErrNoAnswer
	}
	s := newBestSolver(b, loop)
	if !loop {
		if !s.run() {
			return 0, aoc.ErrNoAnswer
		}
		return s.cost(), nil
	}
	budget := searchBudget(searchCells)
	found, total, err := s.search(0, 0, &budget)
	if err != nil {
		return 0, err
	}
	if found != 1 {
		return 0, aoc.ErrNoAnswer
	}
	return total, nil
}

// search is the fallback when propagation stalls (it does not on the real input): guess a shape
// for an open cell on a copy, counting completions up to two.
func (s *bestSolver) search(found, total int, budget *searchBudget) (int, int, error) {
	if !s.run() {
		return found, total, nil
	}
	best, bestCount := int32(-1), 7
	for i, m := range s.masks {
		if c := bits.OnesCount8(m); c > 1 && c < bestCount {
			best, bestCount = int32(i), c
		}
	}
	if best < 0 {
		if found == 0 {
			total = s.cost()
		}
		return found + 1, total, nil
	}
	for m := s.masks[best]; m != 0 && found < 2; m &= m - 1 {
		if err := budget.spend(len(s.masks)); err != nil {
			return 0, 0, err
		}
		t := s.clone()
		t.set(best, m&-m)
		var err error
		if found, total, err = t.search(found, total, budget); err != nil {
			return 0, 0, err
		}
	}
	return found, total, nil
}
