package day08

import (
	"math"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// The best variant: the port's fastest solution, the optimised code from before the shared
// reference (docs/day08.md, "Best variant"). It maps every letter back to the seed as PartOne
// does, but finds the step that wrote a position from the closed form (a float square root,
// corrected by ±1) instead of a binary search. It keeps the contract of that time: an empty
// password has no answer (aoc.ErrNoAnswer).

// PartOneBest reads the password from the grown string.
func PartOneBest(input string) (string, error) { return bestSolve(input, 0) }

// PartTwoBest reads the password 10^14 letters further on.
func PartTwoBest(input string) (string, error) { return bestSolve(input, partTwoShift) }

// bestSolve resolves every password letter on its own with bestLetterAt.
func bestSolve(input string, shift int) (string, error) {
	p, err := parse(input)
	if err != nil {
		return "", err
	}
	start, err := p.window(shift)
	if err != nil {
		return "", err
	}
	if !bestReachable(p, start) {
		return "", aoc.ErrNoAnswer
	}
	password := make([]byte, p.length)
	for i := range password {
		password[i] = bestLetterAt(p.seed, start+i)
	}
	return string(password), nil
}

// bestReachable reports whether the password [start, start+length) exists: it must not be empty,
// and a one-letter seed never grows beyond two letters (see params.reachable).
func bestReachable(p params, start int) bool {
	return p.length > 0 && (len(p.seed) > 1 || start+p.length <= 2)
}

// bestLetterAt finds N from the closed form: the largest N with N(N-1)/2 ≤ p - s0 (see the comment
// above letterAt for the hops).
func bestLetterAt(seed string, p int) byte {
	s0 := len(seed)
	for p >= s0 {
		q := p - s0
		n := int((1 + math.Sqrt(8*float64(q)+1)) / 2)
		for n*(n-1)/2 > q { // float rounding: correct by ±1
			n--
		}
		for (n+1)*n/2 <= q {
			n++
		}
		p = 2*n - 2 - (q - n*(n-1)/2)
	}
	return seed[p]
}
