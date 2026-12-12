// Package day03 solves Day 3: Foggy Forest. The input is a map of trees (#) and ground (.):
// count the squares whose four corners are trees, first only axis-aligned ones (part one), then
// at any rotation (part two). Notes and measurements: docs/day03.md.
package day03

import (
	"math"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne counts the axis-aligned squares: the squares whose top side p→q is level (see
// squares). O(Σ k²) for k trees per row instead of trying every corner and size.
func PartOne(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	return m.squares(0), nil
}

// PartTwo counts the squares at any rotation (see squares). O(T²) for T trees in the worst case,
// far fewer pairs in practice.
func PartTwo(input string) (int, error) {
	m, err := parse(input)
	if err != nil {
		return 0, err
	}
	return m.squares(m.height), nil
}

// squares counts the squares whose side p→q drops by at most maxDrop rows. Every square has
// exactly one side p→q pointing right and not up, i.e. with dc > 0 and dr ≥ 0, whose square
// lies on its lower-left side (the other corners are p and q moved by (dc, −dr)); the
// axis-aligned squares are those with dr = 0. So for every tree p we try the trees q to its
// lower right and look the other two corners up in the grid. Only the q whose corners stay on the
// map are visited: rows p.r … p.r+p.c (the corner p.c−dr must not go left of column 0) and in
// row r the columns p.c+1 … p.c+(height−1−r) (the corner r+dc must not go below the map). The
// prefix count gives these trees as one slice of m.trees, and the lookups need no bounds checks.
func (m *forest) squares(maxDrop int) int {
	count, w := 0, m.width
	for _, p := range m.trees {
		for r := p.r; r <= min(p.r+maxDrop, p.r+p.c, m.height-1); r++ {
			dr, last := r-p.r, min(p.c+m.height-1-r, w-1)
			for _, q := range m.trees[m.before[r*w+p.c+1]:m.before[r*w+last+1]] {
				dc := q.c - p.c
				if m.grid[(p.r+dc)*w+p.c-dr] && m.grid[(r+dc)*w+q.c-dr] {
					count++
				}
			}
		}
	}
	return count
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
	trees         []point // row-major
	// before[i] is the number of trees in the first i cells (row-major), so the trees between
	// cells i and j−1 are m.trees[before[i]:before[j]]. It has width·height+1 entries; int32
	// halves it, which parse (and so part one) pays for.
	before []int32
}

// tree reports whether (r, c) is on the map and has a tree.
func (m *forest) tree(r, c int) bool {
	return r >= 0 && r < m.height && c >= 0 && c < m.width && m.grid[r*m.width+c]
}

// parse reads the rows of # and . (strings.Fields: \r\n and surrounding whitespace need no
// care). All rows must be equally long. An empty input has no answer; a map without trees
// has 0 squares. The trees are counted first, so that the tree list is allocated once instead of
// growing row by row, and so that more than MaxInt32 trees (which the int32 prefix count could
// not hold) are refused.
func parse(input string) (*forest, error) {
	lines := strings.Fields(input)
	if len(lines) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	w, h, n := len(lines[0]), len(lines), strings.Count(input, "#")
	if n > math.MaxInt32 {
		return nil, aoc.Unsupportedf("%d trees do not fit the int32 prefix count", n)
	}
	m := &forest{
		width:  w,
		height: h,
		grid:   make([]bool, w*h),
		trees:  make([]point, 0, n),
		before: make([]int32, w*h+1),
	}
	for r, line := range lines {
		if len(line) != w {
			return nil, aoc.Inputf("row %d has %d cells, row 1 has %d", r+1, len(line), w)
		}
		for c := range len(line) {
			switch line[c] {
			case '#':
				m.grid[r*w+c] = true
				m.trees = append(m.trees, point{r, c})
			case '.':
			default:
				return nil, aoc.Inputf("row %d: %q is neither # nor .", r+1, line[c])
			}
			m.before[r*w+c+1] = int32(len(m.trees))
		}
	}
	return m, nil
}
