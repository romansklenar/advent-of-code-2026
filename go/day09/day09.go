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

// PartOne sums the print times of the traces whose shape follows from the local rules: the edge
// states after propagation (see edgeBoard). No board at all is an empty sum, 0.
func PartOne(input string) (int, error) {
	b, ok, err := parseEdges(input, false)
	if err != nil {
		return 0, err
	}
	if !ok || !b.propagate() {
		return 0, aoc.ErrNoAnswer // the given tiles contradict each other
	}
	return b.printTime(), nil
}

// PartTwo sums the print times of the single closed loop through every trace: propagation with
// the loop rule, then a depth-first search over copies of the board where it stalls, which stops
// at the second loop (more than one loop, like none, has no answer). A search that copies too many
// cells is aoc.ErrUnsupported.
func PartTwo(input string) (int, error) {
	b, ok, err := parseEdges(input, true)
	if err != nil {
		return 0, err
	}
	if !ok || b.traces == 0 {
		return 0, aoc.ErrNoAnswer
	}
	budget := searchBudget(searchCells)
	stack := []*edgeBoard{b}
	var solution *edgeBoard
	for len(stack) > 0 {
		b := stack[len(stack)-1]
		stack = stack[:len(stack)-1]
		if !b.propagate() {
			continue
		}
		e := b.choose()
		if e < 0 { // every edge is known: one loop through every trace (set refuses shorter ones)
			if solution != nil {
				return 0, aoc.ErrNoAnswer // not unique
			}
			solution = b
			continue
		}
		if err := budget.spend(len(b.blocked)); err != nil {
			return 0, err
		}
		offBoard := b.clone()
		if offBoard.set(e, off) {
			stack = append(stack, offBoard)
		}
		if b.set(e, on) {
			stack = append(stack, b)
		}
	}
	if solution == nil {
		return 0, aoc.ErrNoAnswer
	}
	return solution.printTime(), nil
}

// searchCells is how many cells part two copies for its guesses before it gives up. The search is
// exponential at worst, and every guess copies the board, so a limit on the guesses alone would
// not bound the time on a large board.
const searchCells = 1 << 25

// searchBudget is what is left of it.
type searchBudget int

func (b *searchBudget) spend(cells int) error {
	*b -= searchBudget(cells)
	if *b < 0 {
		return aoc.Unsupportedf("the search copies more than %d cells", searchCells)
	}
	return nil
}

// The reference: one state per edge between neighbouring cells (unknown, on, off), as in the
// Rust, Ruby and Rattle ports. A trace has exactly two edges on, so a cell with two edges on
// turns its unknown edges off, and a cell with only two edges left that are not off turns them
// on (degree-2 propagation, a LIFO work queue of cells). For part two, every path of on-edges
// knows its far end: an edge that would join the two ends of a path is turned off unless the
// loop would hold every trace.
const (
	unknown = iota
	on
	off
)

// Directions, in the order of a cell's edge list.
const (
	up = iota
	down
	left
	right
)

// shape is a trace tile: the tile, the two directions it links and its print time.
type shape struct {
	tile   byte
	d1, d2 int
	time   int
}

var shapes = [6]shape{{'|', up, down, 2}, {'-', left, right, 3}, {'F', down, right, 5}, {'7', down, left, 7},
	{'L', up, right, 11}, {'J', up, left, 13}}

// edgeBoard is the grid framed by a ring of obstructions, so that every trace has four
// neighbours. Edge c joins cell c to its right neighbour, edge n+c (n cells in all) to the one
// below.
type edgeBoard struct {
	width      int    // cells per framed row
	blocked    []bool // obstructions, the frame included
	edge       []uint8
	singleLoop bool    // part two: refuse a loop that misses some trace
	degree     []uint8 // edges on per cell
	end        []int   // for a cell that ends a path of on-edges, the cell at the other end
	onCount    int     // edges on in total
	traces     int     // trace cells
	queue      []int   // cells to re-examine
}

// edges are the edges of a trace cell, in direction order.
func (b *edgeBoard) edges(cell int) [4]int {
	n := len(b.blocked)
	return [4]int{n + cell - b.width, n + cell, cell - 1, cell}
}

// endsOf are the two cells an edge joins.
func (b *edgeBoard) endsOf(e int) (int, int) {
	n := len(b.blocked)
	if e < n {
		return e, e + 1
	}
	return e - n, e - n + b.width
}

