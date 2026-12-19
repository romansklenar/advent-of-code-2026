// Package day04 solves Day 4: Perilous Pier. Barcodes are strings of six colours with ? for
// unreadable ones; a printer repeats a list of instructions cyclically. Find the shortest list
// that reproduces every known colour: summed over the barcodes, one per line (part one), and for
// the single barcode that is all lines joined together (part two). Notes: docs/day04.md.
package day04

import (
	"strings"

	"github.com/romansklenar/advent-of-code-2026/go/internal/aoc"
)

// PartOne sums the shortest periods of the barcodes, one per line (0 for no barcode: an empty
// sum). It walks the lines without a slice of them and checks each period class by class (see
// period). Each period is at most its barcode's length, so the sum cannot overflow.
func PartOne(input string) (int, error) {
	total := 0
	for line := range strings.SplitSeq(input, "\n") {
		b := strings.TrimSpace(line)
		if b == "" {
			continue
		}
		if err := validate(b); err != nil {
			return 0, err
		}
		total += period(b)
	}
	return total, nil
}

// PartTwo is the shortest period of all lines joined into one barcode, checked class by class.
func PartTwo(input string) (int, error) {
	var joined strings.Builder
	joined.Grow(len(input))
	for line := range strings.SplitSeq(input, "\n") {
		b := strings.TrimSpace(line)
		if err := validate(b); err != nil {
			return 0, err
		}
		joined.WriteString(b)
	}
	if joined.Len() == 0 { // no barcode to print: no shortest list
		return 0, aoc.ErrNoAnswer
	}
	return period(joined.String()), nil
}

// period is the smallest p for which every residue class mod p holds at most one known colour.
// It walks one class at a time (offset, offset+p, offset+2p, …) and stops at the first
// conflict, which a wrong p usually hits after a few steps of the first classes; no scratch
// memory and no modulo. Worst case still O(n · answer), like the naive version.
func period(b string) int {
	for p := 1; p < len(b); p++ {
		if fitsByClass(b, p) {
			return p
		}
	}
	return len(b)
}

func fitsByClass(b string, p int) bool {
	for offset := range p {
		var first byte // the class's first known colour, 0 until one is seen
		for i := offset; i < len(b); i += p {
			switch ch := b[i]; {
			case ch == '?':
			case first == 0:
				first = ch
			case ch != first:
				return false
			}
		}
	}
	return true
}

// PartOneNaive tries every period p = 1, 2, … for each barcode until one fits.
func PartOneNaive(input string) (int, error) {
	barcodes, err := parse(input)
	if err != nil {
		return 0, err
	}
	total := 0
	for _, b := range barcodes {
		total += periodNaive(b)
	}
	return total, nil
}

// PartTwoNaive joins the lines and tries every period p = 1, 2, … until one fits.
func PartTwoNaive(input string) (int, error) {
	barcodes, err := parse(input)
	if err != nil {
		return 0, err
	}
	b := strings.Join(barcodes, "")
	if b == "" {
		return 0, aoc.ErrNoAnswer
	}
	return periodNaive(b), nil
}

// periodNaive is the smallest p such that all known colours at positions with the same
// remainder mod p agree. Each class is compared with its first *known* colour, not with its
// first position (that may be a ?): in r?g with p = 1 the r and the g conflict although no two
// neighbours do. The barcode's length always fits, so the loop ends.
func periodNaive(b string) int {
	rep := make([]byte, len(b))
	for p := 1; ; p++ {
		if fits(b, p, rep[:p]) {
			return p
		}
	}
}

// fits checks period p, with rep (length p) as scratch for the first known colour of each class.
func fits(b string, p int, rep []byte) bool {
	clear(rep)
	for i := range len(b) {
		ch := b[i]
		if ch == '?' {
			continue
		}
		c := i % p
		if rep[c] == 0 {
			rep[c] = ch
		} else if rep[c] != ch {
			return false
		}
	}
	return true
}

// parse returns the barcodes, one per non-blank line without its surrounding whitespace (so
// \r\n is tolerated); any other character than roygbv?, whitespace inside a line included, is
// malformed.
func parse(input string) ([]string, error) {
	var barcodes []string
	for _, line := range strings.Split(input, "\n") {
		b := strings.TrimSpace(line)
		if b == "" {
			continue
		}
		if err := validate(b); err != nil {
			return nil, err
		}
		barcodes = append(barcodes, b)
	}
	return barcodes, nil
}

var valid = func() (t [256]bool) {
	for _, ch := range []byte("roygbv?") {
		t[ch] = true
	}
	return t
}()

func validate(b string) error {
	for i := range len(b) {
		if !valid[b[i]] {
			return aoc.Inputf("barcode %q: %q is not a colour or ?", b, b[i])
		}
	}
	return nil
}
