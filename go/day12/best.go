package day12

import (
	"slices"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The best variant: the port's fastest solution, the optimised code from before the shared
// reference (docs/day12.md, "Best variant"). The same level-by-level doorway distances as PartOne,
// but floor plans are measured by BFS, and Dijkstra runs only between middle doorways that the
// side-door check's union-find already found connected, stopping once its targets are settled.
// Its input contract is the narrower one of that time: every floor plan has exactly one opening
// per outer wall, in the middle (otherwise aoc.ErrInput), and a block with a passable doorway
// off the middle fails the answer only if room T uses it.

// PartOneBest returns the fewest steps across the workshop.
func PartOneBest(input string) (int, error) { return bestSolve(input, expansions) }

// bestCheckFloors wants exactly one opening per outer wall of every floor plan, in its middle.
func bestCheckFloors(s *schematic) error {
	k := s.k
	for r, floor := range s.floors {
		for side := range 4 {
			var open []int
			for i := range k {
				row, col := wallCell(side, i, k)
				if floor[row][col] == '.' {
					open = append(open, i)
				}
			}
			if !slices.Equal(open, []int{k / 2}) {
				return aoc.Inputf("floor plan %d: wall %d has openings at %v, want only the middle %d",
					r, side, open, k/2)
			}
		}
	}
	return nil
}

// bestSolve is naive with less work: only the blocks room T uses, one scratch graph for all, and
// Dijkstra only between middle doorways that the side-door check's union-find already found
// connected, from three of them (distances are symmetric), stopping once the targets are settled.
func bestSolve(input string, n int) (int, error) {
	s, err := parse(input)
	if err != nil {
		return 0, err
	}
	if err := bestCheckFloors(s); err != nil {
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
				next.doors[r], next.bad[r], err = bestCombineConnected(s.k, plan, cur, g)
				if err != nil {
					return 0, err
				}
			}
		}
		cur, next = next, cur
	}
	return answer(cur.doors[s.root], cur.bad[s.root])
}

// bestCombineConnected is combine with Dijkstra only where the union-find says there is a path.
func bestCombineConnected(k int, plan []int, below level, g *blockGraph) (doors, bool, error) {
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
		if err := g.bestDijkstra(plan, below.doors, node[from], t); err != nil {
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

// bestDijkstra measures from start over the block's doorway graph into g.dist and stops once all
// targets are settled (they must be reachable).
func (g *blockGraph) bestDijkstra(plan []int, below []doors, start int, targets []int) error {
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