// set gives edge e a state and queues its cells; false on a contradiction (the edge already has
// the other state, a third edge on at a cell, or a loop too early in part two).
func (b *edgeBoard) set(e int, value uint8) bool {
	if b.edge[e] == value {
		return true
	}
	if b.edge[e] != unknown {
		return false
	}
	b.edge[e] = value
	x, y := b.endsOf(e)
	b.queue = append(b.queue, x, y)
	if value == off {
		return true
	}
	if b.degree[x] >= 2 || b.degree[y] >= 2 {
		return false
	}
	ex, ey := b.pathEnd(x), b.pathEnd(y)
	b.degree[x]++
	b.degree[y]++
	b.onCount++
	if ex == y { // this edge closes a loop: fine only if the loop holds every trace
		return !b.singleLoop || b.onCount == b.traces
	}
	b.end[ex], b.end[ey] = ey, ex
	if b.singleLoop && b.onCount+1 < b.traces {
		// Joining the two ends of this path would close a loop too early.
		if closing := b.between(ex, ey); closing >= 0 && closing != e {
			return b.set(closing, off)
		}
	}
	return true
}

// pathEnd is the far end of the path of on-edges that ends at cell (the cell itself when no
// edge is on yet).
func (b *edgeBoard) pathEnd(cell int) int {
	if b.degree[cell] == 0 {
		return cell
	}
	return b.end[cell]
}

// between is the edge between two cells if they are neighbours, else -1.
func (b *edgeBoard) between(x, y int) int {
	for _, e := range b.edges(x) {
		if p, q := b.endsOf(e); p == y || q == y {
			return e
		}
	}
	return -1
}

// propagate applies "every trace links exactly two neighbours" until the queue is empty; false
// on a contradiction.
func (b *edgeBoard) propagate() bool {
	for len(b.queue) > 0 {
		cell := b.queue[len(b.queue)-1]
		b.queue = b.queue[:len(b.queue)-1]
		if b.blocked[cell] {
			continue
		}
		edges := b.edges(cell)
		ons, unknowns := 0, 0
		for _, e := range edges {
			switch b.edge[e] {
			case on:
				ons++
			case unknown:
				unknowns++
			}
		}
		if ons > 2 || ons+unknowns < 2 {
			return false
		}
		if unknowns == 0 || (ons < 2 && ons+unknowns > 2) {
			continue
		}
		fill := uint8(on)
		if ons == 2 {
			fill = off
		}
		for _, e := range edges {
			if b.edge[e] == unknown && !b.set(e, fill) {
				return false
			}
		}
	}
	return true
}

// choose is an unknown edge to branch on: preferably one at the end of a path with only two ways
// on, else the first unknown edge; -1 when every edge is known.
func (b *edgeBoard) choose() int {
	fallback := -1
	for cell, blocked := range b.blocked {
		if blocked {
			continue
		}
		var open []int
		for _, e := range b.edges(cell) {
			if b.edge[e] == unknown {
				open = append(open, e)
			}
		}
		if len(open) == 0 {
			continue
		}
		if b.degree[cell] == 1 && len(open) == 2 {
			return open[0]
		}
		if fallback < 0 {
			fallback = open[0]
		}
	}
	return fallback
}

func (b *edgeBoard) clone() *edgeBoard {
	c := *b
	c.edge = slices.Clone(b.edge)
	c.degree = slices.Clone(b.degree)
	c.end = slices.Clone(b.end)
	c.queue = slices.Clone(b.queue)
	return &c
}

// printTime sums the print times of the traces whose two on-edges are known; rows and columns
// count from 0 inside the frame.
func (b *edgeBoard) printTime() int {
	total := 0
	for cell, blocked := range b.blocked {
		if blocked || b.degree[cell] != 2 {
			continue
		}
		edges := b.edges(cell)
		for _, s := range shapes {
			if b.edge[edges[s.d1]] == on && b.edge[edges[s.d2]] == on {
				r, c := cell/b.width-1, cell%b.width-1
				total += s.time * (1 + r + 1000*c)
				break // two edges are on, so exactly one shape fits
			}
		}
	}
	return total
}

