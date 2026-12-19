// Package day08 solves Day 8: Word Pass. A seed string grows step by step (step N appends, reversed,
// the N letters that start at its N-th letter); the password is a slice of the grown string, near the
// start (part one) or 10^14 letters further on (part two). Notes and measurements: docs/day08.md.
package day08

import (
	"strconv"
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// partTwoShift is what part two adds to the password start.
const partTwoShift = 100_000_000_000_000

// maxPosition bounds the (0-based) letter positions we accept, so that N·(N+1)/2 for the step N
// that writes such a letter (N < 2^31) cannot overflow an int.
const maxPosition = 1 << 60

// maxLength bounds the password, which we hold in memory.
const maxLength = 1 << 20

// maxGrown bounds the string PartOneNaive builds (64 MiB); beyond it the input is unsupported
// by the naive version (PartOne answers it without building anything).
const maxGrown = 1 << 26

// PartOne reads the password from the grown string.
func PartOne(input string) (string, error) { return solve(input, 0, letterAt) }

// PartTwo reads the password 10^14 letters further on.
func PartTwo(input string) (string, error) { return solve(input, partTwoShift, letterAt) }

// PartOneNaive is the first straightforward version: grow the string step by step until it holds
// the password, then slice it.
func PartOneNaive(input string) (string, error) {
	p, err := parse(input)
	if err != nil {
		return "", err
	}
	start, err := p.window(0)
	if err != nil {
		return "", err
	}
	if !p.reachable(start) {
		return "", aoc.ErrNoAnswer
	}
	if start > maxGrown-p.length {
		return "", aoc.Unsupportedf("the naive version would grow the string past %d letters", maxGrown)
	}
	return grow(p.seed, start, p.length), nil
}

// PartTwoNaive maps every password letter back to the seed like PartTwo, but finds the step that
// wrote a position by walking the steps one by one (O(√p) per hop instead of a binary search).
func PartTwoNaive(input string) (string, error) { return solve(input, partTwoShift, letterAtLinear) }

type params struct {
	seed          string
	start, length int // start is 0-based here
}

// parse reads the three "Key: value" lines (in any order).
func parse(input string) (params, error) {
	var p params
	seen := map[string]bool{}
	for line := range strings.Lines(input) {
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		key, value, ok := strings.Cut(line, ":")
		key, value = strings.TrimSpace(key), strings.TrimSpace(value)
		if !ok || seen[key] {
			return p, aoc.Inputf("unexpected line %q", line)
		}
		seen[key] = true
		switch key {
		case "Seed":
			if value == "" || strings.IndexFunc(value, notLetter) >= 0 {
				return p, aoc.Inputf("seed must be letters: %q", value)
			}
			p.seed = value
		case "Password start", "Password length":
			n, err := strconv.Atoi(value)
			if err != nil {
				return p, aoc.Inputf("%s is not a number: %q", key, value)
			}
			if key == "Password start" {
				p.start = n - 1
			} else {
				p.length = n
			}
		default:
			return p, aoc.Inputf("unknown key %q", key)
		}
	}
	if len(seen) != 3 {
		return p, aoc.Inputf("need Seed, Password start and Password length")
	}
	if p.start < 0 || p.length < 0 {
		return p, aoc.Inputf("password start must be ≥ 1 and length ≥ 0")
	}
	if p.length > maxLength {
		return p, aoc.Unsupportedf("a password longer than 2^20 letters")
	}
	return p, nil
}

// window returns the (0-based) password start shifted by shift; a password that ends beyond 2^60
// is unsupported (see maxPosition). Every version checks this before its own limits.
func (p params) window(shift int) (int, error) {
	if p.start > maxPosition-shift || p.length > maxPosition-(p.start+shift) {
		return 0, aoc.Unsupportedf("password end beyond 2^60")
	}
	return p.start + shift, nil
}

// reachable reports whether the password [start, start+length) exists (an empty one always
// does): a one-letter seed never grows beyond two letters (step 1 doubles it, step 2 would copy
// a third letter that does not exist). From two letters on, every step reads only letters that
// exist.
func (p params) reachable(start int) bool {
	return p.length == 0 || len(p.seed) > 1 || start+p.length <= 2
}

func notLetter(r rune) bool { return !('a' <= r && r <= 'z' || 'A' <= r && r <= 'Z') }

// solve resolves every password letter on its own with at (letterAt or letterAtLinear).
func solve(input string, shift int, at func(seed string, p int) byte) (string, error) {
	p, err := parse(input)
	if err != nil {
		return "", err
	}
	start, err := p.window(shift)
	if err != nil {
		return "", err
	}
	if !p.reachable(start) {
		return "", aoc.ErrNoAnswer
	}
	password := make([]byte, p.length)
	for i := range password {
		password[i] = at(p.seed, start+i)
	}
	return string(password), nil
}

// grow builds the string step by step until it holds the letters [start, start+length).
func grow(seed string, start, length int) string {
	s := []byte(seed)
	for n := 1; len(s) < start+length; n++ {
		for i := 2*n - 2; i >= n-1; i-- { // the n letters from the n-th, reversed
			s = append(s, s[i])
		}
	}
	return string(s[start : start+length])
}

// After step N the string has L(N) = s0 + N(N+1)/2 letters; step N wrote the positions
// [L(N-1), L(N)). Position L(N-1)+j holds the letter that was at 2N-2-j (the block is reversed),
// which is a smaller position, so we repeat until we land in the seed. Each hop takes p to about
// 2·√(2p), so even p ≈ 10^14 needs only a handful of hops.

// letterAt finds N by binary search: the smallest N in [1, 2^31] with L(N) > p (positions stay
// below 2^60, so N < 2^31 and N(N+1)/2 fits an int). Integer arithmetic only, no square root.
func letterAt(seed string, p int) byte {
	s0 := len(seed)
	for p >= s0 {
		lo, hi := 1, 1<<31
		for lo < hi {
			mid := lo + (hi-lo)/2
			if s0+mid*(mid+1)/2 > p {
				hi = mid
			} else {
				lo = mid + 1
			}
		}
		n := lo
		p = 2*n - 2 - (p - (s0 + (n-1)*n/2))
	}
	return seed[p]
}

// letterAtLinear finds N by walking the steps from 1.
func letterAtLinear(seed string, p int) byte {
	s0 := len(seed)
	for p >= s0 {
		end, n := s0, 0 // end = L(n)
		for end <= p {
			n++
			end += n
		}
		p = 2*n - 2 - (p - (end - n))
	}
	return seed[p]
}
