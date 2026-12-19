// Package day07 solves Day 7: Lava Flows. Lines place named locations at coordinates, at an
// offset from another location, or halfway between two others: the coordinates of SHOVEL (part
// one) and of X (part two). Notes and measurements: docs/day07.md.
package day07

import (
	"fmt"
	"maps"
	"math"
	"math/big"
	"slices"
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne is "x,y" of SHOVEL.
func PartOne(input string) (string, error) { return locate(input, "SHOVEL") }

// PartTwo is "x,y" of X.
func PartTwo(input string) (string, error) { return locate(input, "X") }

// PartOneNaive is the first straightforward version (see naive).
func PartOneNaive(input string) (string, error) { return naive(input, "SHOVEL") }

// PartTwoNaive is PartOneNaive for X.
func PartTwoNaive(input string) (string, error) { return naive(input, "X") }

// An instruction is one linear equation per axis: Σ coef·location = rhs. "Z is between X and Y" is
// 2Z − X − Y = 0, "Y is dx,dy from X" is Y − X = (dx, dy), "X is at x,y" is X = (x, y). A name may
// be described several times (each line is one more equation) and may refer to itself.
type equation struct {
	n      int
	all    [3]term // at most three names per line, no slice to allocate
	rx, ry int
}

type term struct {
	name string
	coef int
}

func (eq *equation) terms() []term { return eq.all[:eq.n] }

// parse reads every line into an equation, merging repeated names ("A is between A and B" is
// A − B = 0).
func parse(input string) ([]equation, error) {
	eqs := make([]equation, 0, strings.Count(input, "\n")+1)
	for line := range strings.Lines(input) {
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		eq, err := parseLine(line)
		if err != nil {
			return nil, err
		}
		eqs = append(eqs, eq)
	}
	if len(eqs) == 0 {
		return nil, aoc.ErrNoAnswer
	}
	return eqs, nil
}

func parseLine(line string) (equation, error) {
	f := strings.Fields(line)
	bad := func() error { return aoc.Inputf("not an instruction: %q", line) }
	if len(f) < 4 || f[1] != "is" || !isName(f[0]) {
		return equation{}, bad()
	}
	var eq equation
	switch {
	case len(f) == 4 && f[2] == "at":
		x, y, ok := pair(f[3])
		if !ok {
			return equation{}, bad()
		}
		eq = equation{rx: x, ry: y}
		eq.add(f[0], 1)
	case len(f) == 5 && f[3] == "from" && isName(f[4]):
		dx, dy, ok := pair(f[2])
		if !ok {
			return equation{}, bad()
		}
		eq = equation{rx: dx, ry: dy}
		eq.add(f[0], 1)
		eq.add(f[4], -1)
	case len(f) == 6 && f[2] == "between" && f[4] == "and" && isName(f[3]) && isName(f[5]):
		eq.add(f[0], 2)
		eq.add(f[3], -1)
		eq.add(f[5], -1)
	default:
		return equation{}, bad()
	}
	return eq, nil
}

// add adds coef·name to the equation, merging a name that is already there (and dropping it
// when the coefficients cancel).
func (eq *equation) add(name string, coef int) {
	for i := range eq.n {
		if eq.all[i].name == name {
			eq.all[i].coef += coef
			if eq.all[i].coef == 0 {
				eq.n--
				eq.all[i] = eq.all[eq.n]
			}
			return
		}
	}
	eq.all[eq.n] = term{name, coef}
	eq.n++
}

// isName: one or more capital letters.
func isName(s string) bool {
	for i := range len(s) {
		if s[i] < 'A' || s[i] > 'Z' {
			return false
		}
	}
	return s != ""
}

// pair parses "x,y"; the coordinates may carry a sign.
func pair(s string) (x, y int, ok bool) {
	xs, ys, found := strings.Cut(s, ",")
	if !found {
		return 0, 0, false
	}
	x, err1 := strconv.Atoi(xs)
	y, err2 := strconv.Atoi(ys)
	return x, y, err1 == nil && err2 == nil
}

// naive is Gauss–Jordan elimination with math/big rationals over rows keyed by name: exact, so it
// stays as the test oracle for the int64 reference (which reports an overflow instead). Each
// equation is first reduced by the pivot rows found so far; if nothing is left it must read 0 = 0
// (otherwise the instructions contradict each other), else one of its names becomes a new pivot
// and is eliminated from every other pivot row. At the end each pivot row reads
// pivot + Σ c·free = rhs, so a name is determined exactly when it is a pivot whose row has no free
// names left. (Every solution of the system then gives it the same value.)
func naive(input, target string) (string, error) {
	eqs, err := parse(input)
	if err != nil {
		return "", err
	}
	type row struct {
		coef   map[string]*big.Rat
		rx, ry *big.Rat
	}
	pivots := map[string]*row{}
	// subtract sets r -= k·p.
	subtract := func(r, p *row, k *big.Rat) {
		for name, c := range p.coef {
			v, ok := r.coef[name]
			if !ok {
				v = new(big.Rat)
				r.coef[name] = v
			}
			v.Sub(v, new(big.Rat).Mul(k, c))
			if v.Sign() == 0 {
				delete(r.coef, name)
			}
		}
		r.rx.Sub(r.rx, new(big.Rat).Mul(k, p.rx))
		r.ry.Sub(r.ry, new(big.Rat).Mul(k, p.ry))
	}
	for _, eq := range eqs {
		r := &row{coef: map[string]*big.Rat{}, rx: big.NewRat(int64(eq.rx), 1), ry: big.NewRat(int64(eq.ry), 1)}
		for _, t := range eq.terms() {
			r.coef[t.name] = big.NewRat(int64(t.coef), 1)
		}
		for name, p := range pivots {
			if c, ok := r.coef[name]; ok {
				subtract(r, p, new(big.Rat).Set(c))
			}
		}
		if len(r.coef) == 0 {
			if r.rx.Sign() != 0 || r.ry.Sign() != 0 {
				return "", aoc.Inputf("the instructions contradict each other")
			}
			continue
		}
		pivot := slices.Min(slices.Collect(maps.Keys(r.coef)))
		inv := new(big.Rat).Inv(r.coef[pivot])
		for _, c := range r.coef {
			c.Mul(c, inv)
		}
		r.rx.Mul(r.rx, inv)
		r.ry.Mul(r.ry, inv)
		for _, p := range pivots {
			if c, ok := p.coef[pivot]; ok {
				subtract(p, r, new(big.Rat).Set(c))
			}
		}
		pivots[pivot] = r
	}
	r, ok := pivots[target]
	if !ok || len(r.coef) != 1 {
		return "", aoc.ErrNoAnswer // never mentioned, or free to move
	}
	return point(r.rx, r.ry)
}

// point formats integer coordinates as "x,y"; a location halfway between integer points has no
// answer.
func point(x, y *big.Rat) (string, error) {
	if !x.IsInt() || !y.IsInt() {
		return "", aoc.ErrNoAnswer
	}
	return fmt.Sprintf("%s,%s", x.Num(), y.Num()), nil
}

// locate is the reference: elimination with lazy back-substitution (the scheme of the Ruby port,
// shared by every port). Names are interned to columns; each pivot row is a short list of
// (column, fraction) terms in insertion order, so the work never depends on map order.
//
//   - Forward: every new equation has all existing pivots substituted (substitutePivots), then
//     a name with coefficient ±1 becomes its pivot if there is one (dividing by ±1 keeps integers
//     integers), and the row is scaled so that coefficient is 1. Earlier rows are not touched.
//   - An equation that reduces to 0 = 0 adds nothing; 0 = something else is a contradiction.
//   - At the end only the target's row is brought up to date. A row mentions only names that
//     were free when it was added; those that became pivots later are substituted from their own
//     rows, which are first brought up to date in place, so every row is updated at most once.
//
// The fractions are checked int64 pairs: an overflow is aoc.ErrOverflow (unsupported).
func locate(input, target string) (string, error) {
	eqs, err := parse(input)
	if err != nil {
		return "", err
	}
	index := map[string]int{}
	rows := []*row{} // column -> its pivot row, nil while the name is free
	for _, eq := range eqs {
		r := &row{terms: make([]entry, 0, eq.n), x: frac{eq.rx, 1}, y: frac{eq.ry, 1}}
		for _, t := range eq.terms() {
			col, ok := index[t.name]
			if !ok {
				col = len(rows)
				index[t.name] = col
				rows = append(rows, nil)
			}
			r.terms = append(r.terms, entry{col, frac{t.coef, 1}})
		}
		if err := substitutePivots(r, rows, -1); err != nil {
			return "", err
		}
		if len(r.terms) == 0 {
			if r.x.n != 0 || r.y.n != 0 {
				return "", aoc.Inputf("the instructions contradict each other")
			}
			continue
		}
		pivot, err := r.makePivot()
		if err != nil {
			return "", err
		}
		rows[pivot] = r
	}
	col, ok := index[target]
	if !ok || rows[col] == nil {
		return "", aoc.ErrNoAnswer // never mentioned, or free to move
	}
	r := rows[col]
	if err := substitutePivots(r, rows, col); err != nil {
		return "", err
	}
	if len(r.terms) != 1 || r.x.d != 1 || r.y.d != 1 {
		return "", aoc.ErrNoAnswer // free to move, or between integer points
	}
	return fmt.Sprintf("%d,%d", r.x.n, r.y.n), nil
}

// row is one equation Σ c·column = (x, y); a pivot row has coefficient 1 at its pivot.
type row struct {
	terms []entry
	x, y  frac
}

type entry struct {
	col int
	c   frac
}

// substitutePivots replaces every pivot in r except own (r's own pivot, or -1) with that pivot's
// row. A pivot row that still mentions newer pivots is brought up to date first, in place, so
// the next reader finds it done. An explicit stack instead of recursion: a chain of stale rows
// can be as long as the input.
func substitutePivots(r *row, rows []*row, own int) error {
	type frame struct {
		r     *row
		pivot int
	}
	stack := []frame{{r, own}}
	for len(stack) > 0 {
		top := stack[len(stack)-1]
		stale := -1
		for _, e := range top.r.terms {
			if e.col != top.pivot && rows[e.col] != nil {
				stale = e.col
				break
			}
		}
		if stale >= 0 {
			stack = append(stack, frame{rows[stale], stale}) // update that row first
			continue
		}
		// top mentions free names only: substitute it where it was found.
		stack = stack[:len(stack)-1]
		if len(stack) > 0 {
			if !stack[len(stack)-1].r.cancel(top.pivot, top.r) {
				return aoc.ErrOverflow
			}
		}
	}
	return nil
}

// cancel subtracts the multiple of p (coefficient 1 at pivot) that removes pivot from r; false
// on overflow.
func (r *row) cancel(pivot int, p *row) bool {
	f := r.coef(pivot)
	if f.n == 0 {
		return true
	}
	ok := true
	for _, pe := range p.terms {
		i := slices.IndexFunc(r.terms, func(e entry) bool { return e.col == pe.col })
		if i < 0 {
			i = len(r.terms)
			r.terms = append(r.terms, entry{pe.col, frac{0, 1}})
		}
		if r.terms[i].c, ok = subMul(r.terms[i].c, f, pe.c); !ok {
			return false
		}
		if r.terms[i].c.n == 0 {
			r.terms = slices.Delete(r.terms, i, i+1)
		}
	}
	if r.x, ok = subMul(r.x, f, p.x); !ok {
		return false
	}
	r.y, ok = subMul(r.y, f, p.y)
	return ok
}

// coef is the coefficient of col in the row (0 when absent).
func (r *row) coef(col int) frac {
	for _, e := range r.terms {
		if e.col == col {
			return e.c
		}
	}
	return frac{0, 1}
}

// makePivot picks the row's pivot, the first name with coefficient ±1 or else the first name,
// and scales the row so that its coefficient is 1.
func (r *row) makePivot() (int, error) {
	i := slices.IndexFunc(r.terms, func(e entry) bool { return e.c.d == 1 && (e.c.n == 1 || e.c.n == -1) })
	if i < 0 {
		i = 0
	}
	c := r.terms[i].c
	if c == (frac{1, 1}) {
		return r.terms[i].col, nil
	}
	inv, ok := newFrac(c.d, c.n)
	for j := 0; ok && j < len(r.terms); j++ {
		r.terms[j].c, ok = mul(r.terms[j].c, inv)
	}
	if ok {
		r.x, ok = mul(r.x, inv)
	}
	if ok {
		r.y, ok = mul(r.y, inv)
	}
	if !ok {
		return 0, aoc.ErrOverflow
	}
	return r.terms[i].col, nil
}

// frac is an exact fraction n/d with d > 0 and gcd(n, d) = 1. The operations report whether the
// result fits in an int (via aoc.Mul and aoc.Sub) instead of wrapping around.
type frac struct{ n, d int }

// newFrac is n/d in lowest terms with a positive denominator; false when n or d is math.MinInt,
// which has no positive counterpart.
func newFrac(n, d int) (frac, bool) {
	if n == math.MinInt || d == math.MinInt {
		return frac{}, false
	}
	if d < 0 {
		n, d = -n, -d
	}
	g := gcd(n, d)
	return frac{n / g, d / g}, true
}

func mul(a, b frac) (frac, bool) {
	// Cross-cancel first so the products stay small.
	g1, g2 := gcd(a.n, b.d), gcd(b.n, a.d)
	n, ok1 := aoc.Mul(a.n/g1, b.n/g2)
	d, ok2 := aoc.Mul(a.d/g2, b.d/g1)
	if !ok1 || !ok2 {
		return frac{}, false
	}
	return newFrac(n, d)
}

// subMul is a − f·b.
func subMul(a, f, b frac) (frac, bool) {
	fb, ok := mul(f, b)
	if !ok {
		return frac{}, false
	}
	return sub(a, fb)
}

func sub(a, b frac) (frac, bool) {
	g := gcd(a.d, b.d)
	x, ok1 := aoc.Mul(a.n, b.d/g)
	y, ok2 := aoc.Mul(b.n, a.d/g)
	n, ok3 := aoc.Sub(x, y)
	d, ok4 := aoc.Mul(a.d, b.d/g)
	if !ok1 || !ok2 || !ok3 || !ok4 {
		return frac{}, false
	}
	return newFrac(n, d)
}

// gcd is the greatest common divisor of |a| and |b| (≥ 1 when b > 0, as for every denominator).
func gcd(a, b int) int {
	for b != 0 {
		a, b = b, a%b
	}
	if a < 0 {
		return -a
	}
	return a
}
