// Package day10 solves Day 10: Icy Expanse. Each region is a maze with robots and shelters: find
// the fewest moves that put every robot on a shelter, moving one robot at a time (part one) or
// broadcasting each move to all robots at once (part two); multiply the region results.
// Notes and measurements: docs/day10.md.
package day10

import (
	"bytes"
	"encoding/binary"
	"math/bits"
	"slices"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne is the product over the regions of the fewest single-robot moves.
func PartOne(input string) (int, error) { return solve(input, singleMoves) }

// PartTwo is the product over the regions of the fewest broadcast moves.
func PartTwo(input string) (int, error) { return solve(input, broadcastMoves) }

// PartOneNaive is the first straightforward version: a grid BFS from every robot.
func PartOneNaive(input string) (int, error) { return solveNaive(input, naiveSingle) }

// PartTwoNaive is the first straightforward version: a BFS over the joint robot positions on the
// grid, each state stored as a string key.
func PartTwoNaive(input string) (int, error) { return solveNaive(input, naiveBroadcast) }

const (
	wall    = '#'
	path    = '.'
	robot   = '@'
	shelter = 'S'
)

// grid is one region. Cells outside the rows (short rows, the border) count as walls.
type grid struct {
	w, h  int
	cells []byte
}

func (g grid) open(i int) bool { return g.cells[i] != wall }

// step moves from cell i in direction d (up, down, left, right); it returns i when blocked.
func (g grid) step(i, d int) int {
	x, y := i%g.w, i/g.w
	switch d {
	case 0:
		y--
	case 1:
		y++
	case 2:
		x--
	default:
		x++
	}
	if x < 0 || y < 0 || x >= g.w || y >= g.h {
		return i
	}
	if j := y*g.w + x; g.open(j) {
		return j
	}
	return i
}

// parseRegions splits the input on blank lines into rectangular grids padded with walls.
func parseRegions(input string) ([]grid, error) {
	input = strings.ReplaceAll(input, "\r\n", "\n")
	var regions []grid
	for block := range strings.SplitSeq(strings.TrimSpace(input), "\n\n") {
		block = strings.Trim(block, "\n")
		if block == "" {
			continue
		}
		rows := strings.Split(block, "\n")
		g := grid{h: len(rows)}
		for _, row := range rows {
			g.w = max(g.w, len(row))
		}
		g.cells = bytes.Repeat([]byte{wall}, g.w*g.h)
		for y, row := range rows {
			for x := range len(row) {
				c := row[x]
				switch c {
				case wall, path, robot, shelter:
					g.cells[y*g.w+x] = c
				default:
					return nil, aoc.Inputf("unexpected %q in a region", c)
				}
			}
		}
		regions = append(regions, g)
	}
	if len(regions) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	return regions, nil
}

// product multiplies the region results, checking for overflow.
func product(regions []grid, moves func(grid) (int, error)) (int, error) {
	result := 1
	for _, g := range regions {
		n, err := moves(g)
		if err != nil {
			return 0, err
		}
		var ok bool
		if result, ok = aoc.Mul(result, n); !ok {
			return 0, aoc.ErrOverflow
		}
	}
	return result, nil
}

// --- naive ------------------------------------------------------------------------------------

func solveNaive(input string, moves func(grid) (int, error)) (int, error) {
	regions, err := parseRegions(input)
	if err != nil {
		return 0, err
	}
	return product(regions, moves)
}

// naiveRobots lists the robots of a region and checks the promise both parts rely on: every robot
// has a compartment (connected open area) of its own. A BFS from each robot must not reach another.
func naiveRobots(g grid) ([]int, error) {
	var robots []int
	for i, c := range g.cells {
		if c == robot {
			robots = append(robots, i)
		}
	}
	for _, r := range robots {
		for _, c := range naiveDistances(g, r) {
			if c.cell != r && g.cells[c.cell] == robot {
				return nil, aoc.Inputf("two robots share a compartment")
			}
		}
	}
	return robots, nil
}

type reached struct{ cell, dist int }

// naiveDistances is a plain grid BFS from start: every reachable cell with its distance.
func naiveDistances(g grid, start int) []reached {
	dist := map[int]int{start: 0}
	queue := []reached{{start, 0}}
	for i := 0; i < len(queue); i++ {
		cur := queue[i]
		for d := range 4 {
			next := g.step(cur.cell, d)
			if _, seen := dist[next]; !seen {
				dist[next] = cur.dist + 1
				queue = append(queue, reached{next, cur.dist + 1})
			}
		}
	}
	return queue
}

// naiveSingle: robots in separate compartments never meet, so the fewest single moves is the sum
// of each robot's distance to its nearest shelter.
func naiveSingle(g grid) (int, error) {
	robots, err := naiveRobots(g)
	if err != nil {
		return 0, err
	}
	total := 0
	for _, r := range robots {
		best := -1
		for _, c := range naiveDistances(g, r) {
			if g.cells[c.cell] == shelter {
				best = c.dist
				break // BFS order: the first shelter is the nearest
			}
		}
		if best < 0 {
			return 0, aoc.ErrNoAnswer
		}
		total += best
	}
	return total, nil
}

// naiveStates caps naiveBroadcast's search. The example needs 64,290 states per region at most,
// the random tests 76,433; the real input's second region has millions.
const naiveStates = 1 << 20

// naiveBroadcast is a BFS over the joint positions: one broadcast moves every robot that can. It
// refuses a region once it has seen more than naiveStates positions.
func naiveBroadcast(g grid) (int, error) {
	robots, err := naiveRobots(g)
	if err != nil {
		return 0, err
	}
	done := func(pos []int) bool {
		for _, p := range pos {
			if g.cells[p] != shelter {
				return false
			}
		}
		return true
	}
	key := func(pos []int) string {
		b := make([]byte, 0, 4*len(pos))
		for _, p := range pos {
			b = binary.LittleEndian.AppendUint32(b, uint32(p))
		}
		return string(b)
	}
	seen := map[string]bool{key(robots): true}
	layer := [][]int{robots}
	for steps := 0; len(layer) > 0; steps++ {
		var next [][]int
		for _, pos := range layer {
			if done(pos) {
				return steps, nil
			}
			for d := range 4 {
				moved := make([]int, len(pos))
				for i, p := range pos {
					moved[i] = g.step(p, d)
				}
				if k := key(moved); !seen[k] {
					seen[k] = true
					next = append(next, moved)
				}
				if len(seen) > naiveStates {
					return 0, aoc.Unsupportedf("more than %d states for the naive BFS", naiveStates)
				}
			}
		}
		layer = next
	}
	return 0, aoc.ErrNoAnswer
}

// --- optimised ------------------------------------------------------------------------------

// compartment is the part of a region one robot can reach, renumbered 0..n-1 in BFS order from the
// robot (so the robot starts at 0). next[c][d] is where a move in direction d leads (c if blocked).
type compartment struct {
	next    [][4]int32
	shelter []bool
	nearest int // BFS distance from the robot to its nearest shelter, -1 if none
}

func solve(input string, moves func([]compartment) (int, error)) (int, error) {
	regions, err := parseRegions(input)
	if err != nil {
		return 0, err
	}
	return product(regions, func(g grid) (int, error) {
		comps, err := compartments(g)
		if err != nil {
			return 0, err
		}
		return moves(comps)
	})
}

// compartments flood-fills from every robot once (O(cells)) and rejects a compartment that holds
// a second robot. Every cell gets a local number, so the rest never looks at the grid again.
func compartments(g grid) ([]compartment, error) {
	local := slices.Repeat([]int32{-1}, len(g.cells))
	var comps []compartment
	for start, c := range g.cells {
		if c != robot || local[start] >= 0 {
			continue
		}
		cells := []int{start}
		local[start] = 0
		comp := compartment{nearest: -1}
		dist := []int{0}
		for i := 0; i < len(cells); i++ {
			cell := cells[i]
			if i > 0 && g.cells[cell] == robot {
				return nil, aoc.Inputf("two robots share a compartment")
			}
			if g.cells[cell] == shelter && comp.nearest < 0 {
				comp.nearest = dist[i]
			}
			for d := range 4 {
				if n := g.step(cell, d); local[n] < 0 {
					local[n] = int32(len(cells))
					cells = append(cells, n)
					dist = append(dist, dist[i]+1)
				}
			}
		}
		comp.next = make([][4]int32, len(cells))
		comp.shelter = make([]bool, len(cells))
		for i, cell := range cells {
			comp.shelter[i] = g.cells[cell] == shelter
			for d := range 4 {
				comp.next[i][d] = local[g.step(cell, d)]
			}
		}
		comps = append(comps, comp)
	}
	return comps, nil
}

// singleMoves: robots in separate compartments never meet, so the sum of the nearest shelters.
func singleMoves(comps []compartment) (int, error) {
	total := 0
	for _, c := range comps {
		if c.nearest < 0 {
			return 0, aoc.ErrNoAnswer
		}
		total += c.nearest
	}
	return total, nil
}

// pairLimit caps the size of a pair table (product of the two compartment sizes). Larger pairs
// are left to the single-robot terms: their table would cost more than the search it saves.
const pairLimit = 1 << 12

// alwaysHome is a one-cell compartment that is a shelter: pairDistances(c, alwaysHome) is the
// distance table of robot c alone.
var alwaysHome = compartment{next: [][4]int32{{0, 0, 0, 0}}, shelter: []bool{true}}

// distinct drops robots whose compartments are identical (same shape seen from the robot, same
// shelters): such robots make the same moves, so one of them stands for all.
func distinct(comps []compartment) []compartment {
	seen := map[string]bool{}
	var out []compartment
	for _, c := range comps {
		key := make([]byte, 0, 17*len(c.next))
		for i, n := range c.next {
			for _, to := range n {
				key = binary.LittleEndian.AppendUint32(key, uint32(to))
			}
			if c.shelter[i] {
				key = append(key, 1)
			} else {
				key = append(key, 0)
			}
		}
		if !seen[string(key)] {
			seen[string(key)] = true
			out = append(out, c)
		}
	}
	return out
}

// predecessors lists, per direction, the cells a move leads from: prev[d][c] = {p : next[p][d] = c}.
func (c compartment) predecessors() [4][][]int32 {
	var prev [4][][]int32
	for d := range 4 {
		prev[d] = make([][]int32, len(c.next))
		for p, n := range c.next {
			prev[d][n[d]] = append(prev[d][n[d]], int32(p))
		}
	}
	return prev
}

// pairDistances is a backward BFS over the joint positions of two robots alone: the fewest
// broadcasts from (x, y), at index x*len(b)+y, until both stand on a shelter (-1: never).
// prevA and prevB are the compartments' predecessors.
func pairDistances(a, b compartment, prevA, prevB [4][][]int32) []int32 {
	na, nb := len(a.next), len(b.next)
	dist := make([]int32, na*nb)
	var queue []int32
	for x := range na {
		for y := range nb {
			s := x*nb + y
			dist[s] = -1
			if a.shelter[x] && b.shelter[y] {
				dist[s] = 0
				queue = append(queue, int32(s))
			}
		}
	}
	for i := 0; i < len(queue); i++ {
		s := queue[i]
		x, y := s/int32(nb), s%int32(nb)
		for d := range 4 {
			for _, px := range prevA[d][x] {
				for _, py := range prevB[d][y] {
					if p := px*int32(nb) + py; dist[p] < 0 {
						dist[p] = dist[s] + 1
						queue = append(queue, p)
					}
				}
			}
		}
	}
	return dist
}

// layout packs the joint positions into one uint64: robot i's local cell number sits in its own
// bit field, mask[i] << shift[i].
type layout struct {
	shift []uint
	mask  []uint64
}

// packLayout gives each robot as many bits as its compartment needs; width is their sum.
func packLayout(comps []compartment) (l layout, width uint) {
	for _, c := range comps {
		w := uint(bits.Len(uint(len(c.next) - 1)))
		l.shift = append(l.shift, width)
		l.mask = append(l.mask, 1<<w-1)
		width += w
	}
	return l, width
}

func (l layout) pack(pos []int32) uint64 {
	var s uint64
	for i, p := range pos {
		s |= uint64(p) << l.shift[i]
	}
	return s
}

func (l layout) unpack(s uint64, pos []int32) {
	for i := range pos {
		pos[i] = int32(s >> l.shift[i] & l.mask[i])
	}
}

// term is one sub-problem of the heuristic: robot i alone (j == i, nj == 0, so the index is
// pos[i]) or the pair i, j (index pos[i]*nj + pos[j]), with its exact distances.
type term struct {
	i, j  int
	nj    int32
	dists []int32
}

// heuristic is the largest exact answer of a sub-problem: every robot alone, and every pair of
// robots whose joint table has at most pairLimit entries. Each is a lower bound for all robots
// together, and consistent, because one broadcast changes its distance by at most one.
type heuristic []term

func heuristicTerms(comps []compartment) heuristic {
	prev := make([][4][][]int32, len(comps))
	for i, c := range comps {
		prev[i] = c.predecessors()
	}
	homePrev := alwaysHome.predecessors()
	var h heuristic
	for i, c := range comps {
		h = append(h, term{i, i, 0, pairDistances(c, alwaysHome, prev[i], homePrev)})
	}
	for i, a := range comps {
		for j := i + 1; j < len(comps); j++ {
			if b := comps[j]; len(a.next)*len(b.next) <= pairLimit {
				h = append(h, term{i, j, int32(len(b.next)), pairDistances(a, b, prev[i], prev[j])})
			}
		}
	}
	return h
}

// estimate is the heuristic at the joint positions pos, -1 when some robots can never finish.
// It is 0 only when every robot's own term is 0, i.e. all stand on shelters.
func (h heuristic) estimate(pos []int32) int32 {
	best := int32(0)
	for _, t := range h {
		d := t.dists[pos[t.i]*t.nj+pos[t.j]]
		if d < 0 {
			return -1
		}
		best = max(best, d)
	}
	return best
}

// denseBits: states of at most this many bits keep their costs in an array indexed by the state
// (2^22 int32 = 16 MB), larger ones in a map. The array made region 5 of our input almost four
// times faster than the map (docs/day10.md).
const denseBits = 22

// bestCosts is the cheapest known number of broadcasts to each state: dense or sparse, never both.
type bestCosts struct {
	dense  []int32 // cost + 1, so that 0 means not seen
	sparse map[uint64]int32
}

func newBestCosts(width uint) *bestCosts {
	if width <= denseBits {
		return &bestCosts{dense: make([]int32, 1<<width)}
	}
	return &bestCosts{sparse: map[uint64]int32{}}
}

func (b *bestCosts) get(s uint64) (cost int32, seen bool) {
	if b.dense != nil {
		return b.dense[s] - 1, b.dense[s] > 0
	}
	cost, seen = b.sparse[s]
	return cost, seen
}

func (b *bestCosts) set(s uint64, cost int32) {
	if b.dense != nil {
		b.dense[s] = cost + 1
	} else {
		b.sparse[s] = cost
	}
}

// broadcastMoves is an A* search over the joint positions, packed into one uint64 by layout, with
// the consistent heuristic above, so the first goal popped is optimal.
func broadcastMoves(comps []compartment) (int, error) {
	comps = distinct(comps)
	for _, c := range comps {
		if c.nearest < 0 {
			return 0, aoc.ErrNoAnswer
		}
	}
	if len(comps) == 0 {
		return 0, nil
	}
	l, width := packLayout(comps)
	if width > 64 {
		return 0, aoc.Unsupportedf("a state needs %d bits, more than a uint64", width)
	}
	return search(comps, l, newBestCosts(width), heuristicTerms(comps))
}

// search is the A* loop. f = g + h is a small integer, so the queue is a bucket per f (a stack:
// deeper states first among equal f). Every robot starts at its local cell 0, so the start is 0.
func search(comps []compartment, l layout, best *bestCosts, h heuristic) (int, error) {
	type entry struct {
		state uint64
		g     int32
	}
	var buckets [][]entry
	push := func(s uint64, g, f int32) {
		for int(f) >= len(buckets) {
			buckets = append(buckets, nil)
		}
		buckets[f] = append(buckets[f], entry{s, g})
	}
	pos, next := make([]int32, len(comps)), make([]int32, len(comps))
	h0 := h.estimate(pos)
	if h0 < 0 {
		return 0, aoc.ErrNoAnswer
	}
	best.set(0, 0)
	push(0, 0, h0)
	for f := 0; f < len(buckets); f++ {
		for len(buckets[f]) > 0 {
			e := buckets[f][len(buckets[f])-1]
			buckets[f] = buckets[f][:len(buckets[f])-1]
			if g, _ := best.get(e.state); g < e.g {
				continue // reached more cheaply since it was queued
			}
			if int32(f) == e.g { // h = f − g is 0: every robot stands on a shelter
				return int(e.g), nil
			}
			l.unpack(e.state, pos)
			for d := range 4 {
				for i, c := range comps {
					next[i] = c.next[pos[i]][d]
				}
				s := l.pack(next)
				if g, seen := best.get(s); !seen || e.g+1 < g {
					if hs := h.estimate(next); hs >= 0 {
						best.set(s, e.g+1)
						push(s, e.g+1, e.g+1+hs)
					}
				}
			}
		}
	}
	return 0, aoc.ErrNoAnswer
}
