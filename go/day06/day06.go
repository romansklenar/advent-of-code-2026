// Package day06 solves Day 6: Obscured Airfield. The input lists which lights of a square grid are
// wired to which: the ID of the light in the middle of the grid (part one), and the coordinates of
// light 2026 once lights 1, 2 and 3 are pinned to given coordinates (part two). Notes and
// measurements: docs/day06.md.
package day06

import (
	"fmt"
	"maps"
	"slices"
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// anchor pins one light to plane coordinates.
type anchor struct{ id, x, y int }

// realAnchors and realTarget are part two's parameters for the real input (from the statement;
// the example uses other anchors, see the tests).
var realAnchors = [3]anchor{{1, 47, 30}, {2, 29, 59}, {3, 56, 35}}

const realTarget = 2026

// PartOne is the ID of the middle light, from the row-by-row embedding.
func PartOne(input string) (int, error) { return middle(input, embed) }

// PartTwo is "x,y" of light 2026 with lights 1, 2 and 3 at the statement's coordinates.
func PartTwo(input string) (string, error) {
	return locate(input, embed, realAnchors, realTarget)
}

// PartOneNaive is the first straightforward version: map-based graph, grid coordinates from
// breadth-first distances to two corners on one side.
func PartOneNaive(input string) (int, error) { return middle(input, embedNaive) }

// PartTwoNaive is part two on the naive embedding.
func PartTwoNaive(input string) (string, error) {
	return locate(input, embedNaive, realAnchors, realTarget)
}

// An embedder turns the input into a verified grid: embed (optimised) or embedNaive. The two
// versions of each part differ only in it.
type embedder func(input string) (embedding, error)

// cell is a grid position (row, column).
type cell struct{ r, c int }

// adjacent reports whether two cells are orthogonal neighbours.
func adjacent(a, b cell) bool {
	dr, dc := a.r-b.r, a.c-b.c
	return dr*dr+dc*dc == 1
}

// embedding is a verified grid: the side n and the cell of every light.
type embedding struct {
	n    int
	cell func(id int) (cell, bool)
	ids  func(cell) int
}

func middle(input string, embedWith embedder) (int, error) {
	e, err := embedWith(input)
	if err != nil {
		return 0, err
	}
	if e.n%2 == 0 {
		return 0, aoc.ErrNoAnswer // an even side has no middle light
	}
	return e.ids(cell{e.n / 2, e.n / 2}), nil
}

// locate is the plane point "x,y" of the target light, given three anchors.
func locate(input string, embedWith embedder, anchors [3]anchor, target int) (string, error) {
	e, err := embedWith(input)
	if err != nil {
		return "", err
	}
	return place(e, anchors, target)
}

// place maps the target light to the plane. The lights are one unit apart, so the grid lands on
// the plane by one of the 8 turns and flips of the square (orient) and a shift: an orientation
// fits when it moves every anchor by the same shift. The answer is the target's landing point if
// every fitting orientation agrees on it; no fit, or two that disagree (anchors in a line), is
// aoc.ErrNoAnswer.
func place(e embedding, anchors [3]anchor, target int) (string, error) {
	var from [3]point
	for i, a := range anchors {
		c, ok := e.cell(a.id)
		if !ok {
			return "", aoc.ErrNoAnswer
		}
		from[i] = point{c.c, c.r}
	}
	t, ok := e.cell(target)
	if !ok {
		return "", aoc.ErrNoAnswer
	}
	var found *point
	for k := range 8 {
		first := orient(k, from[0])
		dx, dy := anchors[0].x-first.x, anchors[0].y-first.y
		fits := true
		for j := 1; j < 3; j++ {
			p := orient(k, from[j])
			fits = fits && p.x+dx == anchors[j].x && p.y+dy == anchors[j].y
		}
		if !fits {
			continue
		}
		p := orient(k, point{t.c, t.r})
		at := point{p.x + dx, p.y + dy}
		if found != nil && *found != at {
			return "", aoc.ErrNoAnswer // two orientations fit and disagree
		}
		found = &at
	}
	if found == nil {
		return "", aoc.ErrNoAnswer // no orientation fits
	}
	return fmt.Sprintf("%d,%d", found.x, found.y), nil
}

// point is a plane point (x, y), or a grid cell as (column, row).
type point struct{ x, y int }

// orient applies one of the 8 turns and flips of the square to p: bit 2 swaps the axes, bits 0
// and 1 negate x and y.
func orient(k int, p point) point {
	if k&4 != 0 {
		p = point{p.y, p.x}
	}
	if k&1 != 0 {
		p.x = -p.x
	}
	if k&2 != 0 {
		p.y = -p.y
	}
	return p
}

// graph is the wiring with lights numbered 0..len(ids)-1 in order of appearance: ids maps back to
// the input's IDs, adj holds each light's neighbours (deduplicated).
type graph struct {
	ids   []int
	index map[int]int
	adj   []wires
	edges int
}

// wires are a light's neighbours. A grid light has at most four, so they live in a fixed array
// instead of a slice per light.
type wires struct {
	n  int
	to [4]int
}

func (w *wires) list() []int { return w.to[:w.n] }

// parse reads `ID-ID,ID,...` lines. A wire listed from both ends counts once; a light wired to
// itself, an empty list or a non-numeric ID is malformed.
func parse(input string) (*graph, error) {
	// A starting capacity only: real inputs have more lights than lines (some lights appear only
	// as neighbours), so the map and slices grow past it.
	lines := strings.Count(input, "\n") + 1
	g := &graph{index: make(map[int]int, lines), ids: make([]int, 0, lines), adj: make([]wires, 0, lines)}
	node := func(field string) (int, error) {
		id, err := lightID(field)
		if err != nil {
			return 0, err
		}
		i, ok := g.index[id]
		if !ok {
			i = len(g.ids)
			g.index[id] = i
			g.ids = append(g.ids, id)
			g.adj = append(g.adj, wires{})
		}
		return i, nil
	}
	for line := range strings.FieldsSeq(input) {
		head, list, ok := strings.Cut(line, "-")
		if !ok || list == "" {
			return nil, aoc.Inputf("not a wiring line: %q", line)
		}
		a, err := node(head)
		if err != nil {
			return nil, err
		}
		for field := range strings.SplitSeq(list, ",") {
			b, err := node(field)
			if err != nil {
				return nil, err
			}
			if a == b {
				return nil, aoc.Inputf("light %d wired to itself", g.ids[a])
			}
			if slices.Contains(g.adj[a].list(), b) {
				continue
			}
			if g.adj[a].n == 4 || g.adj[b].n == 4 {
				return nil, notAGrid() // a fifth wire
			}
			g.adj[a].to[g.adj[a].n] = b
			g.adj[a].n++
			g.adj[b].to[g.adj[b].n] = a
			g.adj[b].n++
			g.edges++
		}
	}
	if len(g.ids) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	return g, nil
}

// side is the n of an n×n grid with the given number of lights and wires, or an error.
func side(lights, wires int) (int, error) {
	n := 1
	for n*n < lights {
		n++
	}
	if n*n != lights || wires != 2*n*(n-1) {
		return 0, aoc.Inputf("%d lights and %d wires are not a square grid", lights, wires)
	}
	return n, nil
}

// embed parses the wiring and lays it out row by row (graph.layout).
func embed(input string) (embedding, error) {
	g, err := parse(input)
	if err != nil {
		return embedding{}, err
	}
	return g.layout()
}

// layout lays the grid out row by row. Row 0 runs along an edge from a corner (a light with two
// wires): each next light is the first unplaced neighbour with at most three wires. Every later
// light is the first unplaced neighbour of the light above it; in a grid that neighbour is the
// only one, and the final check that every wire joins adjacent cells rejects any wiring where the
// choice mattered. O(lights), then verified.
func (g *graph) layout() (embedding, error) {
	n, err := side(len(g.ids), g.edges)
	if err != nil {
		return embedding{}, err
	}
	at := make([]int, n*n) // light index at r*n + c
	placed := make([]bool, n*n)
	corner := slices.IndexFunc(g.adj, func(w wires) bool { return w.n == 2 })
	if corner < 0 {
		return embedding{}, notAGrid()
	}
	put := func(pos, light int) {
		at[pos] = light
		placed[light] = true
	}
	put(0, corner)
	unplaced := func(light int, maxWires int) int {
		for _, nb := range g.adj[light].list() {
			if !placed[nb] && g.adj[nb].n <= maxWires {
				return nb
			}
		}
		return -1
	}
	for c := 1; c < n; c++ {
		next := unplaced(at[c-1], 3)
		if next < 0 {
			return embedding{}, notAGrid()
		}
		put(c, next)
	}
	for pos := n; pos < n*n; pos++ {
		next := unplaced(at[pos-n], 4)
		if next < 0 {
			return embedding{}, notAGrid()
		}
		put(pos, next)
	}
	where := make([]int, n*n) // position of each light
	for pos, light := range at {
		where[light] = pos
	}
	for a := range g.adj {
		for _, b := range g.adj[a].list() {
			if !adjacent(cellAt(where[a], n), cellAt(where[b], n)) {
				return embedding{}, notAGrid()
			}
		}
	}
	return embedding{
		n: n,
		cell: func(id int) (cell, bool) {
			i, ok := g.index[id]
			return cellAt(where[i], n), ok
		},
		ids: func(c cell) int { return g.ids[at[c.r*n+c.c]] },
	}, nil
}

// cellAt is the cell of position pos = r*n + c.
func cellAt(pos, n int) cell { return cell{pos / n, pos % n} }

func notAGrid() error { return aoc.Inputf("the wiring is not a square grid") }

// embedNaive parses into a map of neighbour sets, finds a corner c0 (two wires, smallest ID) and
// a corner c1 at distance n-1 from it (smallest ID again). A light at row r, column c is r + c
// steps from c0 and r + (n-1-c) from c1, which gives r and c from two breadth-first searches.
func embedNaive(input string) (embedding, error) {
	adj := map[int]map[int]bool{}
	for line := range strings.FieldsSeq(input) {
		head, list, ok := strings.Cut(line, "-")
		if !ok || list == "" {
			return embedding{}, aoc.Inputf("not a wiring line: %q", line)
		}
		a, err := lightID(head)
		if err != nil {
			return embedding{}, err
		}
		for _, field := range strings.Split(list, ",") {
			b, err := lightID(field)
			if err != nil {
				return embedding{}, err
			}
			if a == b {
				return embedding{}, aoc.Inputf("light %d wired to itself", a)
			}
			for _, pair := range [][2]int{{a, b}, {b, a}} {
				if adj[pair[0]] == nil {
					adj[pair[0]] = map[int]bool{}
				}
				adj[pair[0]][pair[1]] = true
			}
		}
	}
	if len(adj) == 0 {
		return embedding{}, aoc.ErrNoAnswer
	}
	wires := 0
	for _, nbs := range adj {
		wires += len(nbs)
	}
	n, err := side(len(adj), wires/2)
	if err != nil {
		return embedding{}, err
	}
	ids := slices.Sorted(maps.Keys(adj))
	c0 := -1
	for _, id := range ids {
		if len(adj[id]) == 2 {
			c0 = id
			break
		}
	}
	if c0 < 0 {
		return embedding{}, notAGrid()
	}
	d0 := distances(adj, c0)
	c1 := -1
	for _, id := range ids {
		if len(adj[id]) == 2 && d0[id] == n-1 && id != c0 {
			c1 = id
			break
		}
	}
	if c1 < 0 || len(d0) != len(adj) {
		return embedding{}, notAGrid()
	}
	d1 := distances(adj, c1)
	cells := map[int]cell{}
	lights := map[cell]int{}
	for _, id := range ids {
		twoR := d0[id] + d1[id] - (n - 1)
		twoC := d0[id] - d1[id] + (n - 1)
		c := cell{twoR / 2, twoC / 2}
		if twoR%2 != 0 || twoC%2 != 0 || c.r < 0 || c.r >= n || c.c < 0 || c.c >= n {
			return embedding{}, notAGrid()
		}
		if _, taken := lights[c]; taken {
			return embedding{}, notAGrid()
		}
		cells[id], lights[c] = c, id
	}
	for a, nbs := range adj {
		for b := range nbs {
			if !adjacent(cells[a], cells[b]) {
				return embedding{}, notAGrid()
			}
		}
	}
	return embedding{
		n: n,
		cell: func(id int) (cell, bool) {
			c, ok := cells[id]
			return c, ok
		},
		ids: func(c cell) int { return lights[c] },
	}, nil
}

// lightID parses a non-negative ID written without a sign (Atoi accepts "+5"; an empty field
// already fails Atoi, so field[0] is safe after the error check).
func lightID(field string) (int, error) {
	id, err := strconv.Atoi(field)
	if err != nil || id < 0 || field[0] == '+' {
		return 0, aoc.Inputf("not a light ID: %q", field)
	}
	return id, nil
}

// distances is a breadth-first search: the number of wires from start to every reachable light.
func distances(adj map[int]map[int]bool, start int) map[int]int {
	dist := map[int]int{start: 0}
	queue := []int{start}
	for len(queue) > 0 {
		light := queue[0]
		queue = queue[1:]
		for nb := range adj[light] {
			if _, seen := dist[nb]; !seen {
				dist[nb] = dist[light] + 1
				queue = append(queue, nb)
			}
		}
	}
	return dist
}
