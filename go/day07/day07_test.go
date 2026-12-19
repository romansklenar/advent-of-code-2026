package day07

import (
	"fmt"
	"math/rand/v2"
	"strings"
	"testing"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
	"github.com/romansklenar/advent-of-code-2026/go/internal/aoctest"
)

const day = 7

var (
	partOne = aoctest.NaiveAndOptimised(PartOneNaive, PartOne)
	partTwo = aoctest.NaiveAndOptimised(PartTwoNaive, PartTwo)
)

func TestExample(t *testing.T) {
	partOne.Expect(t, aoc.Example(day, 0), "10185,13797")
	// No X in the first example (and G, H are free).
	partTwo.ExpectErr(t, aoc.Example(day, 0), aoc.ErrNoAnswer)
}

func TestSecondExample(t *testing.T) {
	// T = A + (3,−2) = (10,7), W halfway between C and T, and W also halfway between C and X, so
	// X = T. P and Q depend on each other (P = (Q + C)/2, Q = (P + T)/2) but are not needed.
	partOne.Expect(t, aoc.Example(day, 2), "9,5")
	partTwo.Expect(t, aoc.Example(day, 2), "10,7")
}

func TestCycleNeedsElimination(t *testing.T) {
	// The P/Q pair of the second example alone: P = (T + 2C)/3, Q = (2T + C)/3.
	input := "C is at 0,0\nT is at 3,6\nP is between Q and C\nQ is between P and T\n" +
		"SHOVEL is +0,+0 from P\nX is +0,+0 from Q\n"
	partOne.Expect(t, input, "1,2")
	partTwo.Expect(t, input, "2,4")
	// With T at (1,0), P sits at (1/3, 0): no integer coordinates.
	partOne.ExpectErr(t, strings.Replace(input, "3,6", "1,0", 1), aoc.ErrNoAnswer)
}

func TestRepeatedAndSelfReferringInstructions(t *testing.T) {
	for _, c := range []struct{ input, want string }{
		{"SHOVEL is at 1,2\nSHOVEL is at 1,2", "1,2"}, // consistent duplicate
		{"A is at 0,0\nB is at 4,4\nSHOVEL is between A and B\nSHOVEL is +2,+2 from A", "2,2"},
		{"A is at 5,5\nSHOVEL is between SHOVEL and A", "5,5"},                         // SHOVEL = A
		{"A is at 5,5\nSHOVEL is between A and A", "5,5"},                              // A twice
		{"SHOVEL is at 3,-4\nSHOVEL is +0,-0 from SHOVEL", "3,-4"},                     // 0 = 0
		{"A is +1,+1 from SHOVEL\nA is at 1,1\nB is -3,+3 from C\nC is at 1,1", "0,0"}, // sign forms
	} {
		partOne.Expect(t, c.input, c.want)
	}
}

func TestContradictionsAreMalformed(t *testing.T) {
	for _, input := range []string{
		"SHOVEL is at 1,2\nSHOVEL is at 1,3",
		"SHOVEL is +1,+0 from SHOVEL",
		"A is at 0,0\nB is at 2,0\nC is between A and B\nC is at 1,1\nSHOVEL is at 0,0",
		// A contradiction far away from SHOVEL still makes the instructions malformed.
		"SHOVEL is at 1,2\nQ is +1,+1 from R\nR is +1,+1 from Q",
		// "Exactly halfway" between (0,0) and (1,0) is not a grid point, so it contradicts SHOVEL
		// being at a location. Rust treats such a midpoint as unknown and answers 7,7 here.
		"SHOVEL is between A and B\nA is at 0,0\nB is at 1,0\nSHOVEL is at 7,7",
	} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
	}
}

func TestUndeterminedHasNoAnswer(t *testing.T) {
	for _, input := range []string{
		"A is at 1,1",                                          // no SHOVEL
		"SHOVEL is +1,+1 from A",                               // A is free
		"SHOVEL is between A and B\nA is at 0,0",               // B is free
		"SHOVEL is between A and B\nA is between SHOVEL and B", // one equation, three free names
		"A is at 0,0\nB is at 1,1\nSHOVEL is between A and B",  // (1/2, 1/2)
		"", "\n\r\n",
	} {
		partOne.ExpectErr(t, input, aoc.ErrNoAnswer)
	}
}

func TestToleratesWhitespaceAndCRLF(t *testing.T) {
	input := "\r\n  A is at 10606,13707\r\nB is +17,-161 from A\r\nC is -91,+60 from D\r\n" +
		"E is at 10379,13888\r\n\r\nSHOVEL is between F and C\r\nF is at 9960,13817\r\n" +
		"D is between E and B\r\n"
	partOne.Expect(t, input, "10185,13797")
}

func TestRejectsMalformedLines(t *testing.T) {
	for _, input := range []string{
		"SHOVEL is at 1", "SHOVEL is at 1,x", "SHOVEL is at 1,2,3", "shovel is at 1,2",
		"SHOVEL at 1,2", "SHOVEL is +1,+1 to A", "SHOVEL is between A or B", "SHOVEL is between A",
		"SHOVEL is at 1,2 now", "SHOVEL is at 9223372036854775808,0", "S1 is at 1,2", "SHOVEL is 1 from A",
	} {
		partOne.ExpectErr(t, input, aoc.ErrInput)
	}
}

// name gives the k-th of AA, AB, ..., capital letters only.
func name(prefix string, k int) string {
	return fmt.Sprintf("%s%c%c%c", prefix, 'A'+k/676, 'A'+k/26%26, 'A'+k%26)
}

