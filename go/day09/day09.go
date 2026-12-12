// Package day09 solves Day 9: Peaceful Parlor. A grid of obstructions, known trace tiles and damaged
// tiles, where every trace connects in exactly two directions: sum the weighted print times of the
// tiles whose shape can be deduced (part one), then of the one completion in which all traces form a
// single closed loop (part two). Notes and measurements: docs/day09.md.
package day09

import (
	"math/bits"
	"slices"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne sums the print times of the traces whose shape follows from the local rules.
func PartOne(input string) (int, error) { return solveFast(input, false) }

// PartTwo sums the print times of the single closed loop through every trace.
func PartTwo(input string) (int, error) { return solveFast(input, true) }

// PartOneNaive is the first straightforward version: sweep the whole board until nothing changes.
func PartOneNaive(input string) (int, error) { return deduced(input) }

// PartTwoNaive is the first straightforward version of part two: sweeps, then a full walk of the
// chains of connections to forbid short loops, repeated until stable, and a guess (on a copy) where
// that stalls.
func PartTwoNaive(input string) (int, error) { return loop(input) }

// Directions are bits; shapes are indices 0..5, and a cell holds the set of shapes it may still be
// as a 6-bit mask. An obstruction is a wall (mask 0, never a trace).
const (
	north = 1 << iota
	east
	south
	west
)

var (
	shapeChars = [6]byte{'|', '-', 'F', '7', 'L', 'J'}
	shapeDirs  = [6]uint8{north | south, east | west, south | east, south | west, north | east, north | west}
	shapeCost  = [6]int{2, 3, 5, 7, 11, 13}
)

const allShapes = 1<<6 - 1

// with[d] is the set of shapes that connect in direction d (d = 0..3 for N, E, S, W).
var with [4]uint8

func init() {
	for s, dirs := range shapeDirs {
		for d := range 4 {
			if dirs&(1<<d) != 0 {
				with[d] |= 1 << s
			}
		}
	}
}

func opposite(d int) int { return (d + 2) % 4 }

type board struct {
	h, w  int
	masks []uint8    // candidate shapes per cell; 0 for a wall (and only for a wall)
	nbr   [][4]int32 // neighbour indices N, E, S, W; -1 for the edge or a wall (naive only)
	// traces is the number of non-wall cells.
	traces int
}

// parse reads the rows. Blank lines and whitespace around the board and around each row, and
// \r\n, are tolerated; a blank line inside the board is a row of the wrong length. An empty board
// has no answer.
func parse(input string) (*board, error) {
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

// linkNeighbours fills b.nbr.
func (b *board) linkNeighbours() {
	b.nbr = make([][4]int32, len(b.masks))
	for r := range b.h {
		for c := range b.w {
			i := r*b.w + c
			b.nbr[i] = [4]int32{-1, -1, -1, -1}
			if r > 0 {
				b.nbr[i][0] = int32(i - b.w)
			}
			if c < b.w-1 {
				b.nbr[i][1] = int32(i + 1)
			}
			if r < b.h-1 {
				b.nbr[i][2] = int32(i + b.w)
			}
			if c > 0 {
				b.nbr[i][3] = int32(i - 1)
			}
		}
	}
	for i := range b.nbr {
		for d, j := range b.nbr[i] {
			if j >= 0 && b.masks[j] == 0 {
				b.nbr[i][d] = -1 // a wall is as good as the edge of the board
			}
		}
	}
}

// prune applies the edge rule to cell i: a shape that points at a neighbour which cannot point
// back is out, and if the neighbour must point back, every shape that does not point at it is out.
// It returns the new mask.
func (b *board) prune(masks []uint8, i int) uint8 {
	m := masks[i]
	for d, j := range b.nbr[i] {
		if j < 0 {
			m &^= with[d]
			continue
		}
		back := with[opposite(d)]
		n := masks[j]
		if n&back == 0 {
			m &^= with[d]
		} else if n&^back == 0 {
			m &= with[d]
		}
	}
	return m
}

// propagateSweep brings masks to the fixpoint of prune by sweeping every cell until a sweep changes
// nothing; false on a contradiction (a trace with no shape left).
func (b *board) propagateSweep(masks []uint8) bool {
	for changed := true; changed; {
		changed = false
		for i := range masks {
			if masks[i] == 0 { // a wall
				continue
			}
			m := b.prune(masks, i)
			if m == 0 {
				return false
			}
			if m != masks[i] {
				masks[i], changed = m, true
			}
		}
	}
	return true
}

// cost sums the print times of the cells with exactly one shape left.
func (b *board) cost(masks []uint8) int {
	total := 0
	for i, m := range masks {
		total += printTime(m, i/b.w, i%b.w)
	}
	return total
}

// printTime is the print time of the tile at row r, column c with candidate shapes m: its shape's
// time × its weight once the shape is known, else 0.
func printTime(m uint8, r, c int) int {
	if bits.OnesCount8(m) != 1 {
		return 0
	}
	return shapeCost[bits.TrailingZeros8(m)] * (1 + r + 1000*c)
}

func deduced(input string) (int, error) {
	b, err := parse(input)
	if err != nil {
		return 0, err
	}
	b.linkNeighbours()
	if !b.propagateSweep(b.masks) {
		return 0, aoc.ErrNoAnswer // the given tiles contradict each other
	}
	return b.cost(b.masks), nil
}

func loop(input string) (int, error) {
	b, err := parse(input)
	if err != nil {
		return 0, err
	}
	b.linkNeighbours()
	if b.traces == 0 {
		return 0, aoc.ErrNoAnswer
	}
	found, total := b.search(b.masks, 0, 0)
	if found != 1 {
		return 0, aoc.ErrNoAnswer // no loop, or more than one
	}
	return total, nil
}

// search counts the single-loop completions of masks (stopping at two) and returns the cost of
// the first one. Each guess works on a copy of the masks.
func (b *board) search(masks []uint8, found, total int) (int, int) {
	for {
		if !b.propagateSweep(masks) {
			return found, total
		}
		ok, changed := b.forbidShortLoops(masks)
		if !ok {
			return found, total
		}
		if !changed {
			break
		}
	}
	best, bestCount := -1, 7
	for i, m := range masks {
		if c := bits.OnesCount8(m); c > 1 && c < bestCount {
			best, bestCount = i, c
		}
	}
	if best < 0 { // every trace has its shape and no loop is short: one loop through all
		if found == 0 {
			total = b.cost(masks)
		}
		return found + 1, total
	}
	for m := masks[best]; m != 0 && found < 2; m &= m - 1 {
		guess := slices.Clone(masks)
		guess[best] = m & -m
		found, total = b.search(guess, found, total)
	}
	return found, total
}

// forbidShortLoops follows the chains of forced connections (a direction every remaining shape of
// a cell has). A closed chain that misses some trace is a contradiction; a chain whose two ends are
// neighbours must not be closed between them unless it already holds every trace. It reports
// whether the masks are still consistent and whether it removed a shape.
func (b *board) forbidShortLoops(masks []uint8) (ok, changed bool) {
	forced := func(i, d int) bool { return masks[i]&^with[d] == 0 }
	degree := func(i int) int {
		n := 0
		for d := range 4 {
			if forced(i, d) {
				n++
			}
		}
		return n
	}
	// walk goes from start through forced connections (not back to where it came from) and returns
	// the last cell and the number of cells on the chain.
	walk := func(start int, seen []bool) (int, int) {
		prev, cur, length := -1, start, 1
		seen[start] = true
		for {
			next := -1
			for d := range 4 {
				if j := int(b.nbr[cur][d]); forced(cur, d) && j >= 0 && j != prev && !seen[j] {
					next = j
					break
				}
			}
			if next < 0 {
				return cur, length
			}
			prev, cur = cur, next
			seen[cur] = true
			length++
		}
	}
	// The walks read the masks as they are now; the closing edges they find are removed only after
	// all walks (removing shapes only makes chains longer, so every one stays forbidden).
	type closing struct{ i, d, end int }
	var forbid []closing
	seen := make([]bool, len(masks))
	for i := range masks {
		if masks[i] == 0 || seen[i] || degree(i) != 1 {
			continue
		}
		end, length := walk(i, seen)
		if length == b.traces {
			continue
		}
		for d, j := range b.nbr[i] {
			if int(j) == end {
				forbid = append(forbid, closing{i, d, end})
			}
		}
	}
	for i := range masks {
		if masks[i] != 0 && !seen[i] && degree(i) == 2 {
			if _, length := walk(i, seen); length < b.traces {
				return false, false // a closed loop that misses some traces
			}
		}
	}
	for _, f := range forbid {
		mi, me := masks[f.i]&^with[f.d], masks[f.end]&^with[opposite(f.d)]
		if mi == 0 || me == 0 {
			return false, true
		}
		if mi != masks[f.i] || me != masks[f.end] {
			masks[f.i], masks[f.end], changed = mi, me, true
		}
	}
	return true, changed
}

// The optimised version: a work queue instead of sweeps, and for part two the loop rule kept up to
// date incrementally. Every connection that becomes forced joins two chains; the two outer ends of
// every chain know each other (end) and the chain's length (size, valid at the ends). Joining is
// O(1), and only the new pair of ends can now close a short loop.
type solver struct {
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

// newSolver copies the board into a grid with a frame of walls, so that every cell has four
// neighbours at fixed offsets and a wall needs no test: its mask 0 points nowhere.
func newSolver(b *board, loop bool) *solver {
	w := b.w + 2
	n := (b.h + 2) * w
	s := &solver{b: b, w: w, off: [4]int32{int32(-w), 1, int32(w), -1},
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

func (s *solver) push(i int32) {
	if !s.queued[i] {
		s.queue = append(s.queue, i)
		s.queued[i] = true
	}
}

// set stores a smaller mask for cell i and queues it and its neighbours that are traces.
func (s *solver) set(i int32, m uint8) {
	s.masks[i] = m
	s.push(i)
	for _, o := range s.off {
		if s.masks[i+o] != 0 {
			s.push(i + o)
		}
	}
}

// allow[d][n] is board.prune's rule as a table: the shapes a cell may keep when its neighbour in
// direction d has the mask n.
var allow [4][64]uint8

func init() {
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
}

// mustGo[m] is the set of directions that every shape in m has.
var mustGo [64]uint8

func init() {
	for m := range 64 {
		for d := range 4 {
			if uint8(m)&^with[d] == 0 {
				mustGo[m] |= 1 << d
			}
		}
	}
}

// prune is board.prune on the padded grid, without branches.
func (s *solver) prune(i int32) uint8 {
	return s.masks[i] & allow[0][s.masks[i+s.off[0]]] & allow[1][s.masks[i+1]] &
		allow[2][s.masks[i+s.off[2]]] & allow[3][s.masks[i-1]]
}

// run empties the queue; false on a contradiction.
func (s *solver) run() bool {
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
		for forced := mustGo[m] &^ s.conn[i]; forced != 0; forced &= forced - 1 {
			if !s.join(i, bits.TrailingZeros8(forced)) {
				return false
			}
		}
	}
	return true
}

// join connects cell i to its neighbour in direction d (prune guarantees it is a trace).
func (s *solver) join(i int32, d int) bool {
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
func (s *solver) cost() int {
	total := 0
	for i, m := range s.masks {
		total += printTime(m, i/s.w-1, i%s.w-1)
	}
	return total
}

func (s *solver) clone() *solver {
	t := *s
	t.masks = slices.Clone(s.masks)
	t.conn = slices.Clone(s.conn)
	t.end = slices.Clone(s.end)
	t.size = slices.Clone(s.size)
	t.queue = slices.Clone(s.queue)
	t.queued = slices.Clone(s.queued)
	return &t
}

func solveFast(input string, loop bool) (int, error) {
	b, err := parse(input)
	if err != nil {
		return 0, err
	}
	if loop && b.traces == 0 {
		return 0, aoc.ErrNoAnswer
	}
	s := newSolver(b, loop)
	if !loop {
		if !s.run() {
			return 0, aoc.ErrNoAnswer
		}
		return s.cost(), nil
	}
	found, total := s.search(0, 0)
	if found != 1 {
		return 0, aoc.ErrNoAnswer
	}
	return total, nil
}

// search is the fallback when propagation stalls (it does not on the real input): guess a shape
// for an open cell on a copy, counting completions up to two.
func (s *solver) search(found, total int) (int, int) {
	if !s.run() {
		return found, total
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
		return found + 1, total
	}
	for m := s.masks[best]; m != 0 && found < 2; m &= m - 1 {
		t := s.clone()
		t.set(best, m&-m)
		found, total = t.search(found, total)
	}
	return found, total
}
