// Package day12 solves Day 12: Unfathomable Workshop. Every room of the schematic is a grid of
// other rooms nested eight levels deep, the innermost ones a floor plan of walls: count the fewest
// steps across the fully expanded floor plan, from its left edge to its right edge.
// Notes and measurements: docs/day12.md.
package day12

import (
	"slices"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The puzzle's fixed parameters: the workshop is one room T expanded eight times.
const (
	expansions = 8
	rootName   = 'T'
)

// PartOne returns the fewest steps across the workshop: four doorway distances per room and
// level, built up level by level, computing only what room T needs.
func PartOne(input string) (int, error) { return solve(input, expansions) }

// PartOneNaive is the first version of the same idea: every room at every level, a fresh scratch
// graph per block and a full Dijkstra from each of its four middle doorways. The literal first
// version, walking the expanded floor plan cell by cell, is bruteForce; it cannot run at the
// puzzle's size (a side of 19^10 cells), so it serves only as the oracle in the tests.
func PartOneNaive(input string) (int, error) { return naive(input, expansions) }

// The four doorways of a room or block, clockwise. The opposite side is side ^ 2.
const (
	north = iota
	east
	south
	west
)

var (
	dRow = [4]int{-1, 0, 1, 0}
	dCol = [4]int{0, 1, 0, -1}
)

// doors holds the fewest steps between the four middle doorways of a room or block, inside it;
// unreachable is -1.
type doors [4][4]int

const unreachable = -1

var (
	// errSideDoor: a block can be entered or left through a doorway that is not in the middle of
	// its side, so four doorways no longer describe it. The puzzle inputs never do this.
	errSideDoor = aoc.Unsupportedf("a block is passable through a doorway off the middle of a side")
	// errTooLarge: the expanded floor plan is too big to walk cell by cell.
	errTooLarge = aoc.Unsupportedf("the expanded floor plan is too large to walk cell by cell")
)

// schematic is the parsed input. Rooms are numbered in input order.
type schematic struct {
	k      int        // side of every grid (odd: the doorways sit in the middle)
	root   int        // room T
	plans  [][]int    // plans[r][row*k+col]: the room deployed there in recursive mode
	floors [][]string // floors[r]: the walls (#) and floor (.) of room r in mundane mode
}

// parse reads `Room "X":` headers, each followed by the recursive grid and the mundane grid,
// separated by blank lines.
func parse(input string) (*schematic, error) {
	var groups [][]string // runs of non-blank lines
	var cur []string
	for line := range strings.Lines(input) {
		line = strings.TrimSpace(line)
		if line == "" {
			if cur != nil {
				groups, cur = append(groups, cur), nil
			}
			continue
		}
		cur = append(cur, line)
	}
	if cur != nil {
		groups = append(groups, cur)
	}

	s := &schematic{root: -1}
	var index [256]int   // room number + 1 by name; 0 = not defined
	var names [][]string // recursive grids as text, resolved once every room is known
	for len(groups) > 0 {
		head := groups[0]
		name, ok := header(head[0])
		if !ok {
			return nil, aoc.Inputf("expected a room header, got %q", head[0])
		}
		if index[name] != 0 {
			return nil, aoc.Inputf("room %q is defined twice", name)
		}
		var grids [][]string
		if len(head) > 1 { // the recursive grid right below the header, no blank line
			grids = append(grids, head[1:])
		}
		groups = groups[1:]
		for len(grids) < 2 && len(groups) > 0 {
			grids, groups = append(grids, groups[0]), groups[1:]
		}
		if len(grids) < 2 {
			return nil, aoc.Inputf("room %q needs two grids", name)
		}
		if s.k == 0 {
			s.k = len(grids[0])
			if s.k%2 == 0 {
				return nil, aoc.Inputf("grid side %d is even: a doorway cannot sit in the middle", s.k)
			}
		}
		for _, g := range grids {
			if err := square(g, s.k); err != nil {
				return nil, aoc.Inputf("room %q: %v", name, err)
			}
		}
		if err := checkFloor(grids[1]); err != nil {
			return nil, aoc.Inputf("room %q: %v", name, err)
		}
		index[name] = len(names) + 1
		if name == rootName {
			s.root = len(names)
		}
		names = append(names, grids[0])
		s.floors = append(s.floors, grids[1])
	}
	if s.root < 0 {
		return nil, aoc.Inputf("no room %q", rootName)
	}
	for _, grid := range names {
		plan := make([]int, 0, s.k*s.k)
		for _, row := range grid {
			for i := range len(row) {
				child := index[row[i]] - 1
				if child < 0 {
					return nil, aoc.Inputf("room %q is used but not defined", row[i])
				}
				plan = append(plan, child)
			}
		}
		s.plans = append(s.plans, plan)
	}
	return s, nil
}

func header(line string) (byte, bool) {
	rest, ok := strings.CutPrefix(line, `Room "`)
	if !ok || len(rest) != 3 || rest[1:] != `":` {
		return 0, false
	}
	return rest[0], true
}

func square(grid []string, k int) error {
	if len(grid) != k {
		return aoc.Inputf("%d rows, want %d", len(grid), k)
	}
	for _, row := range grid {
		if len(row) != k {
			return aoc.Inputf("row %q is not %d wide", row, k)
		}
	}
	return nil
}

// checkFloor wants walls and floor only, and exactly one opening per outer wall, in its middle.
func checkFloor(floor []string) error {
	k := len(floor)
	for _, row := range floor {
		if strings.Trim(row, "#.") != "" {
			return aoc.Inputf("floor row %q has more than walls (#) and floor (.)", row)
		}
	}
	for side := range 4 {
		var open []int
		for i := range k {
			r, c := wallCell(side, i, k)
			if floor[r][c] == '.' {
				open = append(open, i)
			}
		}
		if !slices.Equal(open, []int{k / 2}) {
			return aoc.Inputf("wall %d has openings at %v, want only the middle %d", side, open, k/2)
		}
	}
	return nil
}

// wallCell is the i-th cell of a k×k grid's outer wall on side.
func wallCell(side, i, k int) (row, col int) {
	switch side {
	case north:
		return 0, i
	case east:
		return i, k - 1
	case south:
		return k - 1, i
	default:
		return i, 0
	}
}

// roomDoors measures the steps between the four doorways inside one floor plan (BFS).
func roomDoors(floor []string) doors {
	k := len(floor)
	var d doors
	dist := make([]int, k*k)
	queue := make([]int, 0, k*k)
	for from := range 4 {
		r, c := wallCell(from, k/2, k)
		for i := range dist {
			dist[i] = unreachable
		}
		dist[r*k+c] = 0
		queue = append(queue[:0], r*k+c)
		for i := 0; i < len(queue); i++ {
			cell := queue[i]
			for dir := range 4 {
				nr, nc := cell/k+dRow[dir], cell%k+dCol[dir]
				if nr < 0 || nr >= k || nc < 0 || nc >= k || floor[nr][nc] != '.' || dist[nr*k+nc] >= 0 {
					continue
				}
				dist[nr*k+nc] = dist[cell] + 1
				queue = append(queue, nr*k+nc)
			}
		}
		for to := range 4 {
			r, c := wallCell(to, k/2, k)
			d[from][to] = dist[r*k+c]
		}
	}
	return d
}

// level is every room's doorway distances at one level; bad marks blocks that errSideDoor
// rules out (they only fail the answer if room T uses them).
type level struct {
	doors []doors
	bad   []bool
}

// naive computes every room at every level: level 0 is the floor plans, level L+1 puts the
// level-L blocks of a room's recursive grid side by side. The answer is room T at level n+1.
func naive(input string, n int) (int, error) {
	s, err := parse(input)
	if err != nil {
		return 0, err
	}
	cur := level{doors: make([]doors, len(s.floors)), bad: make([]bool, len(s.floors))}
	for r, floor := range s.floors {
		cur.doors[r] = roomDoors(floor)
	}
	for range n + 1 {
		next := level{doors: make([]doors, len(s.plans)), bad: make([]bool, len(s.plans))}
		for r, plan := range s.plans {
			next.doors[r], next.bad[r], err = combine(s.k, plan, cur, newBlockGraph(s.k))
			if err != nil {
				return 0, err
			}
		}
		cur = next
	}
	return answer(cur.doors[s.root], cur.bad[s.root])
}

func answer(d doors, bad bool) (int, error) {
	if bad {
		return 0, errSideDoor
	}
	if d[west][east] == unreachable {
		return 0, aoc.ErrNoAnswer
	}
	return d[west][east], nil
}

// blockGraph is the scratch space of combine: a block is k×k child blocks, each a node per
// doorway, so node = (row*k+col)*4 + side.
type blockGraph struct {
	k    int
	dist []int
	heap nodeHeap
	// The side-door check: union-find, the doorways on the block's outer wall, and per
	// component root how many of those it holds and whether one is off the middle.
	parent    []int
	wall      []wallDoor
	outer     []int
	offMiddle []bool
}

type wallDoor struct {
	node   int
	middle bool
}

func newBlockGraph(k int) *blockGraph {
	n := 4 * k * k
	g := &blockGraph{k: k, dist: make([]int, n), parent: make([]int, n), outer: make([]int, n), offMiddle: make([]bool, n)}
	for side := range 4 {
		for i := range k {
			r, c := wallCell(side, i, k)
			g.wall = append(g.wall, wallDoor{(r*k+c)*4 + side, i == k/2})
		}
	}
	return g
}

// combine gives the doorway distances of a block made of the children in plan, which come from
// the level below: Dijkstra over the children's doorways, one step between facing doorways of
// neighbouring children, from each of the four middle doorways, after the side-door check.
func combine(k int, plan []int, below level, g *blockGraph) (doors, bool, error) {
	var d doors
	if g.unusable(plan, below) {
		return d, true, nil
	}
	m := k / 2
	for from := range 4 {
		r, c := wallCell(from, m, k)
		if err := g.dijkstra(plan, below.doors, (r*k+c)*4+from, nil); err != nil {
			return d, false, err
		}
		for to := range 4 {
			r, c := wallCell(to, m, k)
			d[from][to] = g.dist[(r*k+c)*4+to]
		}
	}
	return d, false, nil
}

// unusable reports whether four middle doorways cannot describe the block of the children in
// plan: a child is already bad, or sideDoor finds a passable doorway off the middle.
func (g *blockGraph) unusable(plan []int, below level) bool {
	for _, child := range plan {
		if below.bad[child] {
			return true
		}
	}
	return g.sideDoor(plan, below.doors)
}

// dijkstra measures from start over the block's doorway graph into g.dist. With targets it
// stops once all of them are settled (they must be reachable); nil runs to the end.
func (g *blockGraph) dijkstra(plan []int, below []doors, start int, targets []int) error {
	k := g.k
	left := len(targets)
	for i := range g.dist {
		g.dist[i] = unreachable
	}
	g.dist[start] = 0
	g.heap = append(g.heap[:0], item{0, start})
	for len(g.heap) > 0 {
		it := g.heap.pop()
		if it.dist != g.dist[it.node] {
			continue // stale
		}
		if left > 0 && slices.Contains(targets, it.node) {
			if left--; left == 0 {
				return nil
			}
		}
		cell, side := it.node/4, it.node%4
		relax := func(node, w int) error {
			nd, ok := aoc.Add(it.dist, w)
			if !ok {
				return aoc.ErrOverflow
			}
			if g.dist[node] == unreachable || nd < g.dist[node] {
				g.dist[node] = nd
				g.heap.push(item{nd, node})
			}
			return nil
		}
		inside := &below[plan[cell]]
		for to := range 4 {
			if w := inside[side][to]; to != side && w != unreachable {
				if err := relax(cell*4+to, w); err != nil {
					return err
				}
			}
		}
		r, c := cell/k+dRow[side], cell%k+dCol[side]
		if r >= 0 && r < k && c >= 0 && c < k {
			if err := relax((r*k+c)*4+(side^2), 1); err != nil {
				return err
			}
		}
	}
	return nil
}

// sideDoor reports whether a doorway on the block's outer wall other than the four middle ones
// connects to another doorway on the outer wall. If none does, a path never enters or leaves
// the block anywhere else, so the four middle doorways describe it completely.
func (g *blockGraph) sideDoor(plan []int, below []doors) bool {
	k := g.k
	for i := range g.parent {
		g.parent[i] = i
	}
	for cell, child := range plan {
		inside := &below[child]
		for from := range 4 {
			for to := from + 1; to < 4; to++ {
				if inside[from][to] != unreachable {
					g.union(cell*4+from, cell*4+to)
				}
			}
		}
		if c := cell % k; c+1 < k {
			g.union(cell*4+east, (cell+1)*4+west)
		}
		if cell+k < k*k {
			g.union(cell*4+south, (cell+k)*4+north)
		}
	}
	// Per component: how many outer doorways, and whether one is off the middle. The counters
	// are indexed by the component's root; the second loop reads and resets them.
	for _, w := range g.wall {
		root := g.find(w.node)
		g.outer[root]++
		g.offMiddle[root] = g.offMiddle[root] || !w.middle
	}
	bad := false
	for _, w := range g.wall {
		root := g.find(w.node)
		bad = bad || g.outer[root] > 1 && g.offMiddle[root]
		g.outer[root], g.offMiddle[root] = 0, false
	}
	return bad
}

func (g *blockGraph) find(x int) int {
	for g.parent[x] != x {
		g.parent[x] = g.parent[g.parent[x]]
		x = g.parent[x]
	}
	return x
}

func (g *blockGraph) union(a, b int) { g.parent[g.find(a)] = g.find(b) }

type item struct{ dist, node int }

// nodeHeap is a binary min-heap by distance. container/heap would box every item in an interface
// (one allocation per push): the optimised version then took 18.2 ms instead of 10.5 ms.
type nodeHeap []item

func (h *nodeHeap) push(it item) {
	*h = append(*h, it)
	a := *h
	for i := len(a) - 1; i > 0; {
		p := (i - 1) / 2
		if a[p].dist <= a[i].dist {
			break
		}
		a[p], a[i] = a[i], a[p]
		i = p
	}
}

func (h *nodeHeap) pop() item {
	a := *h
	top := a[0]
	last := len(a) - 1
	a[0] = a[last]
	a = a[:last]
	for i := 0; ; {
		l, small := 2*i+1, i
		if l < len(a) && a[l].dist < a[small].dist {
			small = l
		}
		if l+1 < len(a) && a[l+1].dist < a[small].dist {
			small = l + 1
		}
		if small == i {
			break
		}
		a[i], a[small] = a[small], a[i]
		i = small
	}
	*h = a
	return top
}

// solve is naive with less work: only the blocks room T uses, one scratch graph for all, and
// Dijkstra only between middle doorways that the side-door check's union-find already found
// connected, from three of them (distances are symmetric), stopping once the targets are settled.
func solve(input string, n int) (int, error) {
	s, err := parse(input)
	if err != nil {
		return 0, err
	}
	// need[L][r]: room T's block at level n+1 contains room r's block at level L.
	need := make([][]bool, n+2)
	need[n+1] = make([]bool, len(s.plans))
	need[n+1][s.root] = true
	for l := n + 1; l > 0; l-- {
		need[l-1] = make([]bool, len(s.plans))
		for r, plan := range s.plans {
			if need[l][r] {
				for _, child := range plan {
					need[l-1][child] = true
				}
			}
		}
	}
	cur := level{doors: make([]doors, len(s.floors)), bad: make([]bool, len(s.floors))}
	for r, floor := range s.floors {
		if need[0][r] {
			cur.doors[r] = roomDoors(floor)
		}
	}
	next := level{doors: make([]doors, len(s.plans)), bad: make([]bool, len(s.plans))}
	g := newBlockGraph(s.k)
	for l := 1; l <= n+1; l++ {
		for r, plan := range s.plans {
			if need[l][r] {
				next.doors[r], next.bad[r], err = combineConnected(s.k, plan, cur, g)
				if err != nil {
					return 0, err
				}
			}
		}
		cur, next = next, cur
	}
	return answer(cur.doors[s.root], cur.bad[s.root])
}

// combineConnected is combine with Dijkstra only where the union-find says there is a path.
func combineConnected(k int, plan []int, below level, g *blockGraph) (doors, bool, error) {
	var d doors
	if g.unusable(plan, below) {
		return d, true, nil
	}
	m := k / 2
	var node, root [4]int
	for side := range 4 {
		r, c := wallCell(side, m, k)
		node[side] = (r*k+c)*4 + side
		root[side] = g.find(node[side])
	}
	var targets [3]int
	for from := range 4 {
		d[from][from] = 0
		t := targets[:0]
		for to := from + 1; to < 4; to++ {
			d[from][to], d[to][from] = unreachable, unreachable
			if root[to] == root[from] {
				t = append(t, node[to])
			}
		}
		if len(t) == 0 {
			continue
		}
		if err := g.dijkstra(plan, below.doors, node[from], t); err != nil {
			return d, false, err
		}
		for to := from + 1; to < 4; to++ {
			if root[to] == root[from] {
				d[from][to], d[to][from] = g.dist[node[to]], g.dist[node[to]]
			}
		}
	}
	return d, false, nil
}

// maxCells bounds bruteForce's floor plan (one byte per cell, plus the BFS frontier).
const maxCells = 1 << 24

// bruteForce is the literal first version: expand room T n times, deploy every room in mundane
// mode and walk the resulting floor plan (side k^(n+2)) by BFS from every open cell of the left
// column until one of the right column. Only small n fit (errTooLarge otherwise).
func bruteForce(input string, n int) (int, error) {
	s, err := parse(input)
	if err != nil {
		return 0, err
	}
	k := s.k
	rooms := 1 // rooms per side of the expanded map: k^(n+1)
	for range n + 1 {
		if rooms > maxCells/k {
			return 0, errTooLarge
		}
		rooms *= k
	}
	side := rooms * k
	if side > maxCells/side {
		return 0, errTooLarge
	}
	open := make([]bool, side*side)
	for y := range rooms {
		for x := range rooms {
			r, p := s.root, rooms/k
			for range n + 1 { // one base-k digit per level, the outermost first
				r = s.plans[r][(y/p%k)*k+x/p%k]
				p /= k
			}
			for i, row := range s.floors[r] {
				for j := range k {
					open[(y*k+i)*side+x*k+j] = row[j] == '.'
				}
			}
		}
	}
	var frontier, next []int
	for y := range side {
		if open[y*side] {
			frontier = append(frontier, y*side)
			open[y*side] = false // visited
		}
	}
	for steps := 0; len(frontier) > 0; steps++ {
		next = next[:0]
		for _, cell := range frontier {
			y, x := cell/side, cell%side
			if x == side-1 {
				return steps, nil
			}
			for dir := range 4 {
				ny, nx := y+dRow[dir], x+dCol[dir]
				if ny >= 0 && ny < side && nx >= 0 && nx < side && open[ny*side+nx] {
					open[ny*side+nx] = false
					next = append(next, ny*side+nx)
				}
			}
		}
		frontier, next = next, frontier
	}
	return 0, aoc.ErrNoAnswer
}
