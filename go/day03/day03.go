// Package day03 solves Day 3: Foggy Forest. The input is a map of trees (#) and ground (.):
// count the squares whose four corners are trees, first only axis-aligned ones (part one), then
// at any rotation (part two). Notes and measurements: docs/day03.md.
package day03

import (
	"slices"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne counts the axis-aligned squares. Two trees in the same row, s apart, are the top side
// of a square exactly when the row s lower has trees in the same two columns: O(Σ k²) for k trees
// per row instead of trying every corner and size.
func PartOne(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	count := 0
	for r, cols := range m.rows {
		for i, a := range cols {
			for _, b := range cols[i+1:] {
				if m.tree(r+b-a, a) && m.tree(r+b-a, b) {
					count++
				}
			}
		}
	}
	return count, nil
}

// PartTwo counts the squares at any rotation. Every square has exactly one side p→q pointing
// right and not up, i.e. with dc > 0 and dr ≥ 0, whose square lies on its lower-left side (the
// other corners are p and q moved by (dc, −dr)). So for every tree p we try the trees q to its
// lower right and look the other two corners up in the grid. Only the q whose corners stay on the
// map are visited: rows p.r … p.r+p.c (the corner p.c−dr must not go left of column 0) and in
// row r the columns p.c+1 … p.c+(height−1−r) (the corner r+dc must not go below the map). So the
// lookups need no bounds checks. O(T²) for T trees in the worst case, far fewer pairs in practice.
func PartTwo(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	count, w := 0, m.width
	for _, p := range m.trees {
		for r := p.r; r <= min(p.r+p.c, m.height-1); r++ {
			dr, maxC := r-p.r, p.c+m.height-1-r
			cols := m.rows[r]
			i, _ := slices.BinarySearch(cols, p.c+1)
			for _, c := range cols[i:] {
				if c > maxC {
					break
				}
				dc := c - p.c
				if m.grid[(p.r+dc)*w+p.c-dr] && m.grid[(r+dc)*w+c-dr] {
					count++
				}
			}
		}
	}
	return count, nil
}

// PartOneNaive is the first straightforward version: every top-left cell and every size, check
// the four corners. O(H·W·min(H, W)).
func PartOneNaive(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	count := 0
	for r := range m.height {
		for c := range m.width {
			for s := 1; r+s < m.height && c+s < m.width; s++ {
				if m.tree(r, c) && m.tree(r, c+s) && m.tree(r+s, c) && m.tree(r+s, c+s) {
					count++
				}
			}
		}
	}
	return count, nil
}

// PartTwoNaive tries every ordered pair of trees as a side p→q, takes the two corners on its
// right-hand turn from a set of trees, and divides by 4 because each square is found once per
// side. O(T²) map lookups.
func PartTwoNaive(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	set := make(map[point]bool, len(m.trees))
	for _, p := range m.trees {
		set[p] = true
	}
	count := 0
	for _, p := range m.trees {
		for _, q := range m.trees {
			if p == q {
				continue
			}
			dr, dc := q.r-p.r, q.c-p.c
			if set[point{p.r + dc, p.c - dr}] && set[point{q.r + dc, q.c - dr}] {
				count++
			}
		}
	}
	return count / 4, nil
}

type point struct{ r, c int }

type forest struct {
	width, height int
	grid          []bool  // row-major, true for a tree
	rows          [][]int // the tree columns of each row, ascending
	trees         []point // row-major
}

// tree reports whether (r, c) is on the map and has a tree.
func (m *forest) tree(r, c int) bool {
	return r >= 0 && r < m.height && c >= 0 && c < m.width && m.grid[r*m.width+c]
}

// parse reads the rows of # and . (strings.Fields: \r\n and surrounding whitespace need no
// care). All rows must be equally long. An empty input has no answer; a map without trees
// has 0 squares. The trees are counted first, so that the tree list and the per-row column
// lists (sub-slices of one array) are allocated once instead of growing row by row.
func parse(input string) (*forest, error) {
	lines := strings.Fields(input)
	if len(lines) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	n := strings.Count(input, "#")
	m := &forest{
		width:  len(lines[0]),
		height: len(lines),
		rows:   make([][]int, len(lines)),
		trees:  make([]point, 0, n),
	}
	m.grid = make([]bool, m.width*m.height)
	cols := make([]int, 0, n)
	for r, line := range lines {
		start := len(cols)
		if len(line) != m.width {
			return nil, aoc.Inputf("row %d has %d cells, row 1 has %d", r+1, len(line), m.width)
		}
		for c := range len(line) {
			switch line[c] {
			case '#':
				m.grid[r*m.width+c] = true
				cols = append(cols, c)
				m.trees = append(m.trees, point{r, c})
			case '.':
			default:
				return nil, aoc.Inputf("row %d: %q is neither # nor .", r+1, line[c])
			}
		}
		m.rows[r] = cols[start:len(cols):len(cols)]
	}
	return m, nil
}