func TestHugeIntermediateValues(t *testing.T) {
	naive, reference := aoctest.One("naive", PartOneNaive), aoctest.One("reference", PartOne)
	// A_k = 2·A_{k−1} − B: A_70 = 1 − 2^70, C_70 = 2^70 − 1 symmetrically, both far beyond int64,
	// and SHOVEL halfway between them at 0. The exact naive version finds it; the int64
	// reference reports the overflow (unsupported) instead of a wrong value.
	var b strings.Builder
	b.WriteString("A is at 0,0\nB is at 1,0\nD is at -1,0\nCAAA is at 0,0\nAAAA is at 0,0\n")
	for k := 1; k <= 70; k++ {
		fmt.Fprintf(&b, "%s is between %s and B\n", name("A", k-1), name("A", k))
		fmt.Fprintf(&b, "%s is between %s and D\n", name("C", k-1), name("C", k))
	}
	fmt.Fprintf(&b, "SHOVEL is between %s and %s\n", name("A", 70), name("C", 70))
	naive.Expect(t, b.String(), "0,0")
	reference.ExpectErr(t, b.String(), aoc.ErrUnsupported)
	// Halving 70 times instead: the denominator 2^70 overflows too; no integer answer.
	b.Reset()
	b.WriteString("AAAA is at 0,0\nB is at 1,0\n")
	for k := 1; k <= 70; k++ {
		fmt.Fprintf(&b, "%s is between %s and B\n", name("A", k), name("A", k-1))
	}
	fmt.Fprintf(&b, "SHOVEL is +0,+0 from %s\n", name("A", 70))
	naive.ExpectErr(t, b.String(), aoc.ErrNoAnswer)
	reference.ExpectErr(t, b.String(), aoc.ErrUnsupported)
	// Any int64 coordinate is accepted; the reference cannot negate the most negative one.
	partOne.Expect(t, "A is at 9223372036854775807,-9223372036854775807\nSHOVEL is +0,+0 from A",
		"9223372036854775807,-9223372036854775807")
	naive.Expect(t, "A is at 0,-9223372036854775808\nSHOVEL is +0,+0 from A", "0,-9223372036854775808")
	reference.ExpectErr(t, "A is at 0,-9223372036854775808\nSHOVEL is +0,+0 from A", aoc.ErrUnsupported)
}

func TestLongChainStaysLinear(t *testing.T) {
	// Each name is an offset from the next one and the last is fixed at the end: the lazy scheme
	// substitutes every row once when SHOVEL (the first) is read, without recursion.
	const n = 15000 // name() has three letters: at most 26³ names
	var b strings.Builder
	fmt.Fprintf(&b, "SHOVEL is +1,+0 from %s\n", name("A", 0))
	for k := 1; k < n; k++ {
		fmt.Fprintf(&b, "%s is +1,+0 from %s\n", name("A", k-1), name("A", k))
	}
	fmt.Fprintf(&b, "%s is at 0,0\n", name("A", n-1))
	aoctest.One("reference", PartOne).Expect(t, b.String(), fmt.Sprintf("%d,0", n))
}

func TestOptimisedMatchesNaiveOnRandomInputs(t *testing.T) {
	rng := rand.New(rand.NewPCG(2026, 7))
	for range 300 {
		input := randomInstructions(rng)
		partOne.Agree(t, input)
		partTwo.Agree(t, input)
	}
}

// randomInstructions describes hidden positions of a few names, mostly truthfully (so SHOVEL and
// X are often determined), sometimes with a random lie (a contradiction, or a cycle).
func randomInstructions(rng *rand.Rand) string {
	names := []string{"SHOVEL", "X", "A", "B", "C", "D", "E", "F", "G", "H"}[:3+rng.IntN(8)]
	type pos struct{ x, y int }
	at := map[string]pos{}
	for _, n := range names {
		at[n] = pos{2 * rng.IntN(20), 2 * rng.IntN(20)}
	}
	pick := func() string { return names[rng.IntN(len(names))] }
	var lines []string
	for range 1 + rng.IntN(2*len(names)) {
		z := pick()
		lie := rng.IntN(10) == 0
		switch rng.IntN(3) {
		case 0:
			p := at[z]
			if lie {
				p.x++
			}
			lines = append(lines, fmt.Sprintf("%s is at %d,%d", z, p.x, p.y))
		case 1:
			y := pick()
			dx, dy := at[z].x-at[y].x, at[z].y-at[y].y
			if lie {
				dy--
			}
			lines = append(lines, fmt.Sprintf("%s is %+d,%+d from %s", z, dx, dy, y))
		default:
			// Z is between X and Y exactly when Y = 2Z − X; pick X, and Y if it exists.
			x, y := pick(), ""
			for _, n := range names {
				if at[n] == (pos{2*at[z].x - at[x].x, 2*at[z].y - at[x].y}) {
					y = n
				}
			}
			if y == "" || lie {
				y = pick()
			}
			lines = append(lines, fmt.Sprintf("%s is between %s and %s", z, x, y))
		}
	}
	return strings.Join(lines, "\n")
}

func TestAcceptedAnswers(t *testing.T) {
	aoctest.Answer(t, day, 1, PartOne)
	aoctest.Answer(t, day, 2, PartTwo)
}

func BenchmarkPartOne(b *testing.B) { partOne.Bench(b, aoc.BenchInput(day, 0)) }
func BenchmarkPartTwo(b *testing.B) { partTwo.Bench(b, aoc.BenchInput(day, 2)) }