// parseEdges reads the rows into a framed board, then turns off the edges towards obstructions
// and fixes the edges of the known traces; ok is false when those contradict each other.
func parseEdges(input string, singleLoop bool) (b *edgeBoard, ok bool, err error) {
	lines, err := rows(input)
	if err != nil {
		return nil, false, err
	}
	cols := 0
	if len(lines) > 0 {
		cols = len(lines[0])
	}
	width := cols + 2
	n := (len(lines) + 2) * width
	tiles := make([]byte, n)
	for i := range tiles {
		tiles[i] = '#'
	}
	for r, line := range lines {
		copy(tiles[(r+1)*width+1:], line)
	}
	// Every edge changes state at most once and then queues its two cells, and parsing queues
	// every cell once more: 5n entries in all, so the queue never grows.
	b = &edgeBoard{width: width, blocked: make([]bool, n), edge: make([]uint8, 2*n),
		singleLoop: singleLoop, degree: make([]uint8, n), end: make([]int, n),
		queue: make([]int, 0, 5*n)}
	for cell, tile := range tiles {
		b.blocked[cell] = tile == '#'
		if !b.blocked[cell] {
			b.traces++
		}
	}
	for cell, tile := range tiles {
		if b.blocked[cell] {
			continue
		}
		edges := b.edges(cell)
		neighbours := [4]int{cell - width, cell + width, cell - 1, cell + 1}
		known := slices.IndexFunc(shapes[:], func(s shape) bool { return s.tile == tile })
		for d := range 4 {
			if b.blocked[neighbours[d]] && !b.set(edges[d], off) {
				return nil, false, nil // a trace points at an obstruction or off the board
			}
			if known >= 0 {
				state := uint8(off)
				if d == shapes[known].d1 || d == shapes[known].d2 {
					state = on
				}
				if !b.set(edges[d], state) {
					return nil, false, nil
				}
			}
		}
		b.queue = append(b.queue, cell)
	}
	return b, true, nil
}

// rows reads the board's rows (reference and naive). Blank lines and whitespace around the board and
// around each row, and \r\n, are tolerated; a blank line inside the board is a row of the wrong
// length. Tiles other than # . | - F 7 L J are malformed. No board at all is no rows.
func rows(input string) ([]string, error) {
	var lines []string
	for line := range strings.Lines(strings.TrimSpace(input)) {
		line = strings.TrimSpace(line)
		if len(lines) > 0 && len(line) != len(lines[0]) {
			return nil, aoc.Inputf("row %d has %d tiles, want %d", len(lines)+1, len(line), len(lines[0]))
		}
		for i := range len(line) {
			if strings.IndexByte("#.|-F7LJ", line[i]) < 0 {
				return nil, aoc.Inputf("unknown tile %q", line[i])
			}
		}
		lines = append(lines, line)
	}
	return lines, nil
}

// PartOneNaive is the first straightforward version: candidate shapes per cell as a 6-bit mask,
// swept over the whole board until nothing changes. It reasons about cells instead of edges, so
// it is an independent check of the reference.
func PartOneNaive(input string) (int, error) { return deduced(input) }

// PartTwoNaive is the first straightforward version of part two: sweeps, then a full walk of the
// chains of connections to forbid short loops, repeated until stable, and a guess (on a copy) where
// that stalls.
func PartTwoNaive(input string) (int, error) { return loop(input) }

// The naive versions: directions are bits; shapes are indices 0..5, and a cell holds the set of
// shapes it may still be as a 6-bit mask. An obstruction is a wall (mask 0, never a trace).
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
	nbr   [][4]int32 // neighbour indices N, E, S, W; -1 for the edge or a wall
	// traces is the number of non-wall cells.
	traces int
}

// parse reads the rows into candidate masks (the naive versions).
func parse(input string) (*board, error) {
	lines, err := rows(input)
	if err != nil {
		return nil, err
	}
	b := &board{h: len(lines)}
	if b.h > 0 {
		b.w = len(lines[0])
	}
	b.masks = make([]uint8, b.h*b.w)
	for r, line := range lines {
		for c := range len(line) {
			i := r*b.w + c
			switch ch := line[c]; ch {
			case '#': // a wall: mask 0
			case '.':
				b.masks[i] = allShapes
				b.traces++
			default:
				b.masks[i] = 1 << strings.IndexByte(string(shapeChars[:]), ch)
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
	budget := searchBudget(searchCells)
	found, total, err := b.search(b.masks, 0, 0, &budget)
	if err != nil {
		return 0, err
	}
	if found != 1 {
		return 0, aoc.ErrNoAnswer // no loop, or more than one
	}
	return total, nil
}

// search counts the single-loop completions of masks (stopping at two) and returns the cost of
// the first one. Each guess works on a copy of the masks.
func (b *board) search(masks []uint8, found, total int, budget *searchBudget) (int, int, error) {
	for {
		if !b.propagateSweep(masks) {
			return found, total, nil
		}
		ok, changed := b.forbidShortLoops(masks)
		if !ok {
			return found, total, nil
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
		return found + 1, total, nil
	}
	for m := masks[best]; m != 0 && found < 2; m &= m - 1 {
		if err := budget.spend(len(masks)); err != nil {
			return 0, 0, err
		}
		guess := slices.Clone(masks)
		guess[best] = m & -m
		var err error
		if found, total, err = b.search(guess, found, total, budget); err != nil {
			return 0, 0, err
		}
	}
	return found, total, nil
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
